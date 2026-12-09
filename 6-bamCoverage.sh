#!/bin/bash
#SBATCH -J bamCoverage
#SBATCH --cpus-per-task=16
#SBATCH --mem=32G
#SBATCH --array=0-{{ARRAY}}
#SBATCH -o /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE}}_next_%a.log
#SBATCH -e /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE}}_next_%a.log
#SBATCH --open-mode=append

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) START: $(date) ==="
echo -e "============================================\n"

# ==================== #

wd="/data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}"
input_dir="${wd}/filter"
output_dir="${wd}/bw"

mkdir -p "${output_dir}"

mapfile -t files < <(find "${input_dir}" -maxdepth 1 -type f -name "*_filtered.bam" | sort)
file="${files[$SLURM_ARRAY_TASK_ID]}"
base=$(basename "${file}" _filtered.bam)

source /home/software/anaconda3/etc/profile.d/conda.sh
conda activate common_pipeline

#bamCoverage

bamCoverage -b "${file}" -o "${output_dir}/${base}_50_RPKM.bw" \
  --binSize 50 \
  --normalizeUsing RPKM \
  --numberOfProcessors $SLURM_CPUS_PER_TASK

bamCoverage -b "${file}" -o "${output_dir}/${base}_1K_RPKM.bw" \
  --binSize 1000 \
  --normalizeUsing RPKM \
  --numberOfProcessors $SLURM_CPUS_PER_TASK

#bamCoverage -b "${file}" -o "${output_dir}/${base}_500_RPKM.bw" --binSize 500 --normalizeUsing RPKM --numberOfProcessors 6
#bamCoverage -b "${file}" -o "${output_dir}/${base}_1K_RPKM.bw" --binSize 1000 --normalizeUsing RPKM --numberOfProcessors 6
#bamCoverage -b "${file}" -o "${output_dir}/${base}_2K_RPKM.bw" --binSize 2000 --normalizeUsing RPKM --numberOfProcessors 6
#bamCoverage -b "${file}" -o "${output_dir}/${base}_5K_RPKM.bw" --binSize 5000 --normalizeUsing RPKM --numberOfProcessors 6

# ==================== #

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) END: $(date) ==="
echo -e "============================================\n"
