# =============================================================================
# IDS_procedures.praat - shared procedures of the IDS manipulation pipeline
# Version: v2.0 (2026-12-02)
# Author : Juan David Leongomez - Universidad El Bosque
# Tested with: Praat 7.0.03 (November 8 2026)
# Depends on : Praat >= 7. Not run directly: included by
#              IDS_manipulation_v2.praat and tools/IDS_source_diagnostic.praat.
# Usage      : include IDS_procedures.praat   (path relative to the caller)
# Sources    : original code; uses Praat's built-in "Change gender" and
#              Manipulation/overlap-add (PSOLA). No third-party script code.
# Purpose    : f0 exclusion, measurement protocol, formant shift, iterative
#              f0 synthesis and warning checks.
#
# Optional settings the caller must also set (IDS_manipulation_v2.praat: f0
# smoothing and softcap off, trace on; tools/IDS_source_diagnostic.praat:
# all off):
#   f0_smooth_bw (0 = off), f0_softcap (0/1), f0_softcap_hz,
#   softcap_knee_st, trace_iterations (0/1, used by @synthesizeF0).
# The caller must also define procedure @logLine: .txt$ (used by
# @synthesizeF0 for the iteration trace).
#
# Globals the caller must define before using these procedures:
#   pitch_floor_hz, pitch_ceiling_hz, meas_pitch_floor_hz,
#   number_of_formants, max_iter,
#   sd_tolerance_st, mean_tolerance_st, post_measurement_range (1 = Adapted)
#   f0_smooth_bw (0 = off), f0_softcap (0/1), f0_softcap_hz, softcap_knee_st
#   use_auto_exclusion (0/1), min_voicing_strength, f0_exclude_above_hz
#   (the caller must define these three as well)
# Globals set by @readMask: mask_n, mask_a[], mask_b[] (interval bounds, used
#   to restore the original signal), mask_cond$ (measurement condition: the
#   intervals widened by restore_ramp_s on each side, so that the crossfade
#   zones, which mix original and processed signal, are not measured either)
#
# Author: Juan David Leongomez - Universidad El Bosque
# SPDX-License-Identifier: MIT
# License: MIT. Copyright (c) 2026 Juan David Leongomez
# =============================================================================

st_per_ln = 12 / ln(2)
restore_ramp_s = 0.01
cg_seed = 1
mask_n = 0
mask_cond$ = "0"
restrict_src_pitch = 0

# -----------------------------------------------------------------------------
# Automatic exclusion of spurious f0 frames (applied to the selected Pitch)
#   A voiced frame is set to unvoiced if
#     f0 > .fmax                              (f0_exclude_above_hz for originals;
#                                              the same value mapped through the
#                                              f0 transform for outputs), or
#     strength of the chosen candidate < min_voicing_strength
#   (only when use_auto_exclusion = 1), or if it lies in an exclusion
#   interval of the optional TextGrid (mask_n > 0).
#   Output globals: excl_n_voiced (voiced before exclusion), excl_n_high,
#   excl_n_weak, excl_n_mask (frames removed by each criterion, in this order)
# -----------------------------------------------------------------------------
procedure excludeFrames: .fmax
    .p = selected("Pitch")
    .nf = Get number of frames
    excl_n_voiced = Count voiced frames
    excl_n_high = 0
    excl_n_weak = 0
    excl_n_mask = 0
    if use_auto_exclusion
        .t = Tabulate candidates
        .nr = Get number of rows
        excl_str# = zero# (.nf)
        .prev = 0
        for .r to .nr
            .fr = Get value: .r, "frame"
            if .fr <> .prev
                excl_str# [.fr] = Get value: .r, "strength"
                .prev = .fr
            endif
        endfor
        removeObject: .t
        selectObject: .p
        for .i to .nf
            .f = Get value in frame: .i, "Hertz"
            if .f <> undefined
                if .f > .fmax
                    excl_n_high += 1
                elsif excl_str# [.i] < min_voicing_strength
                    excl_n_weak += 1
                endif
            endif
        endfor
        Formula: "if self > 0 and (self > .fmax or excl_str# [col] < min_voicing_strength) then 0 else self fi"
    endif
    if mask_n > 0
        .v1 = Count voiced frames
        @maskPitch
        .v2 = Count voiced frames
        excl_n_mask = .v1 - .v2
    endif
