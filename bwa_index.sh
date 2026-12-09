#!/bin/bash
#SBATCH -J bwa_index
#SBATCH --cpus-per-task=4
#SBATCH --mem=32G
#SBATCH --array=0
#SBATCH -o /home/liulab/log/%x_%A_%a.log
#SBATCH -e /home/liulab/log/%x_%A_%a.log


wd="/data01/home/liulab/genome/hg19_mm10_susScr11" # hm_rDNA hg19_mm10_susScr11
genome_file="${wd}/hg19_mm10_susScr11.fa"

source /home/software/anaconda3/etc/profile.d/conda.sh
conda activate common_pipeline

bwa index "${genome_file}"
