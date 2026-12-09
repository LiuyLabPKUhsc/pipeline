#!/bin/bash
#SBATCH -J UMI_extract
#SBATCH --cpus-per-task=8
#SBATCH --mem=16G
#SBATCH --array=0-{{ARRAY}}
#SBATCH -o /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE}}_next_%a.log
#SBATCH -e /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE}}_next_%a.log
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
# Date: Jan 2026
#
# Requirements:
#   - umi_tools
#   - GNU parallel environment (SLURM-based HPC)
#   - properly formatted barcode list (R1, R2, R3, T5, T7 files)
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
#   - The script assumes barcodes are split into three parts: cell_2 (R2), 
#     cell_3 (R1), cell_4 or umi_1 (T5) and cell_5 or cell_4 (T7)
#   - This script is customizable to single cell replication protocols
################################################################################

wd="/data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}"
input_dir="${wd}/extract"
output_dir="${wd}/extract"

#####

mapfile -t files < <(find "${input_dir}" -type f -name "*_cellbarcode.txt" | sort)
file="${files[$SLURM_ARRAY_TASK_ID]}"
base=$(basename "${file}" _cellbarcode.txt)


libtype={{TYPE}}
judge={{JUDGE}}

if [[ $judge -eq 1 ]]; then
  r1_file="${input_dir}/${base%[a-z]}_R1.fq.gz"
  r2_file="${input_dir}/${base%[a-z]}_R2.fq.gz"
  white_list="${output_dir}/${base%[a-z]}_whitelist.txt"
else
  r1_file="${input_dir}/${base}_R1.fq.gz"
  r2_file="${input_dir}/${base}_R2.fq.gz"
  white_list="${output_dir}/${base}_whitelist.txt"
fi

if [[ $libtype == "mo" ]]; then
  bc_pattern="(?P<cell_1>.{8})(?P<discard_1>TAGCTGTAGAGCACGCGTGG){e<=3}(?P<cell_2>.{8})(?P<discard_2>ATCCACGTGCTTGAGCGCGCTGCATACTTG){e<=3}(?P<cell_3>.{6})(?P<discard_3>CCCATGATCGTCCGATCGTCGGCAGCGTC){e<=3}(?P<umi_1>.{6}).*"
  bc_pattern2="(?P<discard_3>GTCTCGTGGGCTCGGCTGTCCCTGTCC){e<=3}(?P<cell_4>.{6}).*"
else
  bc_pattern="(?P<cell_1>.{8})(?P<discard_1>TAGCTGTAGAGCACGCGTGG){e<=3}(?P<cell_2>.{8})(?P<discard_2>ATCCACGTGCTTGAGCGCGCTGCATACTTG){e<=3}(?P<cell_3>.{6})(?P<discard_3>CCCATGATCGTCCGATCGTCGGCAGCGTC){e<=3}(?P<cell_4>.{6})(?P<umi_1>.{0}).*"
  bc_pattern2="(?P<discard_3>GTCTCGTGGGCTCGGCTGTCCCTGTCC){e<=3}(?P<cell_5>.{6}).*"
  white_list="${output_dir}/${base%[a-z]}_whitelist.txt"
fi

source /home/software/anaconda3/etc/profile.d/conda.sh
conda activate umi_env

barcode_file="${output_dir}/${base}_cellbarcode.txt"

grep -F -f "${barcode_file}" "${white_list}" > "${output_dir}/${base}_whitelist_corrected.txt"

#extract

umi_tools extract \
	--stdin "$r1_file" \
	--read2-in "$r2_file" \
	--stdout "${output_dir}/${base}_R1.extract.fq.gz" \
	--read2-out "${output_dir}/${base}_R2.extract.fq.gz" \
	--ignore-read-pair-suffixes \
	--extract-method=regex \
	--bc-pattern="$bc_pattern" \
	--bc-pattern2="$bc_pattern2" \
	--whitelist "${output_dir}/${base}_whitelist_corrected.txt" \
	--error-correct-cell \
	--log2stderr

# ==================== #

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) END: $(date) ==="
echo -e "============================================\n"