endproc

# -----------------------------------------------------------------------------
# Exclusion mask: every non-empty interval of tier 1 is non-speech.
# -----------------------------------------------------------------------------
procedure readMask: .path$
    mask_n = 0
    mask_cond$ = "0"
    if .path$ <> ""
        Read from file: .path$
        .tg = selected("TextGrid")
        .ni = Get number of intervals: 1
        for .i to .ni
            .lab$ = Get label of interval: 1, .i
            .lab$ = replace_regex$(.lab$, "^\s+|\s+$", "", 0)
            if .lab$ <> ""
                mask_n += 1
                mask_a[mask_n] = Get start time of interval: 1, .i
                mask_b[mask_n] = Get end time of interval: 1, .i
            endif
        endfor
        removeObject: .tg
        for .i to mask_n
            .c$ = "(x >= " + fixed$(mask_a[.i] - restore_ramp_s, 6) + " and x <= " + fixed$(mask_b[.i] + restore_ramp_s, 6) + ")"
            if .i = 1
                mask_cond$ = .c$
            else
                mask_cond$ = mask_cond$ + " or " + .c$
            endif
        endfor
    endif
endproc

procedure inMask: .t
    in_mask = 0
    for .i to mask_n
        if .t >= mask_a[.i] - restore_ramp_s and .t <= mask_b[.i] + restore_ramp_s
            in_mask = 1
        endif
    endfor
endproc

# Pitch object (selected) -> frames inside the mask set to unvoiced
procedure maskPitch
    if mask_n > 0
        Formula: "if " + mask_cond$ + " then 0 else self fi"
    endif
endproc

# -----------------------------------------------------------------------------
# f0 statistics under the measurement protocol: frames removed by
# @excludeFrames (.fmax = f0 exclusion threshold) are ignored
#   Output globals: f0_gm_st, f0_gm_hz, f0_lnmean, f0_am_hz, f0_sd_hz,
#                   f0_sd_st, f0_sd_ln, f0_min, f0_max, f0_p5, f0_p95,
#                   f0_voiced (voiced frames / unmasked frames)
# -----------------------------------------------------------------------------
procedure measureF0: .snd, .floor, .ceil, .fmax
    selectObject: .snd
    .p = To Pitch (ac): 0.0, .floor, 15, "no", 0.03, 0.45, 0.01, 0.35, 0.14, .ceil
    @excludeFrames: .fmax
    # Outputs only: keep a voiced frame only if the original had a kept voiced
    # frame at that time (restrict_src_pitch = ID of the original's Pitch after
    # exclusion; 0 = off). Removes spurious f0 found in fricatives, breaths
    # and pauses of the output.
    f0_excl_src = 0
    if restrict_src_pitch > 0
        selectObject: .p
        .nf2 = Get number of frames
        srcvoice_keep# = zero# (.nf2)
        for .i to .nf2
            selectObject: .p
            .f = Get value in frame: .i, "Hertz"
            if .f <> undefined
                .t = Get time from frame number: .i
                selectObject: restrict_src_pitch
                .fs = Get value at time: .t, "Hertz", "nearest"
                if .fs = undefined
                    f0_excl_src += 1
                else
                    srcvoice_keep# [.i] = 1
                endif
            endif
        endfor
        selectObject: .p
        Formula: "if self > 0 and srcvoice_keep# [col] = 0 then 0 else self fi"
    endif
    selectObject: .p
    f0_excl_high = excl_n_high
    f0_excl_weak = excl_n_weak
    f0_excl_mask = excl_n_mask
    f0_voiced_raw = excl_n_voiced
    f0_gm_st  = Get mean: 0, 0, "semitones re 100 Hz"
    f0_gm_hz  = 100 * 2 ^ (f0_gm_st / 12)
    f0_lnmean = ln(100) + f0_gm_st / st_per_ln
    f0_am_hz  = Get mean: 0, 0, "Hertz"
    f0_sd_hz  = Get standard deviation: 0, 0, "Hertz"
    f0_sd_st  = Get standard deviation: 0, 0, "semitones"
    f0_sd_ln  = f0_sd_st / st_per_ln
    f0_min    = Get minimum: 0, 0, "Hertz", "parabolic"
    f0_max    = Get maximum: 0, 0, "Hertz", "parabolic"
    f0_p5     = Get quantile: 0, 0, 0.05, "Hertz"
    f0_p95    = Get quantile: 0, 0, 0.95, "Hertz"
    .nv = Count voiced frames
    .nf = Get number of frames
    .nu = .nf
    if mask_n > 0
        .nu = 0
        for .i to .nf
            .t = Get time from frame number: .i
            @inMask: .t
            .nu += 1 - in_mask
        endfor
    endif
    f0_voiced = .nv / .nu
    removeObject: .p
