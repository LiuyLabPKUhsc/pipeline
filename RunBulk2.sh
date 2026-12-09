#!/bin/bash

# HELP_START
# ================================================================
# 
# Program: RunBulk2 (Bulk Pipeline)
#
# Author: ZIJUN XIE
# Date: Jan. 4th, 2026
# Version: 1.0
#
# Description:
# This script automates a DNA library¨Cspecific bulk or multi-omics sequencing pipeline,
# involving two rounds of ligation.
# It dynamically generates and submits SLURM jobs for each step,
# ensuring correct dependency order and parameter substitution.
#
# Usage:
# RunBulk2 -b <batch> -s <sample> -g <genome> [options]
# 
# Options:
# -b, --batch       Library batch  (required)
# -s, --sample      Sample name  (required)
# -t, --libtype     Library type: "bulk" (default) or "mo"
# -p, --pair        Matching barcode file (required if -t mo)
# -g, --genome      Reference genome (required)
# -h, --help        Show help message
#
# ================================================================
# HELP_END

set -euo pipefail
trap 'echo "[ERROR] at line $LINENO (exit code $?)" >&2' ERR

# ----- Default parameters -----

batch=""
sample=""
genome=""
libtype="bulk"
pair=""
user=$(whoami)

# ----- Parse command line arguments -----

show_help() {
  sed -n '/^# HELP_START/,/^# HELP_END/p' "$0" \
    | sed 's/^# \{0,1\}//' \
    | tail -n +3 | head -n -2
}

if [[ $# -eq 0 ]]; then
  show_help
  exit 0
fi

while [[ $# -gt 0 ]]; do
case "$1" in
-b|--batch)
batch_raw="$2"
shift 2
;;
-s|--sample)
sample="$2"
shift 2
;;
-g|--genome)
genome="$2"
shift 2
;;
-t|--libtype)
libtype="$2"
shift 2
;;
-p|--pair)
pair="$2"
shift 2
;;
-h|--help)
show_help
exit 0
;;
*)
echo "Unknown option: $1" >&2
echo "Use -h for help"
exit 1
;;
esac
done

# ---- Parameter check ----

if [[ -z $batch_raw || -z $sample || -z $genome ]]; then
  echo "Error: -b <batch>, -s <sample> and -g <genome> are required."
  echo "Use -h for help."
  exit 1
fi

