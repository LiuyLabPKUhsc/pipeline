#!/bin/bash
#SBATCH -J CB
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
input_dir="${wd}/mapping"
output_dir="${wd}/filter"
libtype={{TYPE}}

mkdir -p "${output_dir}"

mapfile -t files < <(find "${input_dir}" -maxdepth 1 -type f -name "*.bam" | sort)
file="${files[$SLURM_ARRAY_TASK_ID]}"
base=$(basename "${file}" .bam)

# CB

if [[ $libtype == "mo" ]]; then
# mo
  samtools view -@ $SLURM_CPUS_PER_TASK "${file}" | \
  awk 'BEGIN{FS=OFS="\t"} NF==15 {
    split($1, arr, "_")
    readname = arr[1]
    cb = arr[2]
    tb = arr[3]
    bc = cb tb
    $1 = readname
    print $0, "CB:Z:"cb, "TB:Z:"tb, "BC:Z:"bc
  }' > "${output_dir}/${base}_CB_TB_temp.bam"
else
# repli
  samtools view -@ $SLURM_CPUS_PER_TASK "${file}" | \
  awk 'BEGIN{FS=OFS="\t"} NF==15 {
    split($1, arr, "_")
    readname = arr[1]
    cb = arr[2]
    tb = substr(cb, length(cb) - 5, 6)
    $1 = readname
    print $0, "CB:Z:"cb, "TB:Z:"tb
  }' > "${output_dir}/${base}_CB_TB_temp.bam"
fi

samtools view -H "${file}" | \
cat - "${output_dir}/${base}_CB_TB_temp.bam" | \
samtools sort -@ $SLURM_CPUS_PER_TASK - -o "${output_dir}/${base}_CB_TB.bam"

rm "${output_dir}/${base}_CB_TB_temp.bam"

# ==================== #

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) END: $(date) ==="
echo -e "============================================\n"