endproc

# -----------------------------------------------------------------------------
# Formants (Burg) with the exclusion mask; ceiling given
#   Output globals: fm_f1..fm_f4, fm_gm (geometric mean of F1-F4)
# -----------------------------------------------------------------------------
procedure measureFormants: .snd, .ceiling
    selectObject: .snd
    .fmt = To Formant (burg): 0.0, number_of_formants, .ceiling, 0.025, 50
    if mask_n > 0
        Formula (frequencies): "if " + mask_cond$ + " then undefined else self fi"
    endif
    fm_f1 = Get mean: 1, 0, 0, "Hertz"
    fm_f2 = Get mean: 2, 0, 0, "Hertz"
    fm_f3 = Get mean: 3, 0, 0, "Hertz"
    fm_f4 = Get mean: 4, 0, 0, "Hertz"
    fm_gm = (fm_f1 * fm_f2 * fm_f3 * fm_f4) ^ 0.25
    removeObject: .fmt
endproc

# Duration, whole-file intensity (dB, as used by "Scale intensity"), peak
procedure measureLevel: .snd
    selectObject: .snd
    snd_dur  = Get total duration
    snd_int  = Get intensity (dB)
    snd_peak = Get absolute extremum: 0, 0, "None"
    snd_rms  = Get root-mean-square: 0, 0
endproc

# -----------------------------------------------------------------------------
# Formant shift (Praat Change gender): resampling + PSOLA, with
# new pitch median 0 (pitch unchanged), pitch range factor 1, duration 1.
#   Output: formant_result (Sound ID, caller removes)
# -----------------------------------------------------------------------------
procedure shiftFormantsCG: .snd, .ratio
    # "Change gender" uses Praat's random generator internally, so its output
    # differs between runs. A fixed seed (cg_seed) makes the stimuli
    # reproducible; the generator is reset to unpredictable afterwards.
    # "Change gender" accepts mono sounds only (the outputs are mono anyway).
    random_initializeWithSeedUnsafelyButPredictably (cg_seed)
    selectObject: .snd
    .nch = Get number of channels
    if .nch > 1
        .mono = Convert to mono
        formant_result = Change gender: pitch_floor_hz, pitch_ceiling_hz, .ratio, 0, 1, 1
        removeObject: .mono
    else
        formant_result = Change gender: pitch_floor_hz, pitch_ceiling_hz, .ratio, 0, 1, 1
    endif
    random_initializeSafelyAndUnpredictably ()
endproc

