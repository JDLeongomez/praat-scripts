# =============================================================================
# IDS_manipulation_v2.praat - IDS Acoustic Manipulation
# Version: v2.0 (2026-12-02)
# Author : Juan David Leongomez - Universidad El Bosque
# Tested with: Praat 7.0.03 (November 8 2026)
# Depends on : Praat >= 7; IDS_procedures.praat in the same folder;
#              --FULL-TRUST is needed to write files when run headless.
# Usage      : praat --run --FULL-TRUST IDS_manipulation_v2.praat <args>
#              (full argument list under "Headless use" below), or open
#              it in Praat and fill in the form. For folders: run_batch.sh.
# Sources    : population constants from Hilton et al. (2022), Nature Human
#              Behaviour, 6(11), 1545-1556,
#              https://doi.org/10.1038/s41562-022-01410-x. Formant shift and
#              PSOLA use Praat's built-in commands ("Change gender",
#              Manipulation/overlap-add). No third-party script code.
# =============================================================================
# Purpose: resynthesises one recording into a 2 (f0 mean) x 2 (f0 SD) x 2 (formant
# frequencies) factorial design plus a centre point (all factors at "Mid"),
# i.e. 9 output files per recording. Each output is re-measured and a full
# verification report (.txt) and an optional machine-readable table (.csv)
# are written. Requires IDS_procedures.praat in the same folder.
#
# Levels are multiplicative (log domain). Magnitudes are k times the
# between-speaker SD of female IDS speakers (Hilton et al. 2022, Nature Human
# Behaviour, https://doi.org/10.1038/s41562-022-01410-x):
#
#   f0 mean (geometric mean = mean of ln f0 over voiced, unmasked frames)
#       target_mode = absolute (default): pop_geomean_hz * exp(d * k_f0mean *
#           sigma_f0mean), d = -1, 0, +1; identical for every recording, so
#           the Mid level is a resynthesis at the population mean.
#       target_mode = relative: original * exp(d * k_f0mean * sigma_f0mean)
#           (Mid = null manipulation).
#   f0 SD (SD of ln f0), always relative to the recording, asymmetric:
#       Low  = original * exp(-k_f0sd_low  * sigma_f0sd)
#       High = original * exp(+k_f0sd_high * sigma_f0sd)
#   Formant frequencies (geometric mean of F1-F4), relative to the recording:
#       nominal ratio exp(d * k_formant * sigma_formant)
#
#   sigma_f0mean and sigma_f0sd are approximations computed from per-speaker
#   means and SDs in Hz; they should be recomputed from the raw f0 contours
#   if those become available.
#
# Processing (identical for all 9 files):
#   Step 1 - Formants: Praat "Change gender" with formant shift ratio =
#            nominal ratio, new pitch median 0 (pitch unchanged), pitch range
#            factor 1, duration factor 1. Single pass, no iteration.
#   Step 2 - f0: log-domain transform of the (masked) PitchTier + PSOLA,
#            iterated on SD (slope) and mean (offset); best pass kept.
#            Relative-mode centre: single null pass (slope 1, no shift).
#   Step 3 - Optional (Restore_textgrid_intervals, off by default): restore
#            the original signal inside the TextGrid intervals.
#   Step 4 - Loudness: "Scale intensity" to target_intensity_db, computed on
#            the whole file (fricatives, breaths and pauses included).
#
# Exclusion of spurious f0 (Exclusion = automatic, default): frames with
# f0 > f0_exclude_above_hz or with voicing strength < min_voicing_strength
# are ignored in f0 measurement and removed from the PitchTier that is
# transformed. The audio is not touched. An optional TextGrid adds hand-made
# exclusion intervals (Exclusion = textgrid or automatic+textgrid).
#
# Measurement protocol (automatic exclusion, adapted range): f0 statistics
# ignore excluded frames; formant statistics ignore TextGrid intervals only.
# Originals: pitch range pitch_floor_hz to pitch_ceiling_hz. Outputs: that
# range mapped through the f0 transform applied to the file (floor not below
# meas_pitch_floor_hz). Formants: Burg, ceiling max_formant_hz scaled by the
# nominal ratio (also reported with the fixed ceiling).
#
# Nothing is clamped or silently fixed in the outputs: problems are listed as
# WARNINGS in the report.
#
# Output files:
#   {name}_f0mean-{High|Mid|Low}_f0SD-{High|Mid|Low}_Ffreq-{High|Mid|Low}.wav
#   {name}_kmean{k_f0mean}_ksdhigh{k_f0sd_high}_ksdlow{k_f0sd_low}_kformant{k_formant}.txt
#   same name .csv (one row per file, optional)
#
# Headless use (Praat >= 7 needs --FULL-TRUST to let a script write files;
# arguments follow the form order, option menus by their label, "" for an
# empty field):
#   praat --run --FULL-TRUST IDS_manipulation_v2.praat /in/rec.wav /out/ \
#     automatic 0.7 500 "" no absolute 257 2 1.2 2 2 0.197 0.471 0.0455 \
#     100 500 Adapted 60 1000 0.05 0.05 5 5500 5 1 70 600 75 1
# For many recordings use run_batch.sh / IDS_batch.praat.
# See README.md for the full documentation.
#
# SPDX-License-Identifier: MIT
# License: MIT. Copyright (c) 2026 Juan David Leongomez
# =============================================================================

