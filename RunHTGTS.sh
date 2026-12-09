#!/bin/bash

set -euo pipefail

script_dir=$(dirname -- "$(realpath -- "${BASH_SOURCE[0]}")")
pipeline_dir="${script_dir}/htgts_pipeline"
storage_dir="/data01/home/liulab/storage"
barcode_dir="/data01/home/liulab/barcode"

show_help() {
  cat <<'HELP'
Program: RunHTGTS (HTGTS Pipeline)
Date: Dec. 8th, 2026

Description:
Submit SLURM jobs for HTGTS demultiplexing, adapter trimming, junction
analysis and summary. Each job starts after the preceding job succeeds.

Usage:
  RunHTGTS -b <batch> -s <sample> [-i <i7>] [-g hg19] [options]

Options:
  -b, --batch        Library batch
  -s, --sample       Sample label for metadata and output
  -i, --i7           Single I7 folder when metadata has no I7 column
  -g, --genome       Reference genome (default: hg19)
      --metadata     Override the metadata TSV path
      --dry-run      Generate SLURM scripts without submitting
  -h, --help         Show this help

Raw reads: /data01/home/liulab/storage/<batch>/<i7>/<i7>_raw_{1,2}.fq.gz
           Also accepts .fastq.gz pairs.
Metadata:  /data01/home/liulab/barcode/<batch>/<i7>/htgts_<sample>.tsv
Multi-I7:  /data01/home/liulab/barcode/<batch>/htgts_<sample>.tsv (with an I7 column)
           Falls back to the same filename directly under <batch>/.
Output:    /data01/home/users/<user>/Analysis/<batch>-<sample>/
HELP
}

fail() {
  printf 'RunHTGTS: %s\n' "$*" >&2
  exit 2
}