# -----------------------------------------------------------------------------
# Restore the original content inside the exclusion intervals
#   .out is modified in place; .orig must be mono with the same sampling.
#   10-ms linear crossfades are placed outside each interval, so the
#   interval itself is the original signal sample by sample.
# -----------------------------------------------------------------------------
procedure restoreMasked: .out, .orig
    if mask_n > 0
        selectObject: .out
        .w = Copy: "mask_weight"
        Formula: "0"
        for .i to mask_n
            .a = mask_a[.i] - restore_ramp_s
            .b = mask_b[.i] + restore_ramp_s
            Formula: "if x >= .a and x <= .b then max(self, min(1, min((x - .a) / restore_ramp_s, (.b - x) / restore_ramp_s))) else self fi"
        endfor
        selectObject: .out
        Formula: "self * (1 - object[.w]) + object[.orig] * object[.w]"
        removeObject: .w
    endif
endproc

# -----------------------------------------------------------------------------
# Pitch range used to measure a manipulated sound (Adapted / Fixed)
#   Adapted: analysis range mapped through the applied transform
#            (lower end with slope .sl, upper end with slope .su)
# -----------------------------------------------------------------------------
procedure postRange: .m, .sl, .su, .c
    if post_measurement_range = 1
        post_floor = exp(.m + .sl * (ln(pitch_floor_hz)   - .c))
        post_ceil  = exp(.m + .su * (ln(pitch_ceiling_hz) - .c))
        if post_floor < meas_pitch_floor_hz
            post_floor = meas_pitch_floor_hz
        endif
        post_fmax  = exp(.m + .su * (ln(f0_exclude_above_hz) - .c))
    else
        post_floor = meas_pitch_floor_hz
        post_ceil  = meas_pitch_ceiling_hz
        post_fmax  = exp(.m + .su * (ln(f0_exclude_above_hz) - .c))
    endif
endproc