include IDS_procedures.praat

form IDS Acoustic Manipulation (v2.0)
    comment Input sound file (full path):
    sentence Input_file /path/to/recording.wav
    comment Output directory (full path, with trailing slash):
    sentence Output_dir /path/to/output/
    comment --- Exclusion of spurious f0 frames ---
    optionmenu Exclusion 1
        option automatic
        option textgrid
        option automatic+textgrid
    positive min_voicing_strength 0.7
    positive f0_exclude_above_hz 500
    comment Optional TextGrid (non-empty intervals of tier 1 are excluded):
    sentence Exclude_textgrid
    boolean Restore_textgrid_intervals 0
    comment --- f0 mean targets ---
    optionmenu Target_mode 1
        option absolute
        option relative
    positive pop_geomean_hz 257
    comment --- Level multipliers (levels = +-k between-speaker SD) ---
    positive k_f0mean 2
    positive k_f0sd_high 1.2
    positive k_f0sd_low 2
    positive k_formant 2
    comment --- Between-speaker SDs (Hilton et al. 2022; log domain) ---
    positive sigma_f0mean 0.197
    positive sigma_f0sd 0.471
    positive sigma_formant 0.0455
    comment --- f0 analysis settings (original recording) ---
    positive pitch_floor_hz 100
    positive pitch_ceiling_hz 500
    comment --- f0 measurement of the outputs ---
    optionmenu Post_measurement_range 1
        option Adapted
        option Fixed
    positive meas_pitch_floor_hz 60
    positive meas_pitch_ceiling_hz 1000
    comment --- f0 iterative correction (tolerances in semitones) ---
    positive sd_tolerance_st 0.05
    positive mean_tolerance_st 0.05
    integer max_iter 5
    comment --- Formants (Change gender; Burg measurement) ---
    positive max_formant_hz 5500
    positive number_of_formants 5
    positive ffreq_tolerance_pct 1
    comment --- Loudness ---
    positive target_intensity_db 70
    comment --- Warning thresholds ---
    positive f0_max_warn_hz 600
    positive f0_min_warn_hz 75
    boolean Write_csv 1
endform

clearinfo

# Settings used by the shared procedures (mitigations are off here)
use_auto_exclusion = exclusion <> 2
if exclusion > 1 and exclude_textgrid$ = ""
    exitScript: "ERROR: Exclusion = " + exclusion$ + " needs Exclude_textgrid."
endif
f0_smooth_bw = 0
f0_softcap = 0
f0_softcap_hz = f0_max_warn_hz
softcap_knee_st = 3
trace_iterations = 1

# Fixed warning thresholds
psola_ratio_min = 0.5
psola_ratio_max = 2.0
voiced_change_warn_pp = 5
duration_change_warn_pct = 1
peak_warn = 0.99

procedure pad: .s$, .n
    .s$ = .s$ + "                                                                      "
    .s$ = left$(.s$, .n)
endproc

procedure rpad: .s$, .n
    .s$ = "                                                                      " + .s$
    .s$ = right$(.s$, .n)
endproc

procedure logLine: .txt$
    appendInfoLine: .txt$
    appendFile: report_path$, .txt$ + newline$
endproc

procedure levelName: .dir
    if .dir < 0
        level$ = "Low"
    elsif .dir > 0
        level$ = "High"
    else
        level$ = "Mid"
    endif
endproc

procedure fx: .x, .d
    if .x = undefined
        fx$ = "NaN"
    else
        fx$ = fixed$(.x, .d)
    endif
endproc

# Append a right-aligned formatted number to row$
procedure col: .x, .d, .w
    @fx: .x, .d
    @rpad: fx$, .w
    row$ = row$ + rpad.s$
endproc

# =============================================================================
# 1. Load sound, mask, file names
# =============================================================================
Read from file: input_file$
sound = selected("Sound")
sound_name$ = selected$("Sound")
n_channels = Get number of channels
if n_channels > 1
    orig_mono = Convert to mono
else
    orig_mono = Copy: "orig_mono"
endif

if exclusion > 1
    @readMask: exclude_textgrid$
endif

k_tag$ = "_kmean" + string$(k_f0mean) + "_ksdhigh" + string$(k_f0sd_high) + "_ksdlow" + string$(k_f0sd_low) + "_kformant" + string$(k_formant)
report_path$ = output_dir$ + sound_name$ + k_tag$ + ".txt"
csv_path$    = output_dir$ + sound_name$ + k_tag$ + ".csv"
writeFile: report_path$, ""

# =============================================================================
# 2. Baseline (protocol: masked, analysis range)
# =============================================================================
procedure storeF0: .j
    m_gm_hz[.j] = f0_gm_hz
    m_gm_st[.j] = f0_gm_st
    m_am_hz[.j] = f0_am_hz
    m_sd_hz[.j] = f0_sd_hz
    m_sd_ln[.j] = f0_sd_ln
    m_sd_st[.j] = f0_sd_st
    m_min[.j]   = f0_min
    m_max[.j]   = f0_max
    m_p5[.j]    = f0_p5
    m_p95[.j]   = f0_p95
    m_voi[.j]   = f0_voiced
    m_vraw[.j]  = f0_voiced_raw
    m_xhigh[.j] = f0_excl_high
    m_xweak[.j] = f0_excl_weak
    m_xmask[.j] = f0_excl_mask
    m_xsrc[.j]  = f0_excl_src
