#!/bin/bash
#SBATCH -J UMI_whitelist
#SBATCH --cpus-per-task=8
#SBATCH --mem=16G
#SBATCH --array=0-{{ARRAY}}
#SBATCH -o /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE_LOG}}_%a.log
#SBATCH -e /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE_LOG}}_%a.log
#SBATCH --open-mode=append

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) START: $(date) ==="
echo -e "============================================\n"

################################################################################
# Script Name: UMI_extract
# Description: This script performs barcode whitelisting and UMI extraction for 
#              replication sequencing data
#
# Author: ZIJUN XIE
# Date: August 2025
#
# Requirements:
#   - umi_tools
#   - GNU parallel environment (SLURM-based HPC)
#   - properly formatted barcode list (R1, R2, T5, T7 files)
#
# Input:
#   - Paired-end FASTQ files: *_R1.fq.gz and *_R2.fq.gz
#   - Custom regex barcode structure
#   - User-provided barcode sequences for whitelist filtering
#
# Output:
#   - Corrected whitelist
#   - Extracted FASTQ files with annotated barcodes and UMIs
#
# Usage:
#   Submit with sbatch, modify SLURM array index to process multiple samples
#
# Notes:
#   - The script assumes barcodes are split into three parts: cell_1 (R2), 
#     cell_2 (R1), cell_3 (T5) and cell_4 or umi_1 (T7)
#   - This script is customizable to single cell replication protocols
################################################################################

wd="/data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}"
input_dir="${wd}/extract"
output_dir="${wd}/extract"

#####

i7={{I7}}
if [[ -n $i7 ]]; then
  barcode_dir="/data01/home/liulab/barcode/{{BATCH}}/${i7}"
  map_file="${barcode_dir}/sn_{{SAMPLE_RAW}}.txt"

  declare -a bases
  bases=($(awk '{print $2}' "${map_file}"))
  base=${bases[$SLURM_ARRAY_TASK_ID]}
  
  r1_file="${input_dir}/${base}_R1.fq.gz"
else
  mapfile -t files < <(find "${input_dir}" -type f -name "*_R1.fq.gz" | sort)
  r1_file="${files[$SLURM_ARRAY_TASK_ID]}"
  base=$(basename "${r1_file}" _R1.fq.gz)
fi
r2_file="${input_dir}/${base}_R2.fq.gz"




libtype={{TYPE}}
if [[ $libtype == "mo" ]]; then
# mo
  bc_pattern="(?P<cell_1>.{8})(?P<discard_1>GCTTGAGCGCGCTGCATACTTG){e<=3}(?P<cell_2>.{6})(?P<discard_2>CCCATGATCGTCCGATCGTCGGCAGCGTC){e<=3}(?P<cell_3>.{6}).*"
  bc_pattern2="(?P<discard_3>GTCTCGTGGGCTCGGCTGTCCCTGTCC){e<=3}(?P<umi_1>.{6}).*"
else
# repli
  bc_pattern="(?P<cell_1>.{8})(?P<discard_1>GCTTGAGCGCGCTGCATACTTG){e<=3}(?P<cell_2>.{6})(?P<discard_2>CCCATGATCGTCCGATCGTCGGCAGCGTC){e<=3}(?P<cell_3>.{6})(?P<umi_1>.{0}).*"
  bc_pattern2="(?P<discard_3>GTCTCGTGGGCTCGGCTGTCCCTGTCC){e<=3}(?P<cell_4>.{6}).*"
fi

source /home/software/anaconda3/etc/profile.d/conda.sh
conda activate umi_env

#Attention!!! set cell number

white_list="${output_dir}/${base}_whitelist.txt"

umi_tools whitelist \
	--stdin "$r1_file" \
	--read2-in "$r2_file" \
	--extract-method=regex \
	--bc-pattern="$bc_pattern" \
	--bc-pattern2="$bc_pattern2" \
	--set-cell-number={{CN}} \
	--error-correct-threshold=1 \
	--ed-above-threshold=correct \
	--log2stderr \
	--knee-method=distance \
	--plot-prefix "${output_dir}/${base}" \
	> "${white_list}"
 
# ==================== #

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) END: $(date) ==="
echo -e "============================================\n"
