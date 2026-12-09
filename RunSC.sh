#!/bin/bash

# HELP_START
# ================================================================
# 
# Program: RunSC (Single Cell Pipeline)
#
# Author: ZIJUN XIE
# Date: Oct. 24th, 2025
# Version: 1.0
#
# Description:
# This script automates a single cell or multi-omics single cell sequencing pipeline.
# It dynamically generates and submits SLURM jobs for each step,
# ensuring correct dependency order and parameter substitution.
#
# Usage:
# RunSC -b <batch> -s <sample> -c <cell> -g <genome> [options]
# 
# Options:
# -b, --batch       Library batch (required)
# -s, --sample      Sample name (required)
# -c, --cell        Cell number (required)
# -g, --genome      Reference genome (required)
# -t, --libtype     Library type: "repli" (default) or "mo"
# -i, --I7          I7 index
# --archr-group     ArchR group: "auto" (default) or "m" (minFrags=100)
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
libtype="repli"
archr_group="auto"
i7=""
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
sample_raw="$2"
shift 2
;;
-c|--cell)
cell="$2"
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
-i|--I7)
i7="$2"
shift 2
;;
-h|--help)
show_help
exit 0
;;
--archr-group)
archr_group="${2:-}"
case "$archr_group" in
auto|m) ;;
*)
exit 1
;;
esac
shift 2
;;
*)
echo "Unknown option: $1" >&2
echo "Use -h for help"
exit 1
;;
esac
done

# ---- Parameter check ----

if [[ -z $batch_raw || -z $sample_raw || -z $genome || -z $cell ]]; then
  echo "Error: -b <batch>, -s <sample>, -c <cell number> and -g <genome> are required."
  echo "Use -h for help."
  exit 1
fi

