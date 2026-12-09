#!/bin/bash
#SBATCH --job-name=HTGTS_3-summary
#SBATCH --cpus-per-task=1
#SBATCH --mem=2G
#SBATCH -o /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE}}_3-summary_%j.log
#SBATCH -e /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE}}_3-summary_%j.log
#SBATCH --open-mode=append

set -euo pipefail
cp -- "${run_dir}/stat/junction_counts.tsv" "${run_dir}/stat/filtered_tlx_file_counts.tsv"

count_pairs() {
  local stage=$1 library=$2 mate
  for mate in R1 R2; do
    gzip -cd -- "${run_dir}/${stage}/${library}_${mate}.fq.gz" |
      awk 'END {if (NR % 4) exit 1; print NR / 4}'
  done | awk 'NR == 1 {n = $1} END {if (NR != 2 || n != $1) exit 1; print n}'
}

stats="${run_dir}/stat/stat.txt"
{
  printf 'library\tdemultiplexed_pairs\ttrimmed_pairs\tfiltered_tlx_rows\n'
  while IFS=$'\t' read -r library result rows; do
    demultiplexed=$(count_pairs extract "${library}") || exit 1
    trimmed=$(count_pairs trim "${library}") || exit 1
    printf '%s\t%s\t%s\t%s\n' "${library}" "${demultiplexed}" "${trimmed}" "${rows}"
  done < <(tail -n +2 "${run_dir}/stat/junction_counts.tsv")
} > "${stats}"
cat "${stats}"
echo "[$(date -Is)] Output summary complete"
