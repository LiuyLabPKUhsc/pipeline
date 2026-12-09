#!/bin/bash
#SBATCH --job-name=HTGTS_2-junction
#SBATCH --cpus-per-task=4
#SBATCH --mem=32G
#SBATCH -o /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE}}_2-junction_%j.log
#SBATCH -e /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE}}_2-junction_%j.log
#SBATCH --open-mode=append

set -eo pipefail
source /home/software/anaconda3/etc/profile.d/conda.sh
conda activate /home/software/anaconda3/envs/htgts
set -u

genome_dir="/data01/home/liulab/genome"
export GENOME_DB="${genome_dir}"
export BOWTIE2_INDEXES="${genome_dir}/hg19"
export PATH="${CONDA_PREFIX}/bin:${pipeline_dir}/toolbin:${code_dir}/bin:${code_dir}/R:${PATH}"
hash -r
echo "[$(date -Is)] Job=${SLURM_JOB_ID:-local} Perl=$(command -v perl)"

mkdir "${run_dir}/results"

perl "${code_dir}/bin/TranslocWrapper.pl" \
  "${metadata}" "${run_dir}/trim" "${run_dir}/results" \
  --threads 1 --pipeline-opt "--threads ${SLURM_CPUS_PER_TASK:-4} --no-clean"
mapfile -t libraries < <(awk -F '\t' '
  {sub(/\r$/, "")}
  NR==1 {sub(/^\357\273\277/, ""); for(i=1;i<=NF;i++) col[$i]=i; next}
  $(col["Library"])!="" {name=$(col["Library"]); if ("Sequencing" in col) name=name "_" $(col["Sequencing"]); print name}
' "${metadata}")
(( ${#libraries[@]} > 0 ))
report="${run_dir}/stat/junction_counts.tsv"
printf 'library\tfiltered_result\tdata_rows\n' > "${report}"

for lib in "${libraries[@]}"; do
  mapfile -t files < <(find "${run_dir}/results/${lib}" -type f -name '*_result.tlx')
  [[ ${#files[@]} -eq 1 ]] || { echo "Expected one result TLX for ${lib}" >&2; exit 1; }
  count=$(awk 'NR>1 && NF {n++} END {print n+0}' "${files[0]}")
  (( count > 0 )) || { echo "Empty filtered TLX for ${lib}" >&2; exit 1; }
  intermediate="${run_dir}/intermediate/${lib}"
  mkdir -p -- "${intermediate}"
  shopt -s nullglob
  library_dir="${run_dir}/results/${lib}"
  for sam in "${library_dir}"/{*_R1.sam,*_R2.sam,*_R1_adpt.sam,*_R2_adpt.sam}; do
    bam="${sam%.sam}.bam"
    if [[ -s ${bam} ]] && samtools quickcheck "${bam}"; then
      rm -- "${sam}"
      printf "Removed SAM after BAM validation: %s\n" "${sam}"
    fi
  done
  for file in "${library_dir}"/{*_sequences,*.sam,*.bam,*.tlxl,*_mapq.txt,*_duplicate.txt,*_result_filter.txt}; do
    mv -- "${file}" "${intermediate}/"
  done
  shopt -u nullglob
  printf '%s\t%s\t%s\n' "${lib}" "${files[0]}" "${count}" >> "${report}"
done

echo "[$(date -Is)] Junction analysis complete"