endproc
procedure storeFmt: .j
    m_f1[.j]  = fm_f1
    m_f2[.j]  = fm_f2
    m_f3[.j]  = fm_f3
    m_f4[.j]  = fm_f4
    m_fgm[.j] = fm_gm
endproc

@measureF0: sound, pitch_floor_hz, pitch_ceiling_hz, f0_exclude_above_hz
if f0_gm_st = undefined or f0_sd_st = undefined
    exitScript: "ERROR: Could not measure f0. Check pitch floor/ceiling settings."
endif
@storeF0: 0
@measureFormants: sound, max_formant_hz
@storeFmt: 0
m_fgm_fixed[0] = fm_gm
@measureLevel: sound
m_dur[0] = snd_dur
m_int_after[0] = snd_int
m_peak_after[0] = snd_peak
m_floor[0] = pitch_floor_hz
m_ceil[0]  = pitch_ceiling_hz

base_lnmean = f0_lnmean
base_gm_hz  = m_gm_hz[0]
base_gm_st  = m_gm_st[0]
base_sd_ln  = m_sd_ln[0]
base_sd_st  = m_sd_st[0]
base_ffreq  = m_fgm[0]
base_voiced = m_voi[0]
base_dur    = m_dur[0]

# Reference: original with the fixed wide range (masked)
@measureF0: sound, meas_pitch_floor_hz, meas_pitch_ceiling_hz, f0_exclude_above_hz
@storeF0: -1
m_floor[-1] = meas_pitch_floor_hz
m_ceil[-1]  = meas_pitch_ceiling_hz

# Kept voiced frames of the original (analysis range, after exclusion):
# output frames are measured only where these are voiced.
selectObject: sound
src_pitch = To Pitch (ac): 0.0, pitch_floor_hz, 15, "no", 0.03, 0.45, 0.01, 0.35, 0.14, pitch_ceiling_hz
@excludeFrames: f0_exclude_above_hz
restrict_src_pitch = src_pitch

# =============================================================================
# 3. Targets
# =============================================================================
for d from -1 to 1
    if target_mode = 1
        tgt_gm_hz[d] = pop_geomean_hz * exp(d * k_f0mean * sigma_f0mean)
    else
        tgt_gm_hz[d] = base_gm_hz * exp(d * k_f0mean * sigma_f0mean)
    endif
    tgt_gm_st[d] = 12 * log2(tgt_gm_hz[d] / 100)
    shift_st[d]  = tgt_gm_st[d] - base_gm_st
    k_sd_d = if d < 0 then k_f0sd_low else k_f0sd_high fi
    tgt_sd_ln[d] = base_sd_ln * exp(d * k_sd_d * sigma_f0sd)
    tgt_sd_st[d] = tgt_sd_ln[d] * st_per_ln
    ff_ratio[d]  = exp(d * k_formant * sigma_formant)
    tgt_ffreq[d] = base_ffreq * ff_ratio[d]
endfor

# =============================================================================
# 4. Header
# =============================================================================
@logLine: "======================================================================"
@logLine: " IDS Acoustic Manipulation (v2.0, 2026-12-02) - verification report"
@logLine: "======================================================================"
@logLine: "File      : " + sound_name$ + "  (" + string$(n_channels) + " channel(s), " + fixed$(base_dur, 3) + " s)"
@logLine: "Run date  : " + date$()
@logLine: ""
@logLine: "--- Parameters ---"
@logLine: "  target_mode = " + target_mode$ + if target_mode = 1 then "   pop_geomean_hz = " + string$(pop_geomean_hz) else "" fi
@logLine: "  k_f0mean = " + string$(k_f0mean) + " (x" + fixed$(exp(-k_f0mean * sigma_f0mean), 3) + " / x" + fixed$(exp(k_f0mean * sigma_f0mean), 3) + if target_mode = 1 then " of pop_geomean_hz" else " of the original" fi + ")"
@logLine: "  k_f0sd_low = " + string$(k_f0sd_low) + " (SD x" + fixed$(exp(-k_f0sd_low * sigma_f0sd), 3) + ")   k_f0sd_high = " + string$(k_f0sd_high) + " (SD x" + fixed$(exp(k_f0sd_high * sigma_f0sd), 3) + ")"
@logLine: "  k_formant = " + string$(k_formant) + " (ratio x" + fixed$(exp(-k_formant * sigma_formant), 4) + " / x" + fixed$(exp(k_formant * sigma_formant), 4) + ")"
@logLine: "  sigma_f0mean = " + string$(sigma_f0mean) + " ln (" + fixed$(sigma_f0mean * st_per_ln, 2) + " st)   sigma_f0sd = " + string$(sigma_f0sd) + " ln   sigma_formant = " + string$(sigma_formant)
@logLine: "  Exclusion        : " + exclusion$ + if use_auto_exclusion then " (f0 > " + string$(f0_exclude_above_hz) + " Hz or voicing strength < " + string$(min_voicing_strength) + ")" else "" fi
@logLine: "  Exclusion TextGrid: " + if exclusion = 1 then "not used" else exclude_textgrid$ + ", " + string$(mask_n) + " interval(s)" + if restore_textgrid_intervals then ", restored from the original" else ", not restored" fi fi
for i to mask_n
    @logLine: "                     " + fixed$(mask_a[i], 3) + "-" + fixed$(mask_b[i], 3) + " s"
