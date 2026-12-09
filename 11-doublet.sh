#!/bin/bash
#SBATCH -J R_doublet_ArchR
#SBATCH --cpus-per-task=16
#SBATCH --mem=48G
#SBATCH --array=0-{{ARRAY}}
#SBATCH -o /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE}}_R_%a.log
#SBATCH -e /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE}}_R_%a.log
#SBATCH --open-mode=append

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) START: $(date) ==="
echo -e "============================================\n"

# ==================== #

wd="/data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}"
input_dir="${wd}/text"

mapfile -t files < <(find "${input_dir}" -maxdepth 1 -type f -name "*_sort.tsv.gz" | sort)
file="${files[$SLURM_ARRAY_TASK_ID]}"
base=$(basename "${file}" _sort.tsv.gz)

source /home/software/anaconda3/etc/profile.d/conda.sh
conda activate r4

dir="/data01/home/liulab/script/singlecell_pipeline/Rscript"
genome={{GENOME}}

Rscript "${dir}/db_ArchR.R" ${wd} ${base} ${genome}

# ==================== #

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) END: $(date) ==="
echo -e "============================================\n"
