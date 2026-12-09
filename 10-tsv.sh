#!/bin/bash
#SBATCH -J sc_tsv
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
output_dir="${wd}/text"

mkdir -p "${output_dir}"

source /home/software/anaconda3/etc/profile.d/conda.sh
conda activate sinto_env

libtype={{TYPE}}
if [[ $libtype == "mo" ]]; then
# mo
  mapfile -t files < <(find "${input_dir}" -maxdepth 1 -type f -name "*_extract.bam" | sort)
  file="${files[$SLURM_ARRAY_TASK_ID]}"
  base=$(basename "${file}" _extract.bam)

  samtools view -@ $SLURM_CPUS_PER_TASK "${file}" | \
  awk -v OFS="\t" '
  {
    bc = "";
    for (i=12; i<=NF; i++) {
      if ($i ~ /^BC:Z:/) {
        bc = substr($i, 6);
        break;
      }
    }
    if (bc == "" || $3 == "*") next;
    cigar = $6;
    ref_span = 0;
    temp_cigar = cigar;
    while (match(temp_cigar, /([0-9]+)([MIDNSHPX=])/)) {
      len = substr(temp_cigar, RSTART, RLENGTH - 1);
      type = substr(temp_cigar, RSTART + RLENGTH - 1, 1);
      if (type ~ /[MDNX=]/) {
        ref_span += len;
      }
      temp_cigar = substr(temp_cigar, RSTART + RLENGTH);
    }
    start = $4 - 1;
    end = start + ref_span;
    print $3, start, end, bc;
  }' | \
  sort --parallel=$SLURM_CPUS_PER_TASK -S 4G | \
  uniq -c | \
  awk -v OFS="\t" '{print $2, $3, $4, $5, $1}' > "${output_dir}/${base}.tsv"
else
# repli
  mapfile -t files < <(find "${input_dir}" -maxdepth 1 -type f -name "*_filtered.bam" | sort)
  file="${files[$SLURM_ARRAY_TASK_ID]}"
  base=$(basename "${file}" _filtered.bam)
  
  samtools view -@ $SLURM_CPUS_PER_TASK "${file}" | \
  awk -v OFS="\t" '
  {
    bc = "";
    for (i=12; i<=NF; i++) {
      if ($i ~ /^CB:Z:/) {
        bc = substr($i, 6);
        break;
      }
    }
    if (bc == "" || $3 == "*") next;
    cigar = $6;
    ref_span = 0;
    temp_cigar = cigar;
    while (match(temp_cigar, /([0-9]+)([MIDNSHPX=])/)) {
      len = substr(temp_cigar, RSTART, RLENGTH - 1);
      type = substr(temp_cigar, RSTART + RLENGTH - 1, 1);
      if (type ~ /[MDNX=]/) {
        ref_span += len;
      }
      temp_cigar = substr(temp_cigar, RSTART + RLENGTH);
    }
    start = $4 - 1;
    end = start + ref_span;
    print $3, start, end, bc;
  }' | \
  sort --parallel=$SLURM_CPUS_PER_TASK -S 4G | \
  uniq -c | \
  awk -v OFS="\t" '{print $2, $3, $4, $5, $1}' > "${output_dir}/${base}.tsv"
fi

###

wait

#htslib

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