endfor
@logLine: "  f0 analysis range (original)  : " + string$(pitch_floor_hz) + "-" + string$(pitch_ceiling_hz) + " Hz, with exclusion"
@logLine: "  f0 measurement range (outputs): " + post_measurement_range$ + ", with exclusion (meas_pitch_floor_hz = " + string$(meas_pitch_floor_hz) + ", meas_pitch_ceiling_hz = " + string$(meas_pitch_ceiling_hz) + ")"
@logLine: "  f0 tolerances    : SD " + string$(sd_tolerance_st) + " st, mean " + string$(mean_tolerance_st) + " st  (max " + string$(max_iter) + " iter)"
@logLine: "  Formants         : Change gender (single pass); Burg, " + string$(number_of_formants) + " formants, ceiling " + string$(max_formant_hz) + " Hz x nominal ratio; tolerance " + string$(ffreq_tolerance_pct) + "%"
@logLine: "  Loudness         : Scale intensity to " + string$(target_intensity_db) + " dB, computed on the whole file (fricatives, breaths and pauses included)"
@logLine: "  Warning thresholds: f0 max > " + string$(f0_max_warn_hz) + " Hz, f0 min < " + string$(f0_min_warn_hz) + " Hz, PSOLA ratio outside [" + string$(psola_ratio_min) + ", " + string$(psola_ratio_max) + "], voiced change > " + string$(voiced_change_warn_pp) + " pp, duration change > " + string$(duration_change_warn_pct) + "%, peak >= " + string$(peak_warn)
@logLine: ""
@logLine: "--- Baseline (original; with exclusion, " + string$(pitch_floor_hz) + "-" + string$(pitch_ceiling_hz) + " Hz) ---"
@logLine: "  f0 geometric mean : " + fixed$(base_gm_hz, 2) + " Hz  (" + fixed$(base_gm_st, 3) + " st re 100 Hz)"
@logLine: "  f0 arithmetic mean: " + fixed$(m_am_hz[0], 2) + " Hz"
@logLine: "  f0 SD             : " + fixed$(m_sd_hz[0], 2) + " Hz, " + fixed$(base_sd_ln, 4) + " ln, " + fixed$(base_sd_st, 3) + " st"
@logLine: "  Ffreq (gm F1-F4)  : " + fixed$(base_ffreq, 2) + " Hz"
@logLine: "  Intensity / peak  : " + fixed$(m_int_after[0], 2) + " dB / " + fixed$(m_peak_after[0], 3)
@logLine: ""
@logLine: "--- Targets ---"
for d from -1 to 1
    @levelName: d
    @pad: level$, 5
    @logLine: "  f0 mean " + pad.s$ + ": " + fixed$(tgt_gm_hz[d], 2) + " Hz (required shift " + fixed$(shift_st[d], 2) + " st)" +
         ... "   f0 SD: " + fixed$(tgt_sd_st[d], 3) + " st (x" + fixed$(tgt_sd_ln[d] / base_sd_ln, 3) + ")" +
         ... "   Ffreq: " + fixed$(tgt_ffreq[d], 1) + " Hz (ratio " + fixed$(ff_ratio[d], 4) + ")"
endfor
@logLine: ""
@logLine: "--- Processing log ---"

