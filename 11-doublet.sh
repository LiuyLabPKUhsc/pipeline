#!/bin/bash
#SBATCH -J R_doublet_ArchR
#SBATCH --cpus-per-task=16
#SBATCH --mem=48G
#SBATCH --array=0-{{ARRAY}}
#SBATCH -o /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE_LOG}}_R_%a.log
#SBATCH -e /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE_LOG}}_R_%a.log
#SBATCH --open-mode=append

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) START: $(date) ==="
echo -e "============================================\n"

# ==================== #

wd="/data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}"
input_dir="${wd}/text"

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
    file="${input_dir}/${base}_sort.tsv.gz"
  else
    mapfile -t files < <(find "${input_dir}" -maxdepth 1 -type f -name "*_sort.tsv.gz" | sort)
    file="${files[$SLURM_ARRAY_TASK_ID]}"
    base=$(basename "${file}" _sort.tsv.gz)
  fi
else
# repli
  if [[ -n $i7 ]]; then
    barcode_dir="/data01/home/liulab/barcode/{{BATCH}}/${i7}"
    summary_file="${barcode_dir}/cb_{{SAMPLE_RAW}}.txt"
    
    declare -a bases
    bases=($(awk '{print $1}' "${summary_file}"))
    base=${bases[$SLURM_ARRAY_TASK_ID]}
    file="${input_dir}/${base}_sort.tsv.gz"
  else
    mapfile -t files < <(find "${input_dir}" -maxdepth 1 -type f -name "*_sort.tsv.gz" | sort)
    file="${files[$SLURM_ARRAY_TASK_ID]}"
    base=$(basename "${file}" _sort.tsv.gz)
  fi
fi



source /home/software/anaconda3/etc/profile.d/conda.sh
conda activate r4

dir="/data01/home/liulab/script/singlecell_pipeline/Rscript"
genome={{GENOME}}

Rscript "${dir}/db_ArchR.R" "${wd}" "${base}" "${genome}" "{{ARCHR_GROUP}}"

# ==================== #

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) END: $(date) ==="
echo -e "============================================\n"
