#!/bin/bash
#SBATCH -J sortmerna_index
#SBATCH --cpus-per-task=48
#SBATCH --mem=96G
#SBATCH --array=0-3%1
#SBATCH -o /home/liulab/log/%x_%A_%a.log
#SBATCH -e /home/liulab/log/%x_%A_%a.log


wd="/data01/home/liulab/genome"
input_dir="${wd}/rRNA_databases_v4"
output_dir="${wd}/rRNA_databases_v4"

mapfile -t files < <(find "${input_dir}" -maxdepth 1 -type f -name "*.fasta" | sort)
file="${files[$SLURM_ARRAY_TASK_ID]}"
base=$(basename "${file}" .fasta)

source /home/software/anaconda3/etc/profile.d/conda.sh
conda activate sortmerna_env

sortmerna --index 1 --threads $SLURM_CPUS_PER_TASK \
--ref ${file} \
--workdir "${output_dir}/${base}"
