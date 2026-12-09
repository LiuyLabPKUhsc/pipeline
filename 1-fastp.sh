#!/bin/bash
#SBATCH -J sc_Fastp
#SBATCH --cpus-per-task=30
#SBATCH --mem=64G
#SBATCH --array=0-{{ARRAY}}
#SBATCH -o /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE_LOG}}_%a.log
#SBATCH -e /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE_LOG}}_%a.log
#SBATCH --open-mode=append

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) START: $(date) ==="
echo -e "============================================\n"

# ==================== #

wd="/data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}"
storage_dir="/home/liulab/storage"
output_dir="${wd}/extract"

mkdir -p "${output_dir}"

i7={{I7}}
if [[ -n $i7 ]]; then
  input_dir="${storage_dir}/{{BATCH_RAW}}/${i7}"
  barcode_dir="/data01/home/liulab/barcode/{{BATCH}}/${i7}"
else
  input_dir="${storage_dir}/{{BATCH_RAW}}"
  barcode_dir="/data01/home/liulab/barcode/{{BATCH}}"
fi

map_file="${barcode_dir}/sn_{{SAMPLE_RAW}}.txt"
declare -A sample_map
while read -r base sample; do
  sample_map["${base}"]="${sample}"
done < "${map_file}"

declare -a bases
bases=($(awk '{print $1}' "${map_file}"))
declare -a samples
samples=($(awk '{print $2}' "${map_file}"))
base=${bases[$SLURM_ARRAY_TASK_ID]}
sample=${samples[$SLURM_ARRAY_TASK_ID]}

if [[ -n $i7 ]]; then
  r1_file="${input_dir}/${base}_R1.fq.gz"
  [[ -f "$r1_file" ]] || r1_file="${input_dir}/${base}_raw_1.fq.gz"
  r2_file="${input_dir}/${base}_R2.fq.gz"
  [[ -f "$r2_file" ]] || r2_file="${input_dir}/${base}_raw_2.fq.gz"
else
  r1_file="${input_dir}/${base}/${base}_R1.fq.gz"
  [[ -f "$r1_file" ]] || r1_file="${input_dir}/${base}/${base}_raw_1.fq.gz"
  r2_file="${input_dir}/${base}/${base}_R2.fq.gz"
  [[ -f "$r2_file" ]] || r2_file="${input_dir}/${base}/${base}_raw_2.fq.gz"
fi

fastp \
  -i "${r1_file}" \
  -I "${r2_file}" \
  -o "${output_dir}/${sample}_R1.fq.gz" \
  -O "${output_dir}/${sample}_R2.fq.gz" \
  -q 30 \
  -l 30 \
  -w $SLURM_CPUS_PER_TASK \
  -h "${output_dir}/${sample}_fastp_report.html" \
  -j "${output_dir}/${sample}_fastp_report.json"
  
#pigz -dc -p $SLURM_CPUS_PER_TASK "${output_dir}/${sample}_R1.fq.gz" | \
#  awk 'NR%4==1 { sub(/^@/, ""); id = $1; sub(/1$/, "2", id); print id }' \
#  > "${output_dir}/${sample}_R1_ids.txt"
#seqkit grep -j $SLURM_CPUS_PER_TASK -f "${output_dir}/${sample}_R1_ids.txt" \
#  "${r2_file}" \
#  -o "${output_dir}/${sample}_R2.fq.gz"
#rm "${output_dir}/${sample}_R1_ids.txt"

# ==================== #

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) END: $(date) ==="
echo -e "============================================\n"
