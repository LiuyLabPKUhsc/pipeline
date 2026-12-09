#!/bin/bash
#SBATCH -J bam_extract
#SBATCH --cpus-per-task=16
#SBATCH --mem=32G
#SBATCH --array=0-{{ARRAY}}
#SBATCH -o /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE_LOG}}_be_%a.log
#SBATCH -e /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE_LOG}}_be_%a.log
#SBATCH --open-mode=append

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) START: $(date) ==="
echo -e "============================================\n"

# ==================== #

wd="/data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}"
input_dir="${wd}/filter"
output_dir="${wd}/filter"
storage_dir="/home/liulab/storage"

i7={{I7}}
if [[ -n $i7 ]]; then
  barcode_dir="/data01/home/liulab/barcode/{{BATCH}}/${i7}"
else
  barcode_dir="/data01/home/liulab/barcode/{{BATCH}}"
fi

tb_file="${barcode_dir}/tb_{{SAMPLE_RAW}}.txt"

#barcode

mapfile -t samples < <(awk '{print $1}' "$tb_file")
mapfile -t t7_ranges < <(awk '{print $2}' "$tb_file")
sample="${samples[$SLURM_ARRAY_TASK_ID]}"
t7_range="${t7_ranges[$SLURM_ARRAY_TASK_ID]}"

get_barcodes() {
  local file=$1
  local ranges=$2
  local sed_cmd=""
    
  IFS=';' read -ra parts <<< "$ranges"
  for r in "${parts[@]}"; do
    sed_cmd+="${r}p;"
  done
    
  sed -n "$sed_cmd" "$file"
}

barcodes=($(get_barcodes "${storage_dir}/T7.txt" "$t7_range"))

#extract

temp_bam="${output_dir}/${sample}_extract_temp.bam"
> "$temp_bam"

for barcode in "${barcodes[@]}"; do
  samtools view "${input_dir}/${sample/_*}_paired.bam" | \
  awk -v bc="$barcode" 'BEGIN{FS=OFS="\t"} $0 ~ ("\tTB:Z:" bc "(\t|$)") {print $0}' >> "$temp_bam"
done

samtools view -H "${input_dir}/${sample/_*}_paired.bam" | \
cat - "$temp_bam" | \
samtools sort -@ $SLURM_CPUS_PER_TASK - -o "${output_dir}/${sample}_extract.bam"
samtools index "${output_dir}/${sample}_extract.bam"

rm "$temp_bam"

# ==================== #

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) END: $(date) ==="
echo -e "============================================\n"
