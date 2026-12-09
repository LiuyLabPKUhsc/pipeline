#!/bin/bash
#SBATCH -J bed2bw
#SBATCH --cpus-per-task=8
#SBATCH --mem=16G
#SBATCH --array=0-1
#SBATCH -o /home/liulab/log/%x_%A_%a.log
#SBATCH -e /home/liulab/log/%x_%A_%a.log

wd="/home/liulab"
input_dir="${wd}/bed"
output_dir="${wd}/control"

input_dir_real=$(readlink -f $input_dir)
mapfile -t files < <(find "${input_dir_real}" -maxdepth 1 -type f -name "GSM3536522*" | sort)
file="${files[$SLURM_ARRAY_TASK_ID]}"
base=$(basename "${file}" .bed)
total_reads=$(wc -l < "${file}")

source /home/software/anaconda3/etc/profile.d/conda.sh
conda activate common_pipeline

for bs in 50 1000; do
  if (( bs >= 1000 )); then
    bk="$((bs / 1000))K"
  else
    bk="${bs}"
  fi
  
  bedtools coverage \
    -a "${input_dir}/hg19_${bk}.bed" \
    -b "${file}" \
    -counts > "${output_dir}/${base}_${bk}.bdg"
  
  awk -v total="$total_reads" -v bs="$bs" 'BEGIN { OFS="\t" }
  {
    bin_len_kb = bs / 1000
    million_reads = total / 1e6
    rpkm = $4 / (bin_len_kb * million_reads)
    print $1, $2, $3, rpkm
  }' "${output_dir}/${base}_${bk}.bdg" > "${output_dir}/${base}_${bk}_RPKM.bdg"
  
  bedGraphToBigWig \
    "${output_dir}/${base}_${bk}_RPKM.bdg" \
    "/home/liulab/genome/hg19/hg19.chrom.sizes.txt" \
    "${output_dir}/${base}_${bk}_RPKM.bw"
    
  rm "${output_dir}/${base}_${bk}.bdg" "${output_dir}/${base}_${bk}_RPKM.bdg"
done
