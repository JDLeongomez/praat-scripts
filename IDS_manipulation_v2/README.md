# IDS acoustic manipulation (v2.0, 2026-12-02)

Praat scripts that resynthesise a recording of infant-directed speech (IDS)
into a 2 (f0 mean) × 2 (f0 SD) × 2 (formant frequencies) factorial design
plus a centre point, i.e. **9 files per recording**. Every output is
re-measured, and the results are written to a verification report.

Author: Juan David Leongómez (Universidad El Bosque).
Tested with Praat 7.0.03 (November 8 2026). Requires Praat ≥ 7.

## Files

| File | Role |
|---|---|
| `IDS_manipulation_v2.praat` | Main script: one recording → 9 WAV files, `.txt` report, `.csv` table |
| `IDS_procedures.praat` | Shared procedures (f0 exclusion, measurement, formant shift, f0 synthesis, warnings). Must sit next to `IDS_manipulation_v2.praat` |
| `IDS_batch.praat` | Runs the diagnostic and the main script on every `.wav` in a folder |
| `run_batch.sh` | One-line bash wrapper for `IDS_batch.praat` |
| `tools/IDS_source_diagnostic.praat` | Diagnostic of one source recording (run by the batch). Includes `../IDS_procedures.praat`, so keep the folder layout |

## Quick start (batch)

Put the recordings (`.wav`) in one folder and run:

    bash run_batch.sh /path/to/recordings/ /path/to/output/

Optional arguments after the two folders: `k_f0mean k_f0sd_high k_f0sd_low
k_formant` (defaults 2, 1.2, 2, 2). `praat` must be in the `PATH`. Output:

- `output/{name}/`: the 9 WAV files, the `.txt` report and the `.csv` table
  of each recording;
- `output/source_diagnostic.csv`: one row per source recording (see
  "Source diagnostic");
- `output/summary_all_recordings.csv`: all per-recording tables in one file.

If a file `{name}_exclude.TextGrid` sits next to `{name}.wav`, it is used as
an additional exclusion TextGrid. Without bash, run `IDS_batch.praat` from
the Praat window, or headless with all its form arguments.

## Single recording

    praat --run --FULL-TRUST IDS_manipulation_v2.praat /path/rec.wav /path/out/ \
      automatic 0.7 500 "" no absolute 257 2 1.2 2 2 0.197 0.471 0.0455 \
      100 500 Adapted 60 1000 0.05 0.05 5 5500 5 1 70 600 75 1

Praat ≥ 7 needs `--FULL-TRUST` for a script to write files. In headless mode
every form field must be given in order, option menus by their label and
empty fields as `""`.

## Outputs

- **WAV files** (mono, 16-bit, same duration as the source):
  `{name}_f0mean-{High|Mid|Low}_f0SD-{High|Mid|Low}_Ffreq-{High|Mid|Low}.wav`.
  The 8 corners combine High/Low on each factor; the centre file is
  Mid/Mid/Mid.
- **Report** `{name}_kmean{k}_ksdhigh{k}_ksdlow{k}_kformant{k}.txt`. It holds:
  - the parameters and the exclusion settings;
  - the baseline, the targets and the f0 shift each level requires;
  - the iteration log;
  - the f0 table and the formant table;
  - intensity and peak before and after scaling;
  - target vs achieved values;
  - orthogonality between factors and the centre-vs-original comparison;
  - the warnings.
- **Table** with the same name and `.csv` extension: one row per output file,
  plus reference rows for the original.

## Design and levels

Levels are multiplicative (log domain). Magnitudes are k times the
between-speaker SD of female IDS speakers in Hilton et al. (2022):

| Factor | Quantity | Low | Mid | High |
|---|---|---|---|---|
| f0 mean, `Target_mode = absolute` (default) | geometric mean of f0 | `pop_geomean_hz` · exp(−k_f0mean · σ_f0mean) | `pop_geomean_hz` | `pop_geomean_hz` · exp(+k_f0mean · σ_f0mean) |
| f0 mean, `Target_mode = relative` | geometric mean of f0 | original · exp(−k_f0mean · σ_f0mean) | original | original · exp(+k_f0mean · σ_f0mean) |
| f0 SD (always relative) | SD of ln f0 | original · exp(−k_f0sd_low · σ_f0sd) | original | original · exp(+k_f0sd_high · σ_f0sd) |
| Formants (relative) | geometric mean of F1–F4 | ratio exp(−k_formant · σ_formant) | 1 | ratio exp(+k_formant · σ_formant) |