# =============================================================================
# 5. Create the 9 files. File 1 = centre (Mid/Mid/Mid); files 2-9 = corners.
# =============================================================================
n_files = 0
for i_ff from 1 to 3
    d_ff = if i_ff = 1 then 0 else if i_ff = 2 then -1 else 1 fi fi
    @levelName: d_ff
    ff_label$ = level$

    # ---------- Step 1: formant shift (Change gender, single pass) ----------
    @shiftFormantsCG: sound, ff_ratio[d_ff]
    ffreq_sound = formant_result
    @measureFormants: ffreq_sound, max_formant_hz * ff_ratio[d_ff]
    step1_ratio = fm_gm / base_ffreq
    @logLine: "  Step 1 Ffreq-" + ff_label$ + ": nominal ratio " + fixed$(ff_ratio[d_ff], 4) +
         ... ", achieved " + fixed$(step1_ratio, 4) + " (scaled ceiling, before Step 2)"

    for i_sd from 1 to 3
        d_sd = i_sd - 2
        for i_m from 1 to 3
            d_m = i_m - 2
            if d_ff = 0
                keep = d_sd = 0 and d_m = 0
            else
                keep = d_sd <> 0 and d_m <> 0
            endif
            if keep
                n_files += 1
                j = n_files
                @levelName: d_m
                lab_m$[j] = level$
                @levelName: d_sd
                lab_sd$[j] = level$
                lab_ff$[j] = ff_label$
                dir_m[j] = d_m
                dir_sd[j] = d_sd
                dir_ff[j] = d_ff
                out_name$[j] = sound_name$ + "_f0mean-" + lab_m$[j] + "_f0SD-" + lab_sd$[j] + "_Ffreq-" + ff_label$
                step1[j] = step1_ratio

                # ---------- Step 2: f0 ----------
                @logLine: "  Step 2 " + out_name$[j]
                if d_ff = 0 and target_mode = 2
                    @synthesizeF0: ffreq_sound, 0, 0, 0
                else
                    @synthesizeF0: ffreq_sound, ln(tgt_gm_hz[d_m]), tgt_sd_ln[d_sd], 1
                endif
                result_sound = synth_result
                f0_iter[j]   = synth_iter
                f0_best[j]   = synth_best_iter
                f0_conv_sd[j] = synth_conv_sd
                f0_conv_m[j]  = synth_conv_m
                f0_mshift[j]  = synth_mshift_st
                f0_slope[j]  = synth_slope
                r_min[j]     = synth_ratio_min
                r_max[j]     = synth_ratio_max
                r_pct[j]     = synth_pct_out
                m_floor[j]   = synth_floor
                m_ceil[j]    = synth_ceil
                m_fmax[j]    = synth_fmax
                @logLine: "      kept iter " + string$(synth_best_iter) + " of " + string$(synth_iter) +
                     ... ": slope " + fixed$(synth_slope, 4) + ", SD " + fixed$(synth_sd_st, 3) +
                     ... " st, gm " + fixed$(synth_gm_st, 3) + " st, PSOLA ratio [" + fixed$(r_min[j], 3) +
                     ... ", " + fixed$(r_max[j], 3) + "], " + fixed$(r_pct[j], 1) + "% of points outside [0.5, 2]"

                # ---------- Step 3 (optional): restore TextGrid intervals ----------
                if restore_textgrid_intervals and mask_n > 0
                    @restoreMasked: result_sound, orig_mono
                endif

                # ---------- Step 4: loudness ----------
                @measureLevel: result_sound
                m_int_before[j] = snd_int
                m_peak_before[j] = snd_peak
                selectObject: result_sound
                Scale intensity: target_intensity_db
                @measureLevel: result_sound
                m_peak_after[j] = snd_peak

                selectObject: result_sound
                Rename: out_name$[j]
                Save as WAV file: output_dir$ + out_name$[j] + ".wav"
                removeObject: result_sound
            endif
        endfor
    endfor
    removeObject: ffreq_sound
endfor

# =============================================================================
# 6. Re-measure the saved files (as written to disk)
# =============================================================================
for j to n_files
    Read from file: output_dir$ + out_name$[j] + ".wav"
    snd_j = selected("Sound")
    @measureF0: snd_j, m_floor[j], m_ceil[j], m_fmax[j]
    @storeF0: j
    @measureFormants: snd_j, max_formant_hz * ff_ratio[dir_ff[j]]
    @storeFmt: j
    @measureFormants: snd_j, max_formant_hz
    m_fgm_fixed[j] = fm_gm
    @measureLevel: snd_j
    m_dur[j] = snd_dur
    m_int_after[j] = snd_int
    removeObject: snd_j

    t_gm_hz[j] = tgt_gm_hz[dir_m[j]]
    t_gm_st[j] = tgt_gm_st[dir_m[j]]
    t_sd_st[j] = tgt_sd_st[dir_sd[j]]
    t_ratio[j] = ff_ratio[dir_ff[j]]
    t_ff[j]    = tgt_ffreq[dir_ff[j]]
    e_gm_st[j] = m_gm_st[j] - t_gm_st[j]
    e_sd_st[j] = m_sd_st[j] - t_sd_st[j]
    a_ratio[j] = m_fgm[j] / base_ffreq
    a_ratio_fixed[j] = m_fgm_fixed[j] / m_fgm_fixed[0]
    e_ff_pct[j] = (a_ratio[j] / t_ratio[j] - 1) * 100
    e_ff_pct_fixed[j] = (a_ratio_fixed[j] / t_ratio[j] - 1) * 100
    null_f0[j] = dir_ff[j] = 0 and target_mode = 2

    # ---------- Warnings ----------
    w$[j] = ""
    nw[j] = 0
    if m_gm_st[j] = undefined or m_sd_st[j] = undefined or m_min[j] = undefined or m_max[j] = undefined
        w$[j] = w$[j] + "f0 measure undefined (NaN); "
        nw[j] += 1
    else
        if m_min[j] <= 0
            w$[j] = w$[j] + "non-positive f0 (" + fixed$(m_min[j], 1) + " Hz); "
            nw[j] += 1
        endif
        if m_max[j] > f0_max_warn_hz
            w$[j] = w$[j] + "f0 max " + fixed$(m_max[j], 1) + " Hz > " + string$(f0_max_warn_hz) + "; "
            nw[j] += 1
        endif
        if m_min[j] < f0_min_warn_hz
            w$[j] = w$[j] + "f0 min " + fixed$(m_min[j], 1) + " Hz < " + string$(f0_min_warn_hz) + "; "
            nw[j] += 1
        endif
    endif
    if m_floor[j] <= meas_pitch_floor_hz and post_measurement_range = 1 and m_min[j] <> undefined
        if m_min[j] < meas_pitch_floor_hz * 1.05
            w$[j] = w$[j] + "f0 min at the measurement floor (" + string$(meas_pitch_floor_hz) + " Hz); "
            nw[j] += 1
        endif
    endif
    if r_min[j] < psola_ratio_min or r_max[j] > psola_ratio_max
        w$[j] = w$[j] + "PSOLA ratio range [" + fixed$(r_min[j], 3) + ", " + fixed$(r_max[j], 3) + "] outside [" + string$(psola_ratio_min) + ", " + string$(psola_ratio_max) + "] (" + fixed$(r_pct[j], 1) + "% of points); "
        nw[j] += 1
    endif
    if not null_f0[j] and f0_conv_sd[j] = 0
        w$[j] = w$[j] + "f0 SD not converged after " + string$(f0_iter[j]) + " iter; "
        nw[j] += 1
    endif
    if not null_f0[j] and f0_conv_m[j] = 0
        w$[j] = w$[j] + "f0 mean not converged after " + string$(f0_iter[j]) + " iter; "
        nw[j] += 1
    endif
    if abs(e_ff_pct[j]) > ffreq_tolerance_pct
        w$[j] = w$[j] + "Ffreq ratio " + fixed$(a_ratio[j], 4) + " vs nominal " + fixed$(t_ratio[j], 4) + " (" + fixed$(e_ff_pct[j], 2) + "%); "
        nw[j] += 1
    endif
    if abs(m_voi[j] - base_voiced) * 100 > voiced_change_warn_pp
        w$[j] = w$[j] + "voiced proportion " + fixed$(m_voi[j], 3) + " vs original " + fixed$(base_voiced, 3) + "; "
        nw[j] += 1
    endif
    if abs(m_dur[j] - base_dur) / base_dur * 100 > duration_change_warn_pct
        w$[j] = w$[j] + "duration " + fixed$(m_dur[j], 3) + " s vs " + fixed$(base_dur, 3) + " s; "
        nw[j] += 1
    endif
    if m_peak_after[j] >= peak_warn
        w$[j] = w$[j] + "peak " + fixed$(m_peak_after[j], 3) + " >= " + string$(peak_warn) + " after intensity scaling" + if m_peak_after[j] > 1 then " (clipped in the 16-bit WAV)" else "" fi + "; "
        nw[j] += 1
    endif
