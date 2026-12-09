#!/bin/bash
#SBATCH -J Mapping
#SBATCH --cpus-per-task=30
#SBATCH --mem=64G
#SBATCH --array=0-{{ARRAY}}
#SBATCH -o /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE}}_next_%a.log
#SBATCH -e /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE}}_next_%a.log
#SBATCH --open-mode=append

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) START: $(date) ==="
echo -e "============================================\n"

# ==================== #

wd="/data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}" 
input_dir="${wd}/trim"
output_dir="${wd}/mapping"
genome_dir="/home/liulab/genome"

mkdir -p "${output_dir}"

fa_file="${genome_dir}/{{GENOME}}/{{GENOME}}.fa"

shopt -s nullglob
fq_files=("${input_dir}"/*_R[12].fq "${input_dir}"/*_R[12].fq.gz)
shopt -u nullglob

if [[ ${#fq_files[@]} -gt 0 ]]; then
  rm -f "${fq_files[@]}"
fi

#sam

mapfile -t files < <(find "${input_dir}" -maxdepth 1 -type f -name "*_R1_RM.fq.gz" | sort)
r1_file="${files[$SLURM_ARRAY_TASK_ID]}"
base=$(basename "${r1_file}" _R1_RM.fq.gz)
r2_file="${input_dir}/${base}_R2_RM.fq.gz"
file="${output_dir}/${base}.sam"

source /home/software/anaconda3/etc/profile.d/conda.sh
conda activate common_pipeline

bwa mem -t $SLURM_CPUS_PER_TASK -k 20 \
  -M \
  "$fa_file" \
	"$r2_file" \
	> "${file}"

#bam

samtools view -hbS -q 30 "${file}" \
| samtools sort -@ $SLURM_CPUS_PER_TASK -T "${output_dir}/${base}" - > \
"${output_dir}/${base}.bam"

rm "${file}"

# ==================== #

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) END: $(date) ==="
echo -e "============================================\n"
