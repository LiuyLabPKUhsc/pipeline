#!/bin/bash
#SBATCH --job-name=HTGTS_1-preprocess
#SBATCH --cpus-per-task=1
#SBATCH --mem=8G
#SBATCH -o /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE}}_1-preprocess_%j.log
#SBATCH -e /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE}}_1-preprocess_%j.log
#SBATCH --open-mode=append

set -eo pipefail
source /home/software/anaconda3/etc/profile.d/conda.sh
conda activate /home/software/anaconda3/envs/htgts
set -u

export GENOME_DB="/data01/home/liulab/genome"
export BOWTIE2_INDEXES="${GENOME_DB}/hg19"
export seqprep_bin="${CONDA_PREFIX}/bin/SeqPrep"
export PATH="${pipeline_dir}/tools:${CONDA_PREFIX}/bin:${pipeline_dir}/toolbin:${code_dir}/bin:${code_dir}/R:${PATH}"

hash -r
echo "[$(date -Is)] Job=${SLURM_JOB_ID:-local} Perl=$(command -v perl)"

mkdir -- "${run_dir}/extract" "${run_dir}/trim"
mkdir -p -- "${run_dir}/intermediate/preprocess"
stats="${run_dir}/stat/preprocess_stats.txt"
printf 'I7\tExpt\tExtract\tTrim\n' > "${stats}"

for index in "${!groups[@]}"; do
  group="${groups[index]}"
  work_dir="${run_dir}/intermediate/preprocess/${group}"
  mkdir -- "${work_dir}"

  perl "${code_dir}/bin/TranslocPreprocess.pl" \
    <(awk -F '\t' -v group="${group}" '
      { sub(/\r$/, "") }
      NR == 1 {
        sub(/^\357\273\277/, "")
        for (i = 1; i <= NF; i++) if ($i == "I7") column = i
        print
        next
      }
      NF && (!column || $column == group)
    ' "${metadata}") "${work_dir}" \
    --read1 "${reads1[index]}" --read2 "${reads2[index]}" \
    --threads 1 --skip-clean --log-dir "${log_dir}" \
    --bc-len 4 --bc-mismatch 0 --bc-min-dist 1 \
    --for-adapter AGATCGGAAGAGCACACGT \
    --rev-adapter AGATCGGAAGAGCGTCGTGT

  for mate in R1 R2; do
    unmatched="unmatched_${mate}.fq.gz"
    target="${unmatched}"
    if (( ${#groups[@]} > 1 )); then
      target="unmatched_${group}_${mate}.fq.gz"
    fi
    mv -- "${work_dir}/extract/${unmatched}" "${run_dir}/extract/${target}"
  done

  shopt -s nullglob
  for stage in extract trim; do
    for file in "${work_dir}/${stage}/"*.fq.gz; do
      target="${run_dir}/${stage}/${file##*/}"
      [[ ! -e ${target} ]] || { echo "Duplicate output path: ${target}" >&2; exit 1; }
      mv -- "${file}" "${target}"
    done
  done
  shopt -u nullglob

  awk -v group="${group}" 'NR > 1 && NF {print group "\t" $0}' \
    "${work_dir}/preprocess_stats.txt" >> "${stats}"
done

mapfile -t libraries < <(awk -F '\t' '
  {sub(/\r$/, "")}
  NR==1 {sub(/^\357\273\277/, ""); for(i=1;i<=NF;i++) col[$i]=i; next}
  $(col["Library"])!="" {name=$(col["Library"]); if ("Sequencing" in col) name=name "_" $(col["Sequencing"]); print name}
' "${metadata}")

for lib in "${libraries[@]}"; do
  for mate in R1 R2; do
    file="${run_dir}/trim/${lib}_${mate}.fq.gz"
    gzip -cd -- "${file}" | awk 'END {exit !(NR>=4 && NR%4==0)}' ||
      { echo "Invalid or empty FASTQ: ${file}" >&2; exit 1; }
  done
done

echo "[$(date -Is)] Preprocessing complete"
