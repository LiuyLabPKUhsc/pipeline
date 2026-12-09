#!/bin/bash
#SBATCH -J Fastq_multx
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
input_dir="${wd}/raw"
output_dir="${wd}/trim"
barcode_dir="/data01/home/liulab/barcode/{{BATCH_RAW}}"

mkdir -p "${output_dir}"

mapfile -t r1_files < <(find "${input_dir}" -type f -name "*_R1.fq.gz" | sort)
r1_file="${r1_files[$SLURM_ARRAY_TASK_ID]}"
base=$(basename "${r1_file}" _R1.fq.gz)
r2_file="${input_dir}/${base}_R2.fq.gz"

barcode_file="${barcode_dir}/${base}.txt"

source /home/software/anaconda3/etc/profile.d/conda.sh
conda activate common_pipeline

pt={{PAIR}}

if [[ $pt == "T5" ]]; then
  tn1=101
  tn2=25
elif [[ $pt == "R1" ]]; then
  tn1=66
  tn2=60
elif [[ $pt == "R2" ]]; then
  tn1=28
  tn2=98
elif [[ $pt == "R3" ]]; then
  tn1=0
  tn2=126
else
  echo echo "Error: invalid --pair value '$pair'. Must be one of T5, R1, or R2."
  exit 1
fi

seqtk trimfq -b 27 "${r2_file}" | pigz -p $SLURM_CPUS_PER_TASK > "${input_dir}/${base}_R2_RM.fq.gz"
seqtk trimfq -b $tn1 "${r1_file}" | pigz -p $SLURM_CPUS_PER_TASK > "${input_dir}/${base}_R1_RM.fq.gz"

fastq-multx -m 0 -d 0 -x -B "${barcode_file}" \
	"${input_dir}/${base}_R2_RM.fq.gz" "${input_dir}/${base}_R1_RM.fq.gz" \
	-o "${output_dir}/%_R2.fq" -o "${output_dir}/%_R1.fq"

mapfile -t sample_list < <(awk '{print $1}' "${barcode_file}")

for sample in "${sample_list[@]}"; do
  awk 'NR % 4 == 1 {sub(/ .*/, "", $0)} {print}' "${output_dir}/${sample}_R1.fq" | \
    pigz -p $SLURM_CPUS_PER_TASK > "${output_dir}/${sample}_R1.fq.gz"
  awk 'NR % 4 == 1 {sub(/ .*/, "", $0)} {print}' "${output_dir}/${sample}_R2.fq" | \
    pigz -p $SLURM_CPUS_PER_TASK > "${output_dir}/${sample}_R2.fq.gz"
done
wait

for sample in "${sample_list[@]}"; do
  seqtk trimfq -b $tn2 "${output_dir}/${sample}_R1.fq.gz" | \
    pigz -p $SLURM_CPUS_PER_TASK > "${output_dir}/${sample}_R1_RM.fq.gz"
  seqtk trimfq -b 25 "${output_dir}/${sample}_R2.fq.gz" | \
    pigz -p $SLURM_CPUS_PER_TASK > "${output_dir}/${sample}_R2_RM.fq.gz"
done

# ==================== #

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) END: $(date) ==="
echo -e "============================================\n"