# -----------------------------------------------------------------------------
# synthesizeF0 - log-domain f0 transform + PSOLA, iterative
#   ln f0'(t) = m + s * (ln f0(t) - c)
#   c = mean ln f0 of the (masked) source PitchTier; s0 = target SD / tier SD.
#   .mode: 0 = null pass (s = 1, m = c, single pass)
#          1 = iterate on SD (slope) and mean (m)
#   Options (globals): f0_smooth_bw > 0 smooths the source Pitch first;
#   f0_softcap = 1 applies a soft ceiling at f0_softcap_hz in the semitone
#   domain (tanh knee softcap_knee_st below it) and iterates the slope of
#   the lower half only, so that the target SD is reached by expanding the
#   lower half.
#   Outputs: synth_result (Sound, caller removes), synth_iter,
#   synth_best_iter, synth_conv_sd, synth_conv_m, synth_slope,
#   synth_slope_low, synth_mshift_st, synth_sd_st, synth_gm_st,
#   synth_ratio_min, synth_ratio_max, synth_pct_out, synth_floor,
#   synth_ceil, synth_tier_lnmean, synth_tier_lnsd
# -----------------------------------------------------------------------------
procedure synthesizeF0: .snd, .tgt_lnmean, .tgt_lnsd, .mode
    selectObject: .snd
    .pitch = To Pitch (ac): 0.0, pitch_floor_hz, 15, "no", 0.03, 0.45,
                          ... 0.01, 0.35, 0.14, pitch_ceiling_hz
    @excludeFrames: f0_exclude_above_hz
    if f0_smooth_bw > 0
        .ps = Smooth: f0_smooth_bw
        removeObject: .pitch
        .pitch = .ps
    endif
    selectObject: .pitch
    .pt_src = Down to PitchTier
    removeObject: .pitch
    selectObject: .pt_src
    .np = Get number of points
    .sum = 0
    .sum2 = 0
    for .ip to .np
        .v = Get value at index: .ip
        .lv[.ip] = ln(.v)
        .sum += .lv[.ip]
    endfor
    .c = .sum / .np
    for .ip to .np
        .sum2 += (.lv[.ip] - .c) ^ 2
    endfor
    .c_sd = sqrt(.sum2 / (.np - 1))
    synth_tier_lnmean = .c
    synth_tier_lnsd = .c_sd

    selectObject: .snd
    .manip = To Manipulation: 0.01, pitch_floor_hz, pitch_ceiling_hz

    if .mode = 0
        .s = 1
        .m = .c
        .tgt_lnmean = .c
        .tgt_lnsd = .c_sd
    else
        .s = .tgt_lnsd / .c_sd
        .m = .tgt_lnmean
    endif
    .su = .s
    .sl = .s
    .tgt_sd_st = .tgt_lnsd * st_per_ln
    .tgt_gm_st = (.tgt_lnmean - ln(100)) * st_per_ln
    .capst = 12 * log2(f0_softcap_hz / 100)
    .knee = .capst - softcap_knee_st
    .w = softcap_knee_st

    .iter = 0
    .done = 0
    .best = 0
    .best_err = 1e9
    while .done = 0
        .iter += 1
        selectObject: .pt_src
        .pt = Copy: "pt_mod"
        if f0_softcap
            Formula: "100 * 2 ^ ((if ((.m + (if ln(self) >= .c then .su else .sl fi) * (ln(self) - .c)) - ln(100)) * st_per_ln > .knee then .knee + .w * tanh((((.m + (if ln(self) >= .c then .su else .sl fi) * (ln(self) - .c)) - ln(100)) * st_per_ln - .knee) / .w) else ((.m + (if ln(self) >= .c then .su else .sl fi) * (ln(self) - .c)) - ln(100)) * st_per_ln fi) / 12)"
        else
            Formula: "exp(.m + (if ln(self) >= .c then .su else .sl fi) * (ln(self) - .c))"
        endif

        # Local PSOLA ratio (target / source) at every PitchTier point
        .rmin = 1e9
        .rmax = 0
        .nout = 0
        for .ip to .np
            selectObject: .pt
            .vn = Get value at index: .ip
            .r = .vn / exp(.lv[.ip])
            .rmin = min(.rmin, .r)
            .rmax = max(.rmax, .r)
            if .r < 0.5 or .r > 2
                .nout += 1
            endif
        endfor

        selectObject: .manip
        plusObject: .pt
        Replace pitch tier
        removeObject: .pt
        selectObject: .manip
        .result = Get resynthesis (overlap-add)

        @postRange: .m, .sl, .su, .c
        @measureF0: .result, post_floor, post_ceil, post_fmax
        .meas_sd_st = f0_sd_st
        .meas_gm_st = f0_gm_st
        .conv_sd = abs(.meas_sd_st - .tgt_sd_st) <= sd_tolerance_st
        .conv_m  = abs(.meas_gm_st - .tgt_gm_st) <= mean_tolerance_st
        if trace_iterations
            @logLine: "      iter " + string$(.iter) + ": slope " + fixed$(.su, 4) +
                 ... if f0_softcap then " / lower " + fixed$(.sl, 4) else "" fi +
                 ... ", mean shift " + fixed$((.m - .c) * st_per_ln, 3) + " st" +
                 ... ", range " + fixed$(post_floor, 0) + "-" + fixed$(post_ceil, 0) + " Hz" +
                 ... ", SD " + fixed$(.meas_sd_st, 3) + " st (target " + fixed$(.tgt_sd_st, 3) + ")" +
                 ... ", gm " + fixed$(.meas_gm_st, 3) + " st (target " + fixed$(.tgt_gm_st, 3) + ")"
        endif

        .err = max(abs(.meas_sd_st - .tgt_sd_st), abs(.meas_gm_st - .tgt_gm_st))
        if .err < .best_err
            if .best <> 0
                removeObject: .best
            endif
            .best = .result
            .best_err = .err
            synth_best_iter = .iter
            synth_conv_sd   = .conv_sd
            synth_conv_m    = .conv_m
            synth_mshift_st = (.m - .c) * st_per_ln
            synth_slope     = .su
            synth_slope_low = .sl
            synth_sd_st     = .meas_sd_st
            synth_gm_st     = .meas_gm_st
            synth_ratio_min = .rmin
            synth_ratio_max = .rmax
            synth_pct_out   = .nout / .np * 100
            synth_floor     = post_floor
            synth_ceil      = post_ceil
            synth_fmax      = post_fmax
        else
            removeObject: .result
        endif

        if .mode = 0 or (.conv_sd and .conv_m) or .iter >= max_iter
            .done = 1
        else
            if f0_softcap
                .sl = .sl * (.tgt_sd_st / .meas_sd_st)
            else
                .s = .s * (.tgt_sd_st / .meas_sd_st)
                .su = .s
                .sl = .s
            endif
            .m = .m + (.tgt_gm_st - .meas_gm_st) / st_per_ln
        endif
    endwhile
    removeObject: .pt_src, .manip
    synth_result = .best
    synth_iter = .iter