endfor

# =============================================================================
# 7. Report tables
# =============================================================================
procedure f0Row: .label$, .j
    @pad: .label$, 50
    row$ = pad.s$
    @col: m_gm_hz[.j], 1, 7
    @col: m_gm_st[.j], 2, 7
    @col: m_am_hz[.j], 1, 7
    @col: m_sd_hz[.j], 1, 7
    @col: m_sd_ln[.j], 4, 8
    @col: m_sd_st[.j], 3, 7
    @col: m_min[.j], 1, 7
    @col: m_p5[.j], 1, 7
    @col: m_p95[.j], 1, 7
    @col: m_max[.j], 1, 7
    @col: m_voi[.j], 3, 7
    @rpad: fixed$(m_floor[.j], 0) + "-" + fixed$(m_ceil[.j], 0), 10
    row$ = row$ + rpad.s$
    @rpad: string$(m_vraw[.j]) + "/" + string$(m_xhigh[.j]) + "/" + string$(m_xweak[.j]) + "/" + string$(m_xmask[.j]) + "/" + string$(m_xsrc[.j]), 19
    row$ = row$ + rpad.s$
    @logLine: row$
endproc

@logLine: ""
@logLine: "--- Measured f0 (outputs re-measured from the saved WAV files; with exclusion) ---"
@logLine: "    gm = geometric mean; am = arithmetic mean; voiced = voiced frames kept / frames outside TextGrid intervals; range = pitch range used"
@logLine: "    excluded = voiced frames before exclusion / removed by f0 threshold / by voicing strength / by TextGrid / outputs only: where the original was unvoiced"
@logLine: ""
@logLine: "File                                                gm Hz  gm st  am Hz  SD Hz   SD ln  SD st    min     p5    p95    max voiced     range        excluded"
@f0Row: sound_name$ + " [ORIGINAL, protocol]", 0
@f0Row: sound_name$ + " [ORIGINAL, fixed range]", -1
for j to n_files
    @f0Row: out_name$[j], j
endfor

@logLine: ""
@logLine: "--- Measured formants (TextGrid intervals excluded if any; Burg ceiling scaled by the nominal ratio), duration, loudness ---"
@logLine: ""
@logLine: "File                                                   F1      F2      F3      F4  gmF1-4 gm fixed   dur s int pre int post pk pre pk post"
for j from 0 to n_files
    if j = 0
        @pad: sound_name$ + " [ORIGINAL]", 50
    else
        @pad: out_name$[j], 50
    endif
    row$ = pad.s$
    @col: m_f1[j], 1, 7
    @col: m_f2[j], 1, 8
    @col: m_f3[j], 1, 8
    @col: m_f4[j], 1, 8
    @col: m_fgm[j], 1, 8
    @col: m_fgm_fixed[j], 1, 9
    @col: m_dur[j], 4, 8
    if j = 0
        row$ = row$ + "        -"
    else
        @col: m_int_before[j], 2, 9
    endif
    @col: m_int_after[j], 2, 9
    if j = 0
        row$ = row$ + "      -"
    else
        @col: m_peak_before[j], 3, 7
    endif
    @col: m_peak_after[j], 3, 8
    @logLine: row$
