#!/bin/bash
#SBATCH -J barcode_mapping
#SBATCH --cpus-per-task=16
#SBATCH --mem=32G
#SBATCH --array=0
#SBATCH -o /home/users/xiezj/Analysis/Liu030-SQ007/log/%x_%A_%a.log
#SBATCH -e /home/users/xiezj/Analysis/Liu030-SQ007/log/%x_%A_%a.log

wd="/home/users/xiezj/Analysis/Liu030-SQ007"
input_dir="${wd}/ArchR"
output_dir="${wd}/ArchR"
storage_dir="/home/liulab/storage"
tb_file="${wd}/tb.txt"

mapfile -t files < <(find "${input_dir}" -maxdepth 1 -type f -name "*_r_barcodes_a.txt" | sort)
file="${files[$SLURM_ARRAY_TASK_ID]}"
base=$(basename "${file}" _barcodes_a.txt)

#barcode

t7_range=1,8

get_barcodes() {
    local file=$1
    local ranges=$2
    local sed_cmd=""
    
    IFS=';' read -ra parts <<< "$ranges"
    for r in "${parts[@]}"; do
        sed_cmd+="${r}p;"
    done
    
    sed -n "$sed_cmd" "$file"
}

barcodes=($(get_barcodes "${storage_dir}/T7.txt" "$t7_range"))
n=$(( ${#barcodes[@]} / 2 ))

awk -v n="$n" -v barcodes="${barcodes[*]}" '
BEGIN {
  split(barcodes, arr, " ")
}
{
  orig=$1
  seq=$1
  tail=substr(seq, length(seq)-5, 6)
  new=tail

  for (i=n+1; i<=2*n; i++) {
    if (tail == arr[i]) {
      new = arr[i-n]
      sub(tail "$", new, seq)
      break
    }
  }
  print seq "\t" orig
}' "$file" \
> "${output_dir}/${base}_barcodes_a_renamed.txt"

awk 'NR==FNR { keep[$1]; next } 
  ($1 in keep) { print $0 }' \
"${output_dir}/${base/_r/_t}_barcodes_a.txt" \
"${output_dir}/${base}_barcodes_a_renamed.txt" \
> "${output_dir}/${base/_r}_barcodes_intersect.txt"

awk '{print $1}' "${output_dir}/${base/_r}_barcodes_intersect.txt" \
  > "${output_dir}/${base/_r/_t}_barcodes_a_intersect.txt"

awk '{print $2}' "${output_dir}/${base/_r}_barcodes_intersect.txt" \
  > "${output_dir}/${base}_barcodes_a_intersect.txt"
  
grep -Fvx -f "${output_dir}/${base/_r/_t}_barcodes_a_intersect.txt" "${output_dir}/${base/_r/_t}_barcodes_a.txt" \
  > "${output_dir}/${base/_r/_t}_barcodes_a_complement.txt"

grep -Fvx -f "${output_dir}/${base}_barcodes_a_intersect.txt" "${output_dir}/${base}_barcodes_a.txt" \
  > "${output_dir}/${base}_barcodes_a_complement.txt"