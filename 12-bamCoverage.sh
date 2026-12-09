#!/bin/bash
#SBATCH -J bamCoverage
#SBATCH --cpus-per-task=30
#SBATCH --mem=64G
#SBATCH --array=0-{{ARRAY}}
#SBATCH -o /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE}}_R_%a.log
#SBATCH -e /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE}}_R_%a.log
#SBATCH --open-mode=append

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) START: $(date) ==="
echo -e "============================================\n"

# ==================== #

wd="/data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}"
input_dir="${wd}/filter"
output_dir="${wd}/bw"

mkdir -p "${output_dir}"

libtype={{TYPE}}
if [[ $libtype == "mo" ]]; then
# mo
  mapfile -t files < <(find "${input_dir}" -maxdepth 1 -type f -name "*_extract.bam" | sort)
  file="${files[$SLURM_ARRAY_TASK_ID]}"
  base=$(basename "${file}" _extract.bam)
else
# repli
  mapfile -t files < <(find "${input_dir}" -maxdepth 1 -type f -name "*_filtered.bam" | sort)
  file="${files[$SLURM_ARRAY_TASK_ID]}"
  base=$(basename "${file}" _filtered.bam)
fi

source /home/software/anaconda3/etc/profile.d/conda.sh
conda activate common_pipeline

# sc after ArchR

b_f="${wd}/ArchR/${base}_barcodes_a.txt"
bt_f="${input_dir}/${base}_barcodes.txt"

if [[ $libtype == "mo" ]]; then
  # mo
  awk '{print "BC:Z:" $1}' "${b_f}" > "${bt_f}"
else
  # repli
  awk '{print "CB:Z:" $1}' "${b_f}" > "${bt_f}"
fi

scb="${input_dir}/${base}_sca.bam"

samtools view -h "${file}" \
| grep -F -f "${bt_f}" > "${output_dir}/${base}_sca_temp.bam"
samtools view -H "${file}" | \
cat - "${output_dir}/${base}_sca_temp.bam" | \
samtools sort -@ $SLURM_CPUS_PER_TASK - -o "${scb}"
samtools index "${scb}"

rm "${output_dir}/${base}_sca_temp.bam"
rm "${bt_f}"

###bamCoverage

bamCoverage -b "${scb}" \
  -o "${output_dir}/${base}_1K_RPKM.bw" \
  --binSize 1000 \
  --normalizeUsing RPKM \
  --numberOfProcessors $SLURM_CPUS_PER_TASK
  
bamCoverage -b "${scb}" \
  -o "${output_dir}/${base}_50_RPKM.bw" \
  --binSize 50 \
  --normalizeUsing RPKM \
  --numberOfProcessors $SLURM_CPUS_PER_TASK