endfor

@logLine: ""
@logLine: "--- Target vs achieved ---"
@logLine: "    f0 errors in semitones; Ffreq = achieved / nominal ratio (scaled ceiling; fixed ceiling in brackets)"
@logLine: ""
@logLine: "File                                              tgt gm Hz ach gm Hz  err st  tgt SD st ach SD st  err st  nom ratio ach ratio  err %  (fixed %)  it  slope  PSOLA min  max  %out"
for j to n_files
    @pad: out_name$[j], 50
    row$ = pad.s$
    @col: t_gm_hz[j], 2, 9
    @col: m_gm_hz[j], 2, 10
    @col: e_gm_st[j], 3, 8
    @col: t_sd_st[j], 3, 11
    @col: m_sd_st[j], 3, 10
    @col: e_sd_st[j], 3, 8
    @col: t_ratio[j], 4, 11
    @col: a_ratio[j], 4, 10
    @col: e_ff_pct[j], 2, 7
    @fx: e_ff_pct_fixed[j], 2
    @rpad: "(" + fx$ + ")", 11
    row$ = row$ + rpad.s$
    @rpad: string$(f0_best[j]) + "/" + string$(f0_iter[j]), 5
    row$ = row$ + rpad.s$
    @col: f0_slope[j], 3, 7
    @col: r_min[j], 3, 11
    @col: r_max[j], 3, 6
    @col: r_pct[j], 1, 6
    @logLine: row$
endfor

# Orthogonality among corners
max_gm_dev = 0
max_sd_dev = 0
max_ff_dev_pct = 0
for a to n_files
    for b to n_files
        if a < b and dir_ff[a] <> 0 and dir_ff[b] <> 0
            if dir_m[a] = dir_m[b] and dir_ff[a] = dir_ff[b] and dir_sd[a] <> dir_sd[b]
                max_gm_dev = max(max_gm_dev, abs(m_gm_st[a] - m_gm_st[b]))
            endif
            if dir_sd[a] = dir_sd[b] and dir_ff[a] = dir_ff[b] and dir_m[a] <> dir_m[b]
                max_sd_dev = max(max_sd_dev, abs(m_sd_st[a] - m_sd_st[b]))
            endif
            if dir_ff[a] = dir_ff[b]
                max_ff_dev_pct = max(max_ff_dev_pct, abs(m_fgm[a] - m_fgm[b]) / t_ff[a] * 100)
            endif
        endif
    endfor
endfor
@logLine: ""
@logLine: "--- Orthogonality (largest deviations among the 8 corner files) ---"
@logLine: "  f0 geometric mean across f0 SD levels : " + fixed$(max_gm_dev, 3) + " st"
@logLine: "  f0 SD across f0 mean levels           : " + fixed$(max_sd_dev, 3) + " st"
@logLine: "  Ffreq across f0 levels                : " + fixed$(max_ff_dev_pct, 2) + "%"
@logLine: ""
@logLine: "--- Centre file (Mid/Mid/Mid) vs original ---"
if target_mode = 2
    @logLine: "  f0 gm  : " + fixed$(m_gm_st[1] - m_gm_st[0], 3) + " st (null manipulation)"
else
    @logLine: "  f0 gm  : " + fixed$(m_gm_st[1] - m_gm_st[0], 3) + " st (required shift " + fixed$(shift_st[0], 3) + " st; error " + fixed$(e_gm_st[1], 3) + " st)"
endif
@logLine: "  f0 SD  : " + fixed$(m_sd_st[1] - m_sd_st[0], 3) + " st"
@logLine: "  voiced : " + fixed$((m_voi[1] - m_voi[0]) * 100, 2) + " pp"
@logLine: "  Ffreq  : " + fixed$(m_fgm[1] - m_fgm[0], 1) + " Hz (" + fixed$((m_fgm[1] / m_fgm[0] - 1) * 100, 2) + "%)"
@logLine: "  dur    : " + fixed$(m_dur[1] - m_dur[0], 4) + " s"
if target_mode = 2 and (abs(e_gm_st[1]) > mean_tolerance_st or abs(e_sd_st[1]) > sd_tolerance_st)
    @logLine: "  NOTE: the centre file is a single null resynthesis (no iteration), so its deviation"
    @logLine: "        from the original is processing noise. It exceeds mean_tolerance_st and/or"
    @logLine: "        sd_tolerance_st here: these tolerances are below the noise floor of the pipeline"
    @logLine: "        for this recording."
endif

@logLine: ""
@logLine: "--- WARNINGS ---"
n_warn_total = 0
for j to n_files
    if nw[j] > 0
        @logLine: "  " + out_name$[j] + ": " + w$[j]
        n_warn_total += nw[j]
    endif
endfor
if n_warn_total = 0
    @logLine: "  none"