- **`Target_mode`.**
  - `absolute`: the f0-mean targets are population values, identical for
    every recording. The Mid file is a resynthesis at `pop_geomean_hz` that
    keeps the recording's own f0 SD and formants.
  - `relative`: the targets are set around the recording's own mean. The
    Mid file is then a null resynthesis.
- **f0 SD** is always relative to the recording. The High and Low levels
  have separate multipliers (`k_f0sd_high`, `k_f0sd_low`), so the design can
  be asymmetric.
- **Formants** are relative to the recording.

Resulting multipliers (σ_f0mean = 0.197, σ_f0sd = 0.471, σ_formant = 0.0455)
at the defaults:

| Factor | k | Low | High |
|---|---|---|---|
| f0 mean (absolute) | 2 | 173.3 Hz | 381.1 Hz |
| f0 SD | 2 (Low), 1.2 (High) | ×0.390 | ×1.760 |
| Formants | 2 | ×0.913 | ×1.095 |

## Parameters (`IDS_manipulation_v2.praat`, in form order)

| Parameter | Default | Meaning |
|---|---|---|
| `Input_file`, `Output_dir` | | Recording; output folder (with trailing slash) |
| `Exclusion` | automatic | `automatic`, `textgrid` or `automatic+textgrid` |
| `min_voicing_strength` | 0.7 | Voicing-strength threshold of the automatic exclusion |
| `f0_exclude_above_hz` | 500 | f0 threshold of the automatic exclusion (originals) |
| `Exclude_textgrid` | (empty) | Optional exclusion TextGrid |
| `Restore_textgrid_intervals` | no | Restore the original signal inside the TextGrid intervals |
| `Target_mode` | absolute | f0-mean targets: `absolute` or `relative` |
| `pop_geomean_hz` | 257 | Population geometric-mean f0 (Hz) |
| `k_f0mean` | 2 | f0-mean multiplier |
| `k_f0sd_high` | 1.2 | f0-SD multiplier, High level |
| `k_f0sd_low` | 2 | f0-SD multiplier, Low level |
| `k_formant` | 2 | Formant multiplier |
| `sigma_f0mean`, `sigma_f0sd`, `sigma_formant` | 0.197, 0.471, 0.0455 | Between-speaker SDs (log domain) |
| `pitch_floor_hz`, `pitch_ceiling_hz` | 100, 500 | f0 analysis range of the original |
| `Post_measurement_range` | Adapted | `Adapted` (recommended) or `Fixed` |
| `meas_pitch_floor_hz`, `meas_pitch_ceiling_hz` | 60, 1000 | Lowest adapted floor; range used with `Fixed` |
| `sd_tolerance_st`, `mean_tolerance_st` | 0.05, 0.05 | f0 convergence tolerances (semitones) |
| `max_iter` | 5 | Maximum f0 resynthesis passes |
| `max_formant_hz`, `number_of_formants` | 5500, 5 | Burg formant settings |
| `ffreq_tolerance_pct` | 1 | Warning threshold for the formant ratio (%) |
| `target_intensity_db` | 70 | Intensity of every output (dB) |
| `f0_max_warn_hz`, `f0_min_warn_hz` | 600, 75 | f0 warning thresholds |
| `Write_csv` | yes | Write the `.csv` table |

`IDS_batch.praat` exposes the folders and these batch options:

- `Use_textgrids_if_present` (yes), `Run_diagnostic` (yes), `Search_max_k`
  (yes);
- `Target_mode`, the four k values, `min_voicing_strength`,
  `f0_exclude_above_hz` and `target_intensity_db`.

The other main-script parameters are fixed at the defaults above.

## Method (identical for all 9 files)

1. **Formants.** Praat "Change gender", with formant shift ratio = nominal
   ratio, new pitch median 0 (pitch unchanged), pitch range factor 1 and
   duration factor 1. It is a single pass. A fixed random seed makes the
   output reproducible, and stereo input is converted to mono.
2. **f0.** The PitchTier is transformed in the log domain,
   ln f0′(t) = m + s · (ln f0(t) − c), where c is the mean ln f0 of the
   source PitchTier. The sound is then resynthesised with PSOLA
   (overlap-add).
   - Each pass corrects the slope s with the measured SD and the offset m
     with the measured mean, for up to `max_iter` passes.
   - The pass with the smallest error is kept, even if it is not the last
     one.
3. **Optional restore** of the TextGrid intervals (off by default).
4. **Loudness.** "Scale intensity" sets every output to
   `target_intensity_db` (70 dB). The intensity is computed over the whole
   file, with pauses, breaths and fricatives included.

