#!/bin/bash
#SBATCH -J hisat2_index
#SBATCH --cpus-per-task=48
#SBATCH --mem=208G
#SBATCH --array=0
#SBATCH -o /home/liulab/log/%x_%A_%a.log
#SBATCH -e /home/liulab/log/%x_%A_%a.log

if true; then

wd="/data01/home/liulab/genome/hg19"
genome_file="${wd}/hg19.fa"
gtf_file="${wd}/hg19.ncbiRefSeq.gtf"

fi

if false; then
wd="/data01/home/liulab/genome/mm10"
genome_file="${wd}/mm10.fa"
gtf_file="${wd}/mm10.ncbiRefSeq.gtf"
fi

base=$(basename "${genome_file}" .fa)

hisat2_extract_splice_sites.py $gtf_file > "${wd}/${base}.ss"
hisat2_extract_exons.py $gtf_file > "${wd}/${base}.exon"

hisat2-build -p $SLURM_CPUS_PER_TASK \
  --ss "${wd}/${base}.ss" \
  --exon "${wd}/${base}.exon" \
  $genome_file \
  ${wd}/${base}_hisat2