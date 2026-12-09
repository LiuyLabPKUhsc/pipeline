#!/bin/bash
#SBATCH -J bamCoverage
#SBATCH --cpus-per-task=30
#SBATCH --mem=64G
#SBATCH --array=0-{{ARRAY}}
#SBATCH -o /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE_LOG}}_R_%a.log
#SBATCH -e /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE_LOG}}_R_%a.log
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
i7={{I7}}
if [[ $libtype == "mo" ]]; then
# mo
  if [[ -n $i7 ]]; then
    barcode_dir="/data01/home/liulab/barcode/{{BATCH}}/${i7}"
    tb_file="${barcode_dir}/tb_{{SAMPLE_RAW}}.txt"
    
    declare -a bases
    bases=($(awk '{print $1}' "${tb_file}"))
    base=${bases[$SLURM_ARRAY_TASK_ID]}
    file="${input_dir}/${base}_extract.bam"
  else
    mapfile -t files < <(find "${input_dir}" -maxdepth 1 -type f -name "*_extract.bam" | sort)
    file="${files[$SLURM_ARRAY_TASK_ID]}"
    base=$(basename "${file}" _extract.bam)
  fi
else
# repli
  if [[ -n $i7 ]]; then
    barcode_dir="/data01/home/liulab/barcode/{{BATCH}}/${i7}"
    summary_file="${barcode_dir}/cb_{{SAMPLE_RAW}}.txt"
    
    declare -a bases
    bases=($(awk '{print $1}' "${summary_file}"))
    base=${bases[$SLURM_ARRAY_TASK_ID]}
    file="${input_dir}/${base}_paired.bam"
  else
    mapfile -t files < <(find "${input_dir}" -maxdepth 1 -type f -name "*_paired.bam" | sort)
    file="${files[$SLURM_ARRAY_TASK_ID]}"
    base=$(basename "${file}" _paired.bam)
  fi
fi

source /home/software/anaconda3/etc/profile.d/conda.sh
conda activate common_pipeline

# sc after ArchR

b_f="${wd}/ArchR/${base}_barcodes_a.txt"
bt_f="${input_dir}/${base}_barcodes.txt"

awk '{print "CB:Z:" $1}' "${b_f}" > "${bt_f}"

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