**Exclusion of spurious f0.** Pitch trackers return spurious f0 in
fricatives, breaths and pauses.
- By default, a voiced frame is excluded if f0 > `f0_exclude_above_hz`
  (500 Hz) or its voicing strength < `min_voicing_strength` (0.7). For
  outputs, the f0 threshold is mapped through the applied transform.
- Exclusion applies only to f0 measurement and to the PitchTier that is
  transformed. **The audio is never cut, muted or replaced.**
- An optional interval TextGrid adds hand-made exclusions: every non-empty
  interval of tier 1 is excluded. TextGrid intervals are also excluded from
  formant measurement.

**Measurement protocol.**
- **Originals.** f0 is measured in `pitch_floor_hz`–`pitch_ceiling_hz`
  (100–500 Hz) after exclusion.
- **Outputs (Adapted range).** f0 is measured in that range mapped through
  the transform applied to the file, with the floor not below 60 Hz. An
  output frame counts as voiced only where the original has a kept voiced
  frame.
- **Formants.** Burg, 5 formants, ceiling 5500 Hz × the nominal ratio. The
  value with the fixed ceiling is also reported.

With a fixed random seed, the outputs were identical on one recording at
default settings, across repeated runs and from different working
directories (tested with Praat 7.0.03).

**Warnings are reported, never silently corrected.** Nothing is clamped,
limited or clipped. The report lists warnings for:
- f0 max > 600 Hz, f0 min < 75 Hz, f0 min at the measurement floor, and
  undefined f0;
- local PSOLA ratios outside [0.5, 2];
- f0 SD or mean not converged;
- a formant ratio more than 1% from nominal;
- a voiced proportion changed by more than 5 percentage points;
- a duration changed by more than 1%;
- a peak ≥ 0.99 after scaling.

**Warnings at the default levels.** With the default levels, some files
carry warnings:
- **High-mean/High-SD corners:** f0 maxima above 600 Hz.
- **Low-mean corners:**
  - f0 minima below 75 Hz;
  - local PSOLA ratios below 0.5 on a fraction of the contour.
- **Most corners:** measured formant ratios about 2–3% above nominal.

On the reference recording these files were judged acceptable by informal
listening by the author. This pattern is **not general**. On other
recordings the batch can also report:
- voiced-proportion warnings;
- f0 SD or mean not converged;
- a much larger share of PSOLA points outside [0.5, 2].

Run the source diagnostic first, and read the report of every recording.

## Known limitations

- **Fricatives and breaths.** "Change gender" shifts the whole spectrum, so
  fricatives and breaths are shifted too. On one recording, the 1–11 kHz
  spectral centre of gravity changed by more than 5% in 7 of 8 checked
  segments at some formant level.
- **Voicing check.** PSOLA can lower voicing strength, so more frames fall
  below the 0.7 threshold and the voiced-proportion check warns. On one
  recording, the share of voiced frames removed by this criterion rose from
  17% in the original to 27–32% in the Low-mean/High-SD outputs.
- **Formant ratio.** The measured formant ratio depends on the imposed f0:
  the same formant-shifted sound gives different ratios after the f0 step.
  In corner files the ratio is up to about 3% above nominal.

## Source diagnostic

`tools/IDS_source_diagnostic.praat` runs automatically in batch mode. It
writes one row per recording to `source_diagnostic.csv`, measured under the
protocol above:

- duration, channels, sampling rate, peak level, intensity and voiced
  proportion;
- geometric-mean f0, f0 SD (st) and the frames excluded by each rule;
- z-scores against the population:
  z_mean = (ln gm − ln 257) / 0.197 and z_sd = (ln SD_st − ln 3.8) / 0.471;
- flags when the geometric mean is outside 211–313 Hz, the SD is outside
  2.3–5.8 st, or the peak is ≥ 0.99;
- the f0-mean shifts that the absolute levels require at k = 1.5 and 2;
- the largest `k_f0sd_high` and `k_f0sd_low` (step 0.1, up to 3) for which
  none of the f0 corners at `k_f0mean` = 2 (formants at Mid) triggers a
  warning, and the warnings of the first failing k.

**Limit of the k search.** With `k_f0mean` = 2, the search returns 0 for
`k_f0sd_high` for most recordings: the High-mean/High-SD corner already
exceeds the 600 Hz warning at the smallest k (0.1). In that case, use the
warnings reported at the chosen k, in the main report, instead of the
search result.

## Recording guidelines

- One voice per file, natural IDS; mono preferred (stereo is converted to
  mono).
- Geometric-mean f0 about **211–313 Hz** (population ±1 SD), preferably
  about **233–283 Hz**.
