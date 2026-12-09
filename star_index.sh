#!/bin/bash
#SBATCH -J star_index
#SBATCH --cpus-per-task=32
#SBATCH --mem=96G
#SBATCH --array=0
#SBATCH -o /home/liulab/log/%x_%A_%a.log
#SBATCH -e /home/liulab/log/%x_%A_%a.log

if false; then

wd="/data01/home/liulab/genome/hg19"
genome_file="${wd}/hg19.fa"
gtf_file="${wd}/hg19.ncbiRefSeq.gtf"
genome_dir="${wd}/star"

fi

wd="/data01/home/liulab/genome/mm10"
genome_file="${wd}/mm10.fa"
gtf_file="${wd}/mm10.ncbiRefSeq.gtf"
genome_dir="${wd}/star"

mkdir -p $genome_dir

STAR --runThreadN $SLURM_CPUS_PER_TASK \
  --runMode genomeGenerate \
  --genomeDir $genome_dir \
  --genomeFastaFiles $genome_file \
  --sjdbGTFfile $gtf_file \
  --sjdbOverhang 130
