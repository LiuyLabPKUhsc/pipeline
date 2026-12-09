#!/bin/bash
#SBATCH -J sc_Filter
#SBATCH --cpus-per-task=30
#SBATCH --mem=64G
#SBATCH --array=0-{{ARRAY}}
#SBATCH -o /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE}}_next_%a.log
#SBATCH -e /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE}}_next_%a.log
#SBATCH --open-mode=append

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) START: $(date) ==="
echo -e "============================================\n"

# ==================== #

wd="/data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}"
input_dir="${wd}/rmdup"
output_dir="${wd}/filter"
blacklist_dir="/home/liulab/genome/blacklist"

mkdir -p "${output_dir}"

mapfile -t files < <(find "${input_dir}" -maxdepth 1 -type f -name "*_rmdup.bam" | sort)
file="${files[$SLURM_ARRAY_TASK_ID]}"
base=$(basename "${file}" _rmdup.bam)

# filter

bedtools intersect -v -abam "${file}" -b "${blacklist_dir}/{{GENOME}}_Blacklist.bed" > "${output_dir}/${base}_temp.bam"

samtools view -@ $SLURM_CPUS_PER_TASK -h -F 256 -q 30 "${output_dir}/${base}_temp.bam" | \
samtools sort -@ $SLURM_CPUS_PER_TASK -o "${output_dir}/${base}_filtered.bam"

samtools index "${output_dir}/${base}_filtered.bam"

rm "${output_dir}/${base}_temp.bam"

# stat

stat_dir="${wd}/stat"
mkdir -p "${stat_dir}"
stat_file="${stat_dir}/${base}_stat.txt"
> "${stat_file}"

{
  echo "${base}"
  raw_reads=$(zcat "${wd}/trim/${base}_R1.extract_RM.fq.gz" | wc -l)
  raw_counts=$((raw_reads / 4))
  echo "Raw (after extract) ${raw_counts}"
  echo "Mapping $(samtools view -@ $SLURM_CPUS_PER_TASK -c "${wd}/mapping/${base}.bam")"
  echo "CB $(samtools view -@ $SLURM_CPUS_PER_TASK -c "${output_dir}/${base}_CB_TB.bam")"
  echo "rmdup $(samtools view -@ $SLURM_CPUS_PER_TASK -c "${file}")"
  echo "Filtered $(samtools view -@ $SLURM_CPUS_PER_TASK -c "${output_dir}/${base}_filtered.bam")"
} > "${stat_file}"

# ==================== #

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) END: $(date) ==="
echo -e "============================================\n"