- f0 SD about **2.3–5.8 st**. These bounds are approximate.
- Recordings outside these bounds need larger shifts and produce more PSOLA
  ratios outside [0.5, 2].
- No clipping (peak below 0.99) and low background noise.
- Run the batch and check `source_diagnostic.csv` first.

## What changed from v1 and why

v1 is the original `IDS_manipulation.praat` (in the repository root): ±1 SD
offsets in Hz, LPC formant shift, 8 files. The numbers below come from tests
on three example IDS recordings; where a point comes from development tests
rather than from running v1, it says so.

- **Formant shift.** v1 shifts formants by LPC re-filtering, iterating the
  ratio until the Burg-measured formants reach the target. v2 uses Praat's
  "Change gender" with a fixed random seed.
  - In the reference run of v1 on one recording, reaching the nominal ±4.6%
    took LPC ratios of 1.122 for the High level (nominal 1.046) and 0.927
    for the Low level (nominal 0.954).
  - In development tests (not runs of v1 itself), an LPC-based formant shift
    of the kind used in v1 was asked for High formants at k = 2. Its ratio
    reached the 1.30 cap in 2 of 3 recordings without converging, the
    filtering became unstable, and the voiced proportion dropped (in one
    recording from 0.88 to 0.32–0.38).
  - With "Change gender", the formant ratio measured after the formant step
    and before the f0 step was −0.8% to +2.1% from nominal in development
    tests on all three recordings, at both ±1.5 and ±2 SD. In the final
    pipeline at ±2 SD it was −0.7% to +1.6% after the formant step, and
    −0.7% to +2.9% in the final files, after the f0 step. Ratios are
    measured with the Burg ceiling scaled by the nominal ratio.
- **Loudness.** v1 does not equalise loudness. In tests on three recordings,
  its 8 outputs differed in intensity by up to 5.5, 1.4 and 2.3 dB
  between conditions. v2 scales
  every output to the same intensity (70 dB, computed over the whole file).
  In the tests, all outputs were at 70.00 dB.
- **f0 transformation.** v1 applies a linear transform in Hz to the Pitch
  object, iterates on the SD only, and keeps the last pass. Praat drops
  values that the transform pushes above the 500 Hz analysis ceiling, so
  High-mean/High-SD outputs can lose f0 values from the contour. v2 works
  differently:
  - it transforms the PitchTier in the log domain, so values above the
    analysis ceiling are kept;
  - it iterates on both the SD and the mean, with tolerances in semitones;
  - it keeps the best pass.
- **Targets.** v2 can set the f0 mean to absolute population values. The f0
  SD stays relative to each recording, with separate High and Low factors.
- **Measurement.** v2 automatically excludes spurious f0 (f0 > 500 Hz or
  voicing strength < 0.7) from measurement and from the transform. This
  keeps the measured f0 SD stable across pitch ceilings. The audio in those
  regions is not changed.
- **Larger manipulations.** v1 was designed for ±1 SD. Its SD offsets are
  additive in Hz, so a −2 SD offset (2 × 28.4 Hz) would give a negative
  target SD for all three test recordings (f0 SD 37–53 Hz). v2 at the
  default levels (about ±2 SD) behaved as follows over 27 output files:
  - achieved f0 mean and SD within 0.13 st of target;
  - one file whose f0 did not converge;
  - every output at 70 dB;
  - warnings as described above.
- **Added.** Batch mode (one command over a folder, with per-recording
  reports and a summary CSV) and the source-recording diagnostic.

## How to cite

Cite the scripts as software by Juan David Leongómez (2026), with the
version (v2.0) and where you obtained them. For the repository citation, see
the root README and CITATION.cff. Also cite the source of the population
constants:

- Hilton, C. B., Moser, C. J., Bertolo, M., et al. (2022). Acoustic
  regularities in infant-directed speech and song across cultures. *Nature
  Human Behaviour*, 6(11), 1545–1556.
  <https://doi.org/10.1038/s41562-022-01410-x>

**Population constants.** These values are approximations computed from
per-speaker summary statistics in Hz:
- `pop_geomean_hz` (257), `sigma_f0mean`, `sigma_f0sd`, `sigma_formant`;
- the population mean SD (3.8 st);
- the guideline bounds.

## AI assistance

Version 2 was developed and documented with the assistance of Claude Code (Anthropic; Claude Opus 5.5). The author defined the design and requirements, ran the tests, listened to the outputs, and is responsible for the code and its documentation.

## License

MIT (`SPDX-License-Identifier: MIT`). Copyright (c) 2026 Juan David
Leongomez. See [LICENSE](LICENSE).