endproc

# -----------------------------------------------------------------------------
# Warnings for one f0 cell (same criteria as IDS_manipulation_v2.praat), using
# the f0_* globals of the last @measureF0 on the output and the synth_*
# globals of the last @synthesizeF0.
#   Needs: f0_max_warn_hz, f0_min_warn_hz, meas_pitch_floor_hz,
#   post_measurement_range. Output: cell_w$, cell_nw
# -----------------------------------------------------------------------------
procedure cellWarnings: .base_voiced, .peak, .check_conv
    cell_w$ = ""
    cell_nw = 0
    if f0_gm_st = undefined or f0_sd_st = undefined or f0_min = undefined or f0_max = undefined
        cell_w$ = cell_w$ + "f0 measure undefined (NaN); "
        cell_nw += 1
    else
        if f0_max > f0_max_warn_hz
            cell_w$ = cell_w$ + "f0 max " + fixed$(f0_max, 1) + " Hz > " + string$(f0_max_warn_hz) + "; "
            cell_nw += 1
        endif
        if f0_min < f0_min_warn_hz
            cell_w$ = cell_w$ + "f0 min " + fixed$(f0_min, 1) + " Hz < " + string$(f0_min_warn_hz) + "; "
            cell_nw += 1
        endif
    endif
    if synth_floor <= meas_pitch_floor_hz and post_measurement_range = 1 and f0_min <> undefined
        if f0_min < meas_pitch_floor_hz * 1.05
            cell_w$ = cell_w$ + "f0 min at the measurement floor (" + string$(meas_pitch_floor_hz) + " Hz); "
            cell_nw += 1
        endif
    endif
    if synth_ratio_min < 0.5 or synth_ratio_max > 2
        cell_w$ = cell_w$ + "PSOLA ratio [" + fixed$(synth_ratio_min, 3) + ", " + fixed$(synth_ratio_max, 3) + "] outside [0.5, 2] (" + fixed$(synth_pct_out, 1) + "% of points); "
        cell_nw += 1
    endif
    if .check_conv and not synth_conv_sd
        cell_w$ = cell_w$ + "f0 SD not converged; "
        cell_nw += 1
    endif
    if .check_conv and not synth_conv_m
        cell_w$ = cell_w$ + "f0 mean not converged; "
        cell_nw += 1
    endif
    if abs(f0_voiced - .base_voiced) * 100 > 5
        cell_w$ = cell_w$ + "voiced proportion " + fixed$(f0_voiced, 3) + " vs " + fixed$(.base_voiced, 3) + "; "
        cell_nw += 1
    endif
    if .peak >= 0.99
        cell_w$ = cell_w$ + "peak " + fixed$(.peak, 3) + " >= 0.99; "
        cell_nw += 1
    endif
endproc
