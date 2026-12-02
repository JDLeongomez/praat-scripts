# =============================================================================
# IDS_batch.praat - batch processing for IDS_manipulation_v2.praat
# Version: v2.0 (2026-12-02)
# Author : Juan David Leongomez - Universidad El Bosque
# Tested with: Praat 7.0.03 (November 8 2026)
# Depends on : Praat >= 7; IDS_manipulation_v2.praat, IDS_procedures.praat and
#              tools/IDS_source_diagnostic.praat at their relative paths;
#              --FULL-TRUST is needed to write files when run headless.
# Usage      : bash run_batch.sh <input_folder> <output_folder>, or the
#              headless line below, or open it in Praat.
# Sources    : original code (calls the scripts above).
#
# SPDX-License-Identifier: MIT
# License: MIT. Copyright (c) 2026 Juan David Leongomez
# =============================================================================
# Purpose: runs the whole pipeline on every .wav file in Input_folder, without manual
# intervention:
#   1. tools/IDS_source_diagnostic.praat  -> Output_folder/source_diagnostic.csv
#   2. IDS_manipulation_v2.praat          -> Output_folder/{name}/ (9 WAV files,
#                                            .txt report and .csv table)
#   3. Output_folder/summary_all_recordings.csv: the per-recording CSV tables
#      concatenated (one row per output file plus the original's rows).
# If a file {name}_exclude.TextGrid exists next to {name}.wav and
# Use_textgrids_if_present is on, it is used as an additional exclusion
# TextGrid (Exclusion = automatic+textgrid); otherwise Exclusion = automatic.
#
# Headless use (Praat >= 7):
#   praat --run --FULL-TRUST IDS_batch.praat /path/to/recordings/ /path/to/output/
# (the remaining arguments take the defaults below; see README.md)
# =============================================================================

form IDS batch processing
    sentence Input_folder /path/to/recordings/
    sentence Output_folder /path/to/output/
    boolean Use_textgrids_if_present 1
    boolean Run_diagnostic 1
    boolean Search_max_k 1
    optionmenu Target_mode 1
        option absolute
        option relative
    positive k_f0mean 2
    positive k_f0sd_high 1.2
    positive k_f0sd_low 2
    positive k_formant 2
    positive min_voicing_strength 0.7
    positive f0_exclude_above_hz 500
    positive target_intensity_db 70
endform

# Fixed settings passed to the main script (same defaults as its form)
pop_geomean_hz = 257
sigma_f0mean = 0.197
sigma_f0sd = 0.471
sigma_formant = 0.0455
pitch_floor_hz = 100
pitch_ceiling_hz = 500
meas_pitch_floor_hz = 60
meas_pitch_ceiling_hz = 1000
sd_tolerance_st = 0.05
mean_tolerance_st = 0.05
max_iter = 5
max_formant_hz = 5500
number_of_formants = 5
ffreq_tolerance_pct = 1
f0_max_warn_hz = 600
f0_min_warn_hz = 75

if right$(input_folder$, 1) <> "/"
    input_folder$ = input_folder$ + "/"
endif
if right$(output_folder$, 1) <> "/"
    output_folder$ = output_folder$ + "/"
endif
createFolder: output_folder$

files$# = fileNames$# (input_folder$ + "*.wav")
n = size (files$#)
if n = 0
    exitScript: "No .wav files in " + input_folder$
endif
diag_csv$ = output_folder$ + "source_diagnostic.csv"
summary_csv$ = output_folder$ + "summary_all_recordings.csv"
if fileReadable(diag_csv$)
    deleteFile: diag_csv$
endif
k_tag$ = "_kmean" + string$(k_f0mean) + "_ksdhigh" + string$(k_f0sd_high) + "_ksdlow" + string$(k_f0sd_low) + "_kformant" + string$(k_formant)

writeInfoLine: "IDS batch: ", n, " recording(s) in ", input_folder$
summary$ = ""
for i to n
    file$ = files$# [i]
    name$ = file$ - ".wav"
    wav$ = input_folder$ + file$
    tg$ = input_folder$ + name$ + "_exclude.TextGrid"
    if use_textgrids_if_present and fileReadable(tg$)
        excl$ = "automatic+textgrid"
    else
        excl$ = "automatic"
        tg$ = ""
    endif
    out$ = output_folder$ + name$ + "/"
    createFolder: out$
    appendInfoLine: "[", i, "/", n, "] ", name$, "  (exclusion: ", excl$, ")"

    if run_diagnostic
        runScript: "tools/IDS_source_diagnostic.praat", wav$, tg$, diag_csv$, search_max_k, k_f0mean, 0.1, 3,
        ... min_voicing_strength, f0_exclude_above_hz, pop_geomean_hz, 3.8, sigma_f0mean, sigma_f0sd,
        ... 211, 313, 2.3, 5.8, target_intensity_db, f0_max_warn_hz, f0_min_warn_hz
    endif

    runScript: "IDS_manipulation_v2.praat", wav$, out$, excl$, min_voicing_strength, f0_exclude_above_hz,
    ... tg$, 0, target_mode$, pop_geomean_hz, k_f0mean, k_f0sd_high, k_f0sd_low, k_formant,
    ... sigma_f0mean, sigma_f0sd, sigma_formant, pitch_floor_hz, pitch_ceiling_hz,
    ... "Adapted", meas_pitch_floor_hz, meas_pitch_ceiling_hz, sd_tolerance_st, mean_tolerance_st,
    ... max_iter, max_formant_hz, number_of_formants, ffreq_tolerance_pct, target_intensity_db,
    ... f0_max_warn_hz, f0_min_warn_hz, 1

    # Concatenate the per-recording CSV (header once)
    csv$ = out$ + name$ + k_tag$ + ".csv"
    txt$ = readFile$ (csv$)
    if summary$ = ""
        summary$ = txt$
    else
        summary$ = summary$ + mid$ (txt$, index (txt$, newline$) + 1, length (txt$))
    endif
endfor
writeFile: summary_csv$, summary$
appendInfoLine: "Done."
appendInfoLine: "  Per-recording outputs : ", output_folder$, "{name}/"
appendInfoLine: "  Summary               : ", summary_csv$
if run_diagnostic
    appendInfoLine: "  Source diagnostic     : ", diag_csv$
endif
