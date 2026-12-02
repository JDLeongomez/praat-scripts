# =============================================================================
# IDS_source_diagnostic.praat - diagnostic of one source recording
# Version: v2.0 (2026-12-02)
# Author : Juan David Leongomez - Universidad El Bosque
# Tested with: Praat 7.0.03 (November 8 2026)
# Depends on : Praat >= 7; ../IDS_procedures.praat; --FULL-TRUST is needed
#              to write files when run headless.
# Usage      : called by IDS_batch.praat for every recording; standalone:
#              praat --run --FULL-TRUST tools/IDS_source_diagnostic.praat
#                rec.wav "" out.csv yes 2 0.1 3 0.7 500 257 3.8 0.197 0.471
#                211 313 2.3 5.8 70 600 75
# Sources    : population constants from Hilton et al. (2022), Nature Human
#              Behaviour, 6(11), 1545-1556,
#              https://doi.org/10.1038/s41562-022-01410-x. Original code.
#
# SPDX-License-Identifier: MIT
# License: MIT. Copyright (c) 2026 Juan David Leongomez
# =============================================================================
# Purpose: diagnostic of one original recording under the measurement protocol
# (automatic exclusion of spurious f0, analysis range pitch_floor_hz to
# pitch_ceiling_hz; optional exclusion TextGrid):
#   duration, channels, sampling frequency, peak level, intensity,
#   voiced proportion, geometric-mean f0, f0 SD (st), frames excluded,
#   z-scores against the population
#     z_mean = (ln gm - ln pop_geomean_hz) / sigma_f0mean
#     z_sd   = (ln SD_st - ln pop_sd_st) / sigma_f0sd
#   flags: gm outside [gm_min_hz, gm_max_hz], SD outside [sd_min_st,
#   sd_max_st], peak >= 0.99 (possible clipping);
#   f0-mean shifts that the absolute levels require at k = 1.5 and 2;
#   optionally (Search_max_k), the largest k_f0sd_high and k_f0sd_low (step
#   k_step, up to k_max) such that none of the f0 corners at k_f0mean =
#   search_k_f0mean (formants at Mid) triggers a warning: High corners LH and
#   HH for k_f0sd_high, Low corners LL and HL for k_f0sd_low. The search goes
#   upwards and stops at the first k with a warning; the warnings of that
#   first failing k are reported. If the first step already fails, the
#   largest k is reported as 0.
# One row is appended to Output_csv (header written if the file is new).
# =============================================================================

include ../IDS_procedures.praat

form Source recording diagnostic
    sentence Input_file /path/to/recording.wav
    sentence Exclude_textgrid
    sentence Output_csv /path/to/source_diagnostic.csv
    boolean Search_max_k 1
    positive search_k_f0mean 2
    positive k_step 0.1
    positive k_max 3
    positive min_voicing_strength 0.7
    positive f0_exclude_above_hz 500
    positive pop_geomean_hz 257
    positive pop_sd_st 3.8
    positive sigma_f0mean 0.197
    positive sigma_f0sd 0.471
    positive gm_min_hz 211
    positive gm_max_hz 313
    positive sd_min_st 2.3
    positive sd_max_st 5.8
    positive target_intensity_db 70
    positive f0_max_warn_hz 600
    positive f0_min_warn_hz 75
endform

pitch_floor_hz = 100
pitch_ceiling_hz = 500
meas_pitch_floor_hz = 60
meas_pitch_ceiling_hz = 1000
post_measurement_range = 1
sd_tolerance_st = 0.05
mean_tolerance_st = 0.05
max_iter = 5
number_of_formants = 5
f0_smooth_bw = 0
f0_softcap = 0
f0_softcap_hz = f0_max_warn_hz
softcap_knee_st = 3
use_auto_exclusion = 1
trace_iterations = 0
procedure logLine: .txt$
    appendInfoLine: .txt$
endproc

Read from file: input_file$
sound = selected("Sound")
name$ = selected$("Sound")
nch = Get number of channels
sf = Get sampling frequency
@measureLevel: sound
dur = snd_dur
peak = snd_peak
intensity = snd_int
if exclude_textgrid$ <> ""
    @readMask: exclude_textgrid$
endif
@measureF0: sound, pitch_floor_hz, pitch_ceiling_hz, f0_exclude_above_hz
base_gm_hz = f0_gm_hz
base_sd_st = f0_sd_st
base_sd_ln = f0_sd_ln
base_voiced = f0_voiced
x_high = f0_excl_high
x_weak = f0_excl_weak
x_mask = f0_excl_mask
v_raw = f0_voiced_raw
base_sd_hz = f0_sd_hz
base_min = f0_min
base_max = f0_max
z_mean = (ln(base_gm_hz) - ln(pop_geomean_hz)) / sigma_f0mean
z_sd = (ln(base_sd_st) - ln(pop_sd_st)) / sigma_f0sd
flags$ = ""
if base_gm_hz < gm_min_hz or base_gm_hz > gm_max_hz
    flags$ = flags$ + "geometric mean outside " + string$(gm_min_hz) + "-" + string$(gm_max_hz) + " Hz; "
