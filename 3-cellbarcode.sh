#!/bin/bash
#SBATCH -J cellbarcode
#SBATCH --cpus-per-task=4
#SBATCH --mem=8G
#SBATCH --array=0-{{ARRAY}}
#SBATCH -o /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE}}_%a.log
#SBATCH -e /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE}}_%a.log
#SBATCH --open-mode=append

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) START: $(date) ==="
echo -e "============================================\n"

# ==================== #

wd="/data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}"
input_dir="${wd}/extract"
output_dir="${wd}/extract"
storage_dir="/home/liulab/storage"
libtype={{TYPE}}
i7={{I7}}
if [[ -n $i7 ]]; then
  barcode_dir="/data01/home/liulab/barcode/{{BATCH}}/${i7}"
else
  barcode_dir="/data01/home/liulab/barcode/{{BATCH}}"
fi
summary_file="${barcode_dir}/cb_{{SAMPLE_RAW}}.txt"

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

while read sample t7_range t5_range r1_range r2_range r3_range; do
  barcode_file="${output_dir}/${sample}_cellbarcode.txt"
  > "${barcode_file}"

  barcodes1=($(get_barcodes "${storage_dir}/R2.txt" "$r3_range"))
  barcodes2=($(get_barcodes "${storage_dir}/R2.txt" "$r2_range"))
  barcodes3=($(get_barcodes "${storage_dir}/R1.txt" "$r1_range"))
  barcodes4=($(get_barcodes "${storage_dir}/T5.txt" "$t5_range"))
  barcodes5=($(get_barcodes "${storage_dir}/T7.txt" "$t7_range"))

#For multi-omics T7 is not included
  if [[ $libtype == "mo" ]]; then
  # mo
    for r3 in "${barcodes1[@]}"; do
      for r2 in "${barcodes2[@]}"; do
        for r1 in "${barcodes3[@]}"; do
          for t7 in "${barcodes5[@]}"; do
            echo "${r3}${r2}${r1}${t7}" >> "${barcode_file}"
          done
        done
      done
    done
  else
  # repli
    for r3 in "${barcodes1[@]}"; do
      for r2 in "${barcodes2[@]}"; do
        for r1 in "${barcodes3[@]}"; do
          for t5 in "${barcodes4[@]}"; do
            for t7 in "${barcodes5[@]}"; do
              echo "${r3}${r2}${r1}${t5}${t7}" >> "${barcode_file}"
            done
          done
        done
      done
    done
  fi
done < "${summary_file}"

# ==================== #

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) END: $(date) ==="
echo -e "============================================\n"
