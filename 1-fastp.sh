#!/bin/bash
#SBATCH -J Fastp
#SBATCH --cpus-per-task=30
#SBATCH --mem=64G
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
input_dir="${storage_dir}/{{BATCH_RAW}}"
output_dir="${wd}/raw"
barcode_dir="/data01/home/liulab/barcode/{{BATCH_RAW}}"

mkdir -p "${output_dir}"

libtype={{TYPE}}

if [[ $libtype == "bulk" ]]; then

  map_file="${barcode_dir}/sn_{{SAMPLE}}.txt"

  declare -a bases
  bases=($(awk '{print $1}' "${map_file}"))
  declare -a samples
  samples=($(awk '{print $2}' "${map_file}"))
  base=${bases[$SLURM_ARRAY_TASK_ID]}
  sample=${samples[$SLURM_ARRAY_TASK_ID]}

  r1_file="${input_dir}/${base}/${base}_R1.fq.gz"
  [[ -f "$r1_file" ]] || r1_file="${input_dir}/${base}/${base}_raw_1.fq.gz"
  r2_file="${input_dir}/${base}/${base}_R2.fq.gz"
  [[ -f "$r2_file" ]] || r2_file="${input_dir}/${base}/${base}_raw_2.fq.gz"
  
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
    
#  pigz -dc -p $SLURM_CPUS_PER_TASK "${output_dir}/${sample}_R1.fq.gz" | \
#    awk 'NR%4==1 { sub(/^@/, ""); id = $1; sub(/1$/, "2", id); print id }' \
#    > "${output_dir}/${sample}_R1_ids.txt"
#  seqkit grep -j $SLURM_CPUS_PER_TASK -f "${output_dir}/${sample}_R1_ids.txt" \
#    "${r2_file}" \
#    -o "${output_dir}/${sample}_R2.fq.gz"   
#  rm "${output_dir}/${sample}_R1_ids.txt"
  
else # mo
  
  mapfile -t barcode_files < <(find "${barcode_dir}" -type f -name "B*_{{SAMPLE}}.txt" | sort)
  barcode_file="${barcode_files[$SLURM_ARRAY_TASK_ID]}"
  base=$(basename "${barcode_file}" _{{SAMPLE}}.txt)
  r1_file="${input_dir}/${base}/${base}_R1.fq.gz"
  [[ -f "$r1_file" ]] || r1_file="${input_dir}/${base}/${base}_raw_1.fq.gz"
  r2_file="${input_dir}/${base}/${base}_R2.fq.gz"
  [[ -f "$r2_file" ]] || r2_file="${input_dir}/${base}/${base}_raw_2.fq.gz"
  
  fastp \
    -i "${r1_file}" \
    -I "${r2_file}" \
    -o "${output_dir}/${base}_R1.fq.gz" \
    -O "${output_dir}/${base}_R2.fq.gz" \
    -q 30 \
    -l 30 \
    -w $SLURM_CPUS_PER_TASK \
    -h "${output_dir}/${base}_fastp_report.html" \
    -j "${output_dir}/${base}_fastp_report.json"
    
#  pigz -dc -p $SLURM_CPUS_PER_TASK "${output_dir}/${base}_R1.fq.gz" | \
#    awk 'NR%4==1 { sub(/^@/, ""); id = $1; sub(/1$/, "2", id); print id }' \
#    > "${output_dir}/${base}_R1_ids.txt"
#  seqkit grep -j $SLURM_CPUS_PER_TASK -f "${output_dir}/${base}_R1_ids.txt" \
#    "${r2_file}" \
#    -o "${output_dir}/${base}_R2.fq.gz"
#  rm "${output_dir}/${base}_R1_ids.txt"
  
fi

# ==================== #

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) END: $(date) ==="
echo -e "============================================\n"