endif
@logLine: ""
@logLine: string$(n_files) + " files saved to " + output_dir$
@logLine: "Report: " + report_path$

# =============================================================================
# 8. CSV (one row per file; the original is included as reference rows)
# =============================================================================
if write_csv
    lead0$ = sound_name$ + "," + target_mode$ + "," + string$(k_f0mean) + "," + string$(k_f0sd_high) + "," + string$(k_f0sd_low) + "," + string$(k_formant)
    writeFileLine: csv_path$, "recording,target_mode,k_f0mean,k_f0sd_high,k_f0sd_low,k_formant,file,f0mean_level,f0sd_level,ffreq_level,",
    ... "pitch_floor_hz,pitch_ceiling_hz,n_voiced_raw,excluded_f0_high,excluded_weak,excluded_textgrid,excluded_source_unvoiced,f0_gm_hz,f0_gm_st,f0_am_hz,f0_sd_hz,f0_sd_ln,f0_sd_st,",
    ... "f0_min_hz,f0_p5_hz,f0_p95_hz,f0_max_hz,voiced_prop,F1,F2,F3,F4,ffreq_gm,ffreq_gm_fixed_ceiling,duration_s,",
    ... "intensity_before_db,intensity_after_db,peak_before,peak_after,",
    ... "target_gm_hz,required_shift_st,target_sd_st,nominal_ffreq_ratio,achieved_ffreq_ratio,achieved_ffreq_ratio_fixed,step1_ffreq_ratio,",
    ... "err_gm_st,err_sd_st,err_ffreq_pct,err_ffreq_pct_fixed,",
    ... "f0_iter,f0_iter_kept,f0_sd_converged,f0_mean_converged,f0_slope,f0_mean_correction_st,",
    ... "psola_ratio_min,psola_ratio_max,psola_pct_outside,n_warnings,warnings"
    for j from -1 to n_files
        if j = 0
            lead$ = lead0$ + ",ORIGINAL_protocol,Original,Original,Original"
        elsif j = -1
            lead$ = lead0$ + ",ORIGINAL_fixed_range,Original,Original,Original"
        else
            lead$ = lead0$ + "," + out_name$[j] + "," + lab_m$[j] + "," + lab_sd$[j] + "," + lab_ff$[j]
        endif
        row$ = lead$ + "," + fixed$(m_floor[j], 2) + "," + fixed$(m_ceil[j], 2)
        row$ = row$ + "," + string$(m_vraw[j]) + "," + string$(m_xhigh[j]) + "," + string$(m_xweak[j]) + "," + string$(m_xmask[j]) + "," + string$(m_xsrc[j])
        row$ = row$ + "," + string$(m_gm_hz[j]) + "," + string$(m_gm_st[j]) + "," + string$(m_am_hz[j])
        row$ = row$ + "," + string$(m_sd_hz[j]) + "," + string$(m_sd_ln[j]) + "," + string$(m_sd_st[j])
        row$ = row$ + "," + string$(m_min[j]) + "," + string$(m_p5[j]) + "," + string$(m_p95[j]) + "," + string$(m_max[j])
        row$ = row$ + "," + string$(m_voi[j])
        if j >= 0
            row$ = row$ + "," + string$(m_f1[j]) + "," + string$(m_f2[j]) + "," + string$(m_f3[j]) + "," + string$(m_f4[j])
            row$ = row$ + "," + string$(m_fgm[j]) + "," + string$(m_fgm_fixed[j]) + "," + string$(m_dur[j])
        else
            row$ = row$ + ",,,,,,,"
        endif
        if j >= 1
            row$ = row$ + "," + string$(m_int_before[j]) + "," + string$(m_int_after[j]) + "," + string$(m_peak_before[j]) + "," + string$(m_peak_after[j])
            row$ = row$ + "," + string$(t_gm_hz[j]) + "," + string$(shift_st[dir_m[j]]) + "," + string$(t_sd_st[j])
            row$ = row$ + "," + string$(t_ratio[j]) + "," + string$(a_ratio[j]) + "," + string$(a_ratio_fixed[j]) + "," + string$(step1[j])
            row$ = row$ + "," + string$(e_gm_st[j]) + "," + string$(e_sd_st[j]) + "," + string$(e_ff_pct[j]) + "," + string$(e_ff_pct_fixed[j])
            row$ = row$ + "," + string$(f0_iter[j]) + "," + string$(f0_best[j]) + "," + string$(f0_conv_sd[j]) + "," + string$(f0_conv_m[j])
            row$ = row$ + "," + string$(f0_slope[j]) + "," + string$(f0_mshift[j])
            row$ = row$ + "," + string$(r_min[j]) + "," + string$(r_max[j]) + "," + string$(r_pct[j])
            row$ = row$ + "," + string$(nw[j]) + ",""" + w$[j] + """"
        elsif j = 0
            row$ = row$ + ",," + string$(m_int_after[0]) + ",," + string$(m_peak_after[0])
            row$ = row$ + ",,,,,,,,,,,,,,,,,,,,,,"
        else
            row$ = row$ + ",,,,,,,,,,,,,,,,,,,,,,,,,,"
        endif
        appendFileLine: csv_path$, row$
    endfor
endif

removeObject: sound, orig_mono, src_pitch
