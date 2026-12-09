#!/bin/bash
#SBATCH -J R_barcode_array
#SBATCH --cpus-per-task=8
#SBATCH --mem=16G
#SBATCH --array=0-0
#SBATCH -o /data01/home/users/xiezj/Analysis/Liu036-JZ033/log/JZ033_next_%a.log
#SBATCH -e /data01/home/users/xiezj/Analysis/Liu036-JZ033/log/JZ033_next_%a.log
#SBATCH --open-mode=append

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) START: $(date) ==="
echo -e "============================================\n"

# ==================== #

wd="/data01/home/users/xiezj/Analysis/Liu036-JZ033"
input_dir="${wd}/text/process"

mapfile -t files < <(find "${input_dir}" -maxdepth 1 -type f -name "*_dist.tsv" | sort)
file="${files[$SLURM_ARRAY_TASK_ID]}"
base=$(basename "${file}" _dist.tsv)

source /home/software/anaconda3/etc/profile.d/conda.sh
conda activate r4

dir="${wd}/Rscript"

Rscript "${dir}/barcode.R" ${wd} ${base}

# ==================== #

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) END: $(date) ==="
echo -e "============================================\n"
