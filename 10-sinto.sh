#!/bin/bash
#SBATCH -J sc_Sinto
#SBATCH --cpus-per-task=16
#SBATCH --mem=64G
#SBATCH --array=0-{{ARRAY}}%1
#SBATCH -o /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE_LOG}}_R_%a.log
#SBATCH -e /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE_LOG}}_R_%a.log
#SBATCH --open-mode=append

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) START: $(date) ==="
echo -e "============================================\n"

# ==================== #

wd="/data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}"
input_dir="${wd}/filter"
output_dir="${wd}/text"

mkdir -p "${output_dir}"

source /home/software/anaconda3/etc/profile.d/conda.sh
conda activate sinto_env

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
  
  sinto fragments -b "${file}" \
	-f "${output_dir}/${base}.tsv" \
	-t BC \
	--nproc $SLURM_CPUS_PER_TASK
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
  
  sinto fragments -b "${file}" \
	-f "${output_dir}/${base}.tsv" \
	-t CB \
	--nproc $SLURM_CPUS_PER_TASK
fi

###

wait

#htslib

rm -f "${output_dir}/${base}_sort.tsv.gz" "${output_dir}/${base}_sort.tsv.gz.tbi"
sort -k1,1 -k2,2n "${output_dir}/${base}.tsv" > "${output_dir}/${base}_sort.tsv"
bgzip "${output_dir}/${base}_sort.tsv"
tabix -p bed "${output_dir}/${base}_sort.tsv.gz"

zcat "${output_dir}/${base}_sort.tsv.gz" | cut -f4 | sort | uniq -c | sort -nr | \
awk '{print $2 "\t" $1}' > "${output_dir}/${base}_barcodes.tsv"

cut -f1 "${output_dir}/${base}_barcodes.tsv" > "${output_dir}/${base}_barcodes.txt"

zcat "${output_dir}/${base}_sort.tsv.gz" | awk '{
  barcode = $4;
  tlen = $3 - $2 + 1;
  
  print barcode, $1, $2, "+", tlen;
}' OFS="\t" | gzip > "${output_dir}/${base}_se.tsv.gz"

rm "${output_dir}/${base}.tsv"

# ==================== #

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) END: $(date) ==="
echo -e "============================================\n"