endif
if base_sd_st < sd_min_st or base_sd_st > sd_max_st
    flags$ = flags$ + "f0 SD outside " + string$(sd_min_st) + "-" + string$(sd_max_st) + " st; "
endif
if peak >= 0.99
    flags$ = flags$ + "peak >= 0.99 (possible clipping); "
endif

# ----- Largest clean k_f0sd_high / k_f0sd_low -----
max_kh$ = "NA"
max_kl$ = "NA"
fail_kh_w$ = ""
fail_kl_w$ = ""
if search_max_k
    selectObject: sound
    src_pitch = To Pitch (ac): 0.0, pitch_floor_hz, 15, "no", 0.03, 0.45, 0.01, 0.35, 0.14, pitch_ceiling_hz
    @excludeFrames: f0_exclude_above_hz
    restrict_src_pitch = src_pitch
    @shiftFormantsCG: sound, 1
    fsound = formant_result
    for side to 2
        # side 1 = High SD (k_f0sd_high), side 2 = Low SD (k_f0sd_low)
        ds = if side = 1 then 1 else -1 fi
        best_k = 0
        fail_w$ = ""
        k = k_step
        done = 0
        while not done and k <= k_max + 1e-9
            tgt_sd_ln = base_sd_ln * exp(ds * k * sigma_f0sd)
            any_w$ = ""
            for im to 2
                dm = if im = 1 then -1 else 1 fi
                tgt_gm = pop_geomean_hz * exp(dm * search_k_f0mean * sigma_f0mean)
                @synthesizeF0: fsound, ln(tgt_gm), tgt_sd_ln, 1
                res = synth_result
                selectObject: res
                Scale intensity: target_intensity_db
                @measureLevel: res
                pk = snd_peak
                @measureF0: res, synth_floor, synth_ceil, synth_fmax
                removeObject: res
                @cellWarnings: base_voiced, pk, 1
                if cell_nw > 0
                    any_w$ = any_w$ + if dm < 0 then "L" else "H" fi + if ds < 0 then "L" else "H" fi + ": " + cell_w$
                endif
            endfor
            if any_w$ = ""
                best_k = k
                k = k + k_step
            else
                fail_w$ = "k=" + fixed$(k, 2) + " " + any_w$
                done = 1
            endif
        endwhile
        if side = 1
            max_kh$ = fixed$(best_k, 2)
            fail_kh_w$ = fail_w$
        else
            max_kl$ = fixed$(best_k, 2)
            fail_kl_w$ = fail_w$
        endif
    endfor
    removeObject: fsound, src_pitch
    restrict_src_pitch = 0
endif

if not fileReadable(output_csv$)
    writeFileLine: output_csv$, "recording,duration_s,channels,sampling_hz,peak,intensity_db,",
    ... "n_voiced_raw,excluded_f0_high,excluded_weak,excluded_textgrid,voiced_prop,",
    ... "gm_hz,sd_st,sd_hz,f0_min_hz,f0_max_hz,z_mean,z_sd,flags,",
    ... "shift_st_low_k1.5,shift_st_mid,shift_st_high_k1.5,shift_st_low_k2,shift_st_high_k2,",
    ... "search_k_f0mean,max_k_f0sd_high,first_fail_high,max_k_f0sd_low,first_fail_low"
endif
row$ = name$ + "," + fixed$(dur, 3) + "," + string$(nch) + "," + string$(sf) + "," + fixed$(peak, 3) + "," + fixed$(intensity, 2)
row$ = row$ + "," + string$(v_raw) + "," + string$(x_high) + "," + string$(x_weak) + "," + string$(x_mask) + "," + fixed$(base_voiced, 3)
row$ = row$ + "," + fixed$(base_gm_hz, 2) + "," + fixed$(base_sd_st, 3) + "," + fixed$(base_sd_hz, 2) + "," + fixed$(base_min, 1) + "," + fixed$(base_max, 1)
row$ = row$ + "," + fixed$(z_mean, 3) + "," + fixed$(z_sd, 3) + ",""" + flags$ + """"
row$ = row$ + "," + fixed$(12 * log2(pop_geomean_hz * exp(-1.5 * sigma_f0mean) / base_gm_hz), 2)
row$ = row$ + "," + fixed$(12 * log2(pop_geomean_hz / base_gm_hz), 2)
row$ = row$ + "," + fixed$(12 * log2(pop_geomean_hz * exp(1.5 * sigma_f0mean) / base_gm_hz), 2)
row$ = row$ + "," + fixed$(12 * log2(pop_geomean_hz * exp(-2 * sigma_f0mean) / base_gm_hz), 2)
row$ = row$ + "," + fixed$(12 * log2(pop_geomean_hz * exp(2 * sigma_f0mean) / base_gm_hz), 2)
row$ = row$ + "," + string$(search_k_f0mean) + "," + max_kh$ + ",""" + fail_kh_w$ + """," + max_kl$ + ",""" + fail_kl_w$ + """"
appendFileLine: output_csv$, row$
appendInfoLine: name$, ": gm ", fixed$(base_gm_hz, 1), " Hz, SD ", fixed$(base_sd_st, 2), " st, max k_f0sd_high ", max_kh$, ", max k_f0sd_low ", max_kl$
removeObject: sound
