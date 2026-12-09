#!/bin/bash
#SBATCH -J Trim
#SBATCH --cpus-per-task=16
#SBATCH --mem=32G
#SBATCH --array=0-{{ARRAY}}
#SBATCH -o /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE}}_%a.log
#SBATCH -e /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE}}_%a.log
#SBATCH --open-mode=append

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) START: $(date) ==="
echo -e "============================================\n"

# ==================== #

wd="/data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}"
storage_dir="/home/liulab/storage"
input_dir="${wd}/raw"
output_dir="${wd}/trim"

mkdir -p "${output_dir}"

#####

mapfile -t r1_files < <(find "${input_dir}" -type f -name "*_R1.fq.gz" | sort)
r1_file="${r1_files[$SLURM_ARRAY_TASK_ID]}"
base=$(basename "${r1_file}" _R1.fq.gz)
r2_file="${input_dir}/${base}_R2.fq.gz"

source /home/software/anaconda3/etc/profile.d/conda.sh
conda activate common_pipeline

seqtk trimfq -b 126 "$r1_file" | pigz -p $SLURM_CPUS_PER_TASK > "${output_dir}/${base}_R1_RM.fq.gz"
seqtk trimfq -b 52 "$r2_file" | pigz -p $SLURM_CPUS_PER_TASK > "${output_dir}/${base}_R2_RM.fq.gz"

wait

# ==================== #

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) END: $(date) ==="
echo -e "============================================\n"
