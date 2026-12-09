#!/bin/bash
#SBATCH -J sc_Trim
#SBATCH --cpus-per-task=60
#SBATCH --mem=128G
#SBATCH --array=0-{{ARRAY}}
#SBATCH -o /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE_LOG}}_next_%a.log
#SBATCH -e /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE_LOG}}_next_%a.log
#SBATCH --open-mode=append

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) START: $(date) ==="
echo -e "============================================\n"

# ==================== #

wd="/data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}"
input_dir="${wd}/extract"
output_dir="${wd}/trim"

mkdir -p "${output_dir}"

i7={{I7}}
if [[ -n $i7 ]]; then
  barcode_dir="/data01/home/liulab/barcode/{{BATCH}}/${i7}"
  summary_file="${barcode_dir}/cb_{{SAMPLE_RAW}}.txt"
  
  declare -a bases
  bases=($(awk '{print $1}' "${summary_file}"))
  base=${bases[$SLURM_ARRAY_TASK_ID]}
  r1_file="${input_dir}/${base}_R1.extract.fq.gz"
else
  mapfile -t files < <(find "${input_dir}" -maxdepth 1 -type f -name "*_R1.extract.fq.gz" | sort)
  r1_file="${files[$SLURM_ARRAY_TASK_ID]}"
  base=$(basename "${r1_file}" _R1.extract.fq.gz)
fi
r2_file="${input_dir}/${base}_R2.extract.fq.gz" 



source /home/software/anaconda3/etc/profile.d/conda.sh
conda activate common_pipeline

seqtk trimfq -b 19 "$r1_file" | pigz -p $SLURM_CPUS_PER_TASK > "${output_dir}/${base}_R1.extract_RM.fq.gz"
seqtk trimfq -b 19 "$r2_file" | pigz -p $SLURM_CPUS_PER_TASK > "${output_dir}/${base}_R2.extract_RM.fq.gz"

# ==================== #

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) END: $(date) ==="
echo -e "============================================\n"