IFS='-' read -ra parts <<< "$batch_raw"
if [[ ${#parts[@]} -ge 2 ]]; then
  batch="${parts[0]}"
  sample="${sample}-${parts[1]}"
else
  batch="${batch_raw}"
fi

if [[ $libtype == "mo" && -z $pair ]]; then
  echo "Error: when library type is multi-omics or contains multiple components, you must specify the matching barcode using -p/--pair for demultiplexing."
  echo "Use -h for help."
  exit 1
fi

if [[ $libtype == "mo" && ($pair != "T5" && $pair != "R1" && $pair != "R2") ]]; then
  echo "Error: invalid --pair value '$pair'. Must be one of T5, R1, or R2."
  exit 1
fi

# dir

template_dir="/data01/home/liulab/script/bulk_pipeline2"
bash_dir="/data01/home/users/${user}/Analysis/${batch}-${sample}/bash"
storage_dir="/home/liulab/storage"
barcode_dir="/data01/home/liulab/barcode"

mkdir -p "${bash_dir}"

if [[ $libtype == "mo" ]]; then
  array1=$(( $(ls ${barcode_dir}/${batch_raw}/B*.txt | wc -l) - 1 ))
  array2=$(( $(wc -l ${barcode_dir}/${batch_raw}/B*.txt 2>/dev/null | awk 'END{print $1}') - 1 ))
else
  array1=$(( $(wc -l ${barcode_dir}/${batch_raw}/sn.txt 2>/dev/null | awk '{print $1}') - 1 ))
  array2=$array1
fi

# ----- Define each step ----

declare -A scripts1=(
  ["1-fastp"]="fastp.sh"
  ["2-trim"]="trim.sh"
)

declare -A scripts2=(
  ["3-mapping"]="mapping.sh"
  ["4-rmdup"]="rmdup.sh"
  ["5-filter"]="filter.sh"
  ["6-bamCoverage"]="bamCoverage.sh"
)

render_template() {
  local template=$1
  local output=$2
  local array_count=$3
  sed -e "s|{{USER}}|$user|g" \
      -e "s|{{BATCH_RAW}}|$batch_raw|g" \
      -e "s|{{BATCH}}|$batch|g" \
      -e "s|{{SAMPLE}}|$sample|g" \
      -e "s|{{GENOME}}|$genome|g" \
      -e "s|{{TYPE}}|$libtype|g" \
      -e "s|{{PAIR}}|$pair|g" \
      -e "s|{{ARRAY}}|$array_count|g" \
      "$template" > "$output"
}

for name in "${!scripts1[@]}"; do
  
  # trim
  if [[ $name == "2-trim" ]]; then
    if [[ $libtype == "mo" ]]; then
      render_template "${template_dir}/2-fast_multix.sh" "${bash_dir}/fast_multix.sh" $array1
      trim_script="${bash_dir}/fast_multix.sh"
    else
      render_template "${template_dir}/2-trim.sh" "${bash_dir}/trim.sh" $array1
      trim_script="${bash_dir}/trim.sh"
    fi
  # other
  else
    render_template "${template_dir}/${name}.sh" "${bash_dir}/${scripts1[$name]}" $array1
  fi

done

for name in "${!scripts2[@]}"; do
  
  render_template "${template_dir}/${name}.sh" "${bash_dir}/${scripts2[$name]}" $array2
  
done

fastp_script="${bash_dir}/fastp.sh"
mapping_script="${bash_dir}/mapping.sh"
rmdup_script="${bash_dir}/rmdup.sh"
filter_script="${bash_dir}/filter.sh"
bamCoverage_script="${bash_dir}/bamCoverage.sh"


# ----- Submit jobs ----

log_dir="/data01/home/users/${user}/Analysis/${batch}-${sample}/log"
if [[ -d $log_dir ]]; then
  echo -e "\033[1;33m[INFO]\033[0m Clearing old logs in $log_dir ..."
  rm -f "${log_dir}/*.log"
fi

jid1=$(sbatch --parsable $fastp_script)
jid2=$(sbatch --dependency=afterok:${jid1} --parsable $trim_script)
jid3=$(sbatch --dependency=afterok:${jid2} --parsable $mapping_script)
jid4=$(sbatch --dependency=afterok:${jid3} --parsable $rmdup_script)
jid5=$(sbatch --dependency=afterok:${jid4} --parsable $filter_script)
jid6=$(sbatch --dependency=afterok:${jid5} --parsable $bamCoverage_script)

# ---- Print results ----

RED="\033[1;31m"
BLUE="\033[1;34m"
NC="\033[0m"

echo -e "${BLUE}[INFO]${NC} Pipeline submitted successfully:"
echo -e "  ${RED}fastp${NC} (${BLUE}$jid1${NC})"
echo -e "  ${RED}trim${NC} (${BLUE}$jid2${NC})"
echo -e "   ¡ý"
echo -e "  ${RED}mapping${NC} (${BLUE}$jid3${NC})"
echo -e "   ¡ý"
echo -e "  ${RED}rmdup${NC} (${BLUE}$jid4${NC})"
echo -e "   ¡ý"
echo -e "  ${RED}filter${NC} (${BLUE}$jid5${NC})"
echo -e "   ¡ý"
echo -e "  ${RED}bamCoverage${NC} (${BLUE}$jid6${NC})"
echo
echo -e "${BLUE}[INFO]${NC} You can check your running jobs with:"
echo -e "  squeue -u ${user}"