IFS='-' read -ra parts <<< "$batch_raw"
if [[ ${#parts[@]} -ge 2 ]]; then
  batch="${parts[0]}"
  sample="${sample_raw}-${parts[1]}"
else
  sample="${sample_raw}"
  batch="${batch_raw}"
fi

# dir

template_dir="/data01/home/liulab/script/singlecell_pipeline"
if [[ -n $i7 ]]; then
  bash_dir="/data01/home/users/${user}/Analysis/${batch}-${sample}/bash/${i7}"
else
  bash_dir="/data01/home/users/${user}/Analysis/${batch}-${sample}/bash"
fi
storage_dir="/home/liulab/storage"
barcode_dir="/data01/home/liulab/barcode"

mkdir -p "${bash_dir}"

if [[ -n $i7 ]]; then
  array1=$(( $(wc -l ${barcode_dir}/${batch}/${i7}/sn_${sample_raw}.txt | awk 'END{print $1}') - 1 ))
  array2=$(( $(wc -l ${barcode_dir}/${batch}/${i7}/cb_${sample_raw}.txt | awk 'END{print $1}') - 1 ))
  if [[ $libtype == "mo" ]]; then
    array3=$(( $(wc -l ${barcode_dir}/${batch}/${i7}/tb_${sample_raw}.txt | awk 'END{print $1}') - 1 ))
  fi
else
  array1=$(( $(wc -l ${barcode_dir}/${batch}/sn_${sample_raw}.txt | awk 'END{print $1}') - 1 ))
  array2=$(( $(wc -l ${barcode_dir}/${batch}/cb_${sample_raw}.txt | awk 'END{print $1}') - 1 ))
  if [[ $libtype == "mo" ]]; then
    array3=$(( $(wc -l ${barcode_dir}/${batch}/tb_${sample_raw}.txt | awk 'END{print $1}') - 1 ))
  fi
fi


if [[ -n $i7 ]]; then
  sample_log="${sample}-${i7}"
else
  sample_log=$sample
fi


# ----- Define each step ----

declare -A scripts1=(
  ["1-fastp"]="fastp.sh"
  ["2-umi_whitelist"]="umi_whitelist.sh"
  ["3-cellbarcode"]="cellbarcode.sh"
)

declare -A scripts2=(
  ["4-umi_extract"]="umi_extract.sh"
  ["5-trim"]="trim.sh"
  ["6-mapping"]="mapping.sh"
  ["7-CB_filter"]="CB_filter.sh"
  ["8-rmdup"]="rmdup.sh"
  ["9-filter"]="filter.sh"
)

declare -A scripts3=(
  ["10-sinto"]="sinto.sh"
  ["11-doublet"]="doublet.sh"
  ["12-bamCoverage"]="bamCoverage.sh"
)

render_template() {
  local template=$1
  local output=$2
  local array_count=$3
  sed -e "s|{{USER}}|$user|g" \
      -e "s|{{BATCH_RAW}}|$batch_raw|g" \
      -e "s|{{BATCH}}|$batch|g" \
      -e "s|{{SAMPLE_RAW}}|$sample_raw|g" \
      -e "s|{{SAMPLE_LOG}}|$sample_log|g" \
      -e "s|{{SAMPLE}}|$sample|g" \
      -e "s|{{CN}}|$cell|g" \
      -e "s|{{GENOME}}|$genome|g" \
      -e "s|{{TYPE}}|$libtype|g" \
      -e "s|{{ARCHR_GROUP}}|$archr_group|g" \
      -e "s|{{I7}}|$i7|g" \
      -e "s|{{ARRAY}}|$array_count|g" \
      "$template" > "$output"
}

for name in "${!scripts1[@]}"; do
  render_template "${template_dir}/${name}.sh" "${bash_dir}/${scripts1[$name]}" $array1
done

for name in "${!scripts2[@]}"; do
  render_template "${template_dir}/${name}.sh" "${bash_dir}/${scripts2[$name]}" $array2
done

if [[ $libtype == "mo" ]]; then
  render_template "${template_dir}/bam_extract.sh" "${bash_dir}/bam_extract.sh" $array3
fi

for name in "${!scripts3[@]}"; do
  if [[ $libtype == "mo" ]]; then
    render_template "${template_dir}/${name}.sh" "${bash_dir}/${scripts3[$name]}" $array3
  else
    render_template "${template_dir}/${name}.sh" "${bash_dir}/${scripts3[$name]}" $array2
  fi
done

fastp_script="${bash_dir}/fastp.sh"
umi_whitelist_script="${bash_dir}/umi_whitelist.sh"
cellbarcode_script="${bash_dir}/cellbarcode.sh"
umi_extract_script="${bash_dir}/umi_extract.sh"
trim_script="${bash_dir}/trim.sh"
mapping_script="${bash_dir}/mapping.sh"
CB_filter_script="${bash_dir}/CB_filter.sh"
rmdup_script="${bash_dir}/rmdup.sh"
filter_script="${bash_dir}/filter.sh"
bam_extract_script="${bash_dir}/bam_extract.sh"
sinto_script="${bash_dir}/sinto.sh"
doublet_script="${bash_dir}/doublet.sh"
bamCoverage_script="${bash_dir}/bamCoverage.sh"



# ----- Submit jobs ----

log_dir="/data01/home/users/${user}/Analysis/${batch}-${sample}/log"
if [[ -d $log_dir ]]; then
  echo -e "\033[1;33m[INFO]\033[0m Clearing old logs in $log_dir ..."
  rm -f ${log_dir}/${sample_log}*.log
fi

jid1=$(sbatch --parsable $fastp_script)
jid2=$(sbatch --dependency=afterok:${jid1} --parsable $umi_whitelist_script)
jid3=$(sbatch --dependency=afterok:${jid2} --parsable $cellbarcode_script)
jid4=$(sbatch --dependency=afterok:${jid3} --parsable $umi_extract_script)
jid5=$(sbatch --dependency=afterok:${jid4} --parsable $trim_script)
jid6=$(sbatch --dependency=afterok:${jid5} --parsable $mapping_script)
jid7=$(sbatch --dependency=afterok:${jid6} --parsable $CB_filter_script)
jid8=$(sbatch --dependency=afterok:${jid7} --parsable $rmdup_script)
jid9=$(sbatch --dependency=afterok:${jid8} --parsable $filter_script)
if [[ $libtype == "mo" ]]; then
#mo
  jid10=$(sbatch --dependency=afterok:${jid9} --parsable $bam_extract_script)
  jid11=$(sbatch --dependency=afterok:${jid10} --parsable $sinto_script)
  jid12=$(sbatch --dependency=afterok:${jid11} --parsable $doublet_script)
  jid13=$(sbatch --dependency=afterok:${jid12} --parsable $bamCoverage_script)
else
#repli
  jid10=$(sbatch --dependency=afterok:${jid9} --parsable $sinto_script)
  jid11=$(sbatch --dependency=afterok:${jid10} --parsable $doublet_script)
  jid12=$(sbatch --dependency=afterok:${jid11} --parsable $bamCoverage_script)
fi



# ---- Print results ----

RED="\033[1;31m"
BLUE="\033[1;34m"
NC="\033[0m"

echo -e "${BLUE}[INFO]${NC} Pipeline submitted successfully:"
echo -e "  ${RED}fastp${NC}              (${BLUE}$jid1${NC})"
echo -e "   ¡ý"
echo -e "  ${RED}UMI whitelist${NC}      (${BLUE}$jid2${NC})"
echo -e "   ¡ý"
echo -e "  ${RED}Cell barcode${NC}       (${BLUE}$jid3${NC})"
echo -e "   ¡ý"
echo -e "  ${RED}UMI extract${NC}        (${BLUE}$jid4${NC})"
echo -e "   ¡ý"
echo -e "  ${RED}Trim${NC}               (${BLUE}$jid5${NC})"
echo -e "   ¡ý"
echo -e "  ${RED}Mapping${NC}            (${BLUE}$jid6${NC})"
echo -e "   ¡ý"
echo -e "  ${RED}CB filter${NC}          (${BLUE}$jid7${NC})"
echo -e "   ¡ý"
echo -e "  ${RED}Remove duplicates${NC}  (${BLUE}$jid8${NC})"
echo -e "   ¡ý"
echo -e "  ${RED}Filter${NC}             (${BLUE}$jid9${NC})"

if [[ $libtype == "mo" ]]; then
#mo
  echo -e "   ¡ý"
  echo -e "  ${RED}BAM extract${NC}      (${BLUE}$jid10${NC})"
  echo -e "   ¡ý"
  echo -e "  ${RED}Sinto${NC}            (${BLUE}$jid11${NC})"
  echo -e "   ¡ý"
  echo -e "  ${RED}Remove doublet${NC}   (${BLUE}$jid12${NC})"
  echo -e "   ¡ý"
  echo -e "  ${RED}BamCoverage${NC}      (${BLUE}$jid13${NC})"
else
#repli
  echo -e "   ¡ý"
  echo -e "  ${RED}Sinto${NC}            (${BLUE}$jid10${NC})"
  echo -e "   ¡ý"
  echo -e "  ${RED}Remove doublet${NC}   (${BLUE}$jid11${NC})"
  echo -e "   ¡ý"
  echo -e "  ${RED}BamCoverage${NC}      (${BLUE}$jid12${NC})"
fi

echo
echo -e "${BLUE}[INFO]${NC} You can check your running jobs with:"
echo -e "squeue -u ${USER}"
