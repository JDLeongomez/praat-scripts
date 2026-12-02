#!/usr/bin/env bash
# run_batch.sh - one-call batch processing of every .wav in a folder (see README.md).
# Version: v2.0 (2026-12-02)
# Author : Juan David Leongomez - Universidad El Bosque
# Tested with: Praat 7.0.03 (November 8 2026), bash
# Depends on : bash; praat (>= 7) in PATH; IDS_batch.praat next to this file
#              (it runs Praat with --FULL-TRUST so the scripts can write files).
# Sources    : original code.
# SPDX-License-Identifier: MIT
# License: MIT. Copyright (c) 2026 Juan David Leongomez
# Usage:
#   bash run_batch.sh /path/to/recordings/ /path/to/output/ [k_f0mean k_f0sd_high k_f0sd_low k_formant]
# Defaults: k_f0mean 2, k_f0sd_high 1.2, k_f0sd_low 2, k_formant 2, absolute f0-mean targets,
# automatic exclusion (min_voicing_strength 0.7, f0 > 500 Hz), 70 dB, diagnostic with k search.
set -euo pipefail
if [ $# -lt 2 ]; then
  echo "Usage: bash run_batch.sh INPUT_FOLDER OUTPUT_FOLDER [k_f0mean k_f0sd_high k_f0sd_low k_formant]" >&2
  exit 1
fi
if ! command -v praat >/dev/null 2>&1; then
  echo "praat not found in PATH (Praat >= 7 required)" >&2
  exit 1
fi
HERE="$(cd "$(dirname "$0")" && pwd)"
IN="$(cd "$1" && pwd)/"
mkdir -p "$2"
OUT="$(cd "$2" && pwd)/"
KM="${3:-2}"; KH="${4:-1.2}"; KL="${5:-2}"; KF="${6:-2}"
#                                   folders      textgrids diag search  mode     k values           vs   f0>  dB
praat --run --FULL-TRUST "$HERE/IDS_batch.praat" "$IN" "$OUT" yes yes yes absolute "$KM" "$KH" "$KL" "$KF" 0.7 500 70