if [[ $# -eq 0 ]]; then
  show_help
  exit 0
fi

batch=
sample=
i7=
genome=hg19
metadata=
dry_run=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) show_help; exit 0 ;;
    --dry-run) dry_run=true; shift; continue ;;
    -b|--batch) field=batch ;;
    -s|--sample) field=sample ;;
    -i|--i7|--I7) field=i7 ;;
    -g|--genome) field=genome ;;
    --metadata) field=metadata ;;
    *) fail "Unknown option: $1" ;;
  esac

  [[ $# -ge 2 && -n $2 && $2 != -* ]] || fail "Missing value for $1"
  printf -v "${field}" '%s' "$2"
  shift 2
done

[[ ${genome} == hg19 ]] || fail 'Only hg19 is configured'

for value in "${batch}" "${sample}"; do
  [[ ${value} =~ ^[A-Za-z0-9][A-Za-z0-9_.-]*$ ]] ||
    fail 'Provide valid batch and sample labels'
done

if [[ -z ${metadata} ]]; then
  if [[ -n ${i7} ]]; then
    [[ ${i7} =~ ^[A-Za-z0-9][A-Za-z0-9_.-]*$ ]] || fail "Invalid I7 label: ${i7}"
    metadata="${barcode_dir}/${batch}/${i7}/htgts_${sample}.tsv"
  else
    metadata="${barcode_dir}/${batch}/htgts_${sample}.tsv"
  fi
fi

[[ -r ${metadata} ]] || fail "Cannot read metadata: ${metadata}"
metadata=$(realpath -- "${metadata}")
if ! group_list=$(awk -F '\t' -v genome="${genome}" -v single_i7="${i7}" '
  { sub(/\r$/, "") }
  NR == 1 {
    sub(/^\357\273\277/, "")
    for (i = 1; i <= NF; i++) col[$i] = i
    n = split("Library Assembly Chr Start End Strand MID Primer Adapter", required, " ")
    for (i = 1; i <= n; i++) if (!(required[i] in col)) exit 1
    next
  }
  NF {
    if (NF < 9 || $(col["Library"]) == "" || $(col["Assembly"]) != genome) exit 1
    if ($(col["Library"]) !~ /^[A-Za-z0-9][A-Za-z0-9_.-]*$/) exit 1
    if ("Sequencing" in col && $(col["Sequencing"]) !~ /^[A-Za-z0-9][A-Za-z0-9_.-]*$/) exit 1
    group = ("I7" in col) ? $(col["I7"]) : single_i7
    if (group !~ /^[A-Za-z0-9][A-Za-z0-9_.-]*$/ || (single_i7 != "" && group != single_i7)) exit 1
    name = $(col["Library"])
    if ("Sequencing" in col) name = name "_" $(col["Sequencing"])
    if (names[name]++) exit 1
    mid = toupper($(col["MID"]))
    if (length(mid) != 4 || mid ~ /[^ACGT]/ || seen[group, mid]++) exit 1
    if ($(col["Start"]) !~ /^[0-9]+$/ || $(col["End"]) !~ /^[0-9]+$/ ||
        $(col["Primer"]) !~ /^[ACGTacgt]+$/ || $(col["Adapter"]) !~ /^[ACGTacgt]+$/) exit 1
    if (!groups[group]++) print group
    libraries++
  }
  END { if (!libraries) exit 1 }
' "${metadata}"); then
  fail "Invalid metadata: ${metadata}. Check Library names, I7 labels, and unique 4-nt MIDs per I7."
fi

mapfile -t groups <<< "${group_list}"
reads1=()
reads2=()
for group in "${groups[@]}"; do
  input_dir="${storage_dir}/${batch}/${group}"
  read1=
  for extension in fq.gz fastq.gz; do
    candidate1="${input_dir}/${group}_raw_1.${extension}"
    candidate2="${input_dir}/${group}_raw_2.${extension}"
    if [[ -r ${candidate1} && -r ${candidate2} ]]; then
      read1="${candidate1}"
      read2="${candidate2}"
      break
    fi
  done
  [[ -n ${read1} ]] || fail "No raw FASTQ pair for ${group} under ${input_dir}"

  for input in "${read1}" "${read2}"; do
    if ! { IFS= read -r header && IFS= read -r sequence &&
           IFS= read -r separator && IFS= read -r quality &&
           [[ ${header} == @* && ${separator} == +* && ${#sequence} -eq ${#quality} ]]; } \
         < <(gzip -cd -- "${input}"); then
      fail "Expected gzipped FASTQ content in ${input}"
    fi
  done

  reads1+=("${read1}")
  reads2+=("${read2}")
  printf 'I7 %s\n  R1: %s\n  R2: %s\n' "${group}" "${read1}" "${read2}"
done

user=$(id -un)
run_dir="/data01/home/users/${user}/Analysis/${batch}-${sample}"
log_dir="${run_dir}/log"
code_dir="${pipeline_dir}/runtime_keepfiles"

mkdir -p -- "$(dirname -- "${run_dir}")"
mkdir -- "${run_dir}" || fail "Run directory already exists: ${run_dir}"
mkdir -- "${run_dir}"/{bash,log,stat}

jobs=()
for step in 1-preprocess 2-junction 3-summary; do
  template="${pipeline_dir}/${step}.sh"
  job="${run_dir}/bash/${step}.sh"
  {
    sed -n "1,7{
      s|{{USER}}|${user}|g
      s|{{BATCH}}|${batch}|g
      s|{{SAMPLE}}|${sample}|g
      p
    }" "${template}"
    printf '\nexport pipeline_dir=%q code_dir=%q run_dir=%q\n' "${pipeline_dir}" "${code_dir}" "${run_dir}"
    printf 'export metadata=%q\n' "${metadata}"
    declare -p groups reads1 reads2
    printf 'export log_dir=%q\n' "${log_dir}"
    tail -n +8 -- "${template}"
  } > "${job}"
  jobs+=("${job}")
done

printf 'Metadata: %s\nOutput: %s\n' "${metadata}" "${run_dir}"
if "${dry_run}"; then
  printf 'Generated: %s\n' "${jobs[@]}"
  exit 0
fi

previous=
for job in "${jobs[@]}"; do
  options=(--parsable)
  if [[ -n ${previous} ]]; then
    options+=("--dependency=afterok:${previous}")
  fi
  job_id=$(sbatch "${options[@]}" "${job}")
  previous=${job_id%%;*}
  printf 'Submitted %s (job %s)\n' "${job##*/}" "${job_id}"
done
