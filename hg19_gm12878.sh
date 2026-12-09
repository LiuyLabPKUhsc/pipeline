#!/bin/bash
#SBATCH -J hg19_gm12878
#SBATCH --cpus-per-task=8
#SBATCH --mem=16G
#SBATCH --array=0
#SBATCH -o /home/liulab/log/%x_%A_%a.log
#SBATCH -e /home/liulab/log/%x_%A_%a.log

wd="/home/liulab/genome"
input_dir="${wd}/hg19"
output_dir="${wd}/hg19_gm12878"

REF="${input_dir}/hg19.fa"
VCF="${output_dir}/NA12878.vcf.gz"

bcftools view -g het $VCF -Oz -o "${output_dir}/GM12878_het.vcf.gz"
tabix -p vcf "${output_dir}/GM12878_het.vcf.gz"

bcftools query -f '%CHROM\t%POS0\t%POS\t%REF,%ALT\n' "${output_dir}/GM12878_het.vcf.gz" \
  > "${output_dir}/GM12878_het.bed"

bedtools maskfasta \
  -fi $REF \
  -bed "${output_dir}/GM12878_het.bed" \
  -fo "${output_dir}/hg19.masked.fa"

source /home/software/anaconda3/etc/profile.d/conda.sh
conda activate common_pipeline

bwa index "${output_dir}/hg19.masked.fa"
