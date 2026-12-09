#!/bin/bash
#SBATCH -J sc_Picard
#SBATCH --cpus-per-task=30
#SBATCH --mem=64G
#SBATCH --array=0-{{ARRAY}}
#SBATCH -o /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE_LOG}}_next_%a.log
#SBATCH -e /data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}/log/{{SAMPLE_LOG}}_next_%a.log
#SBATCH --open-mode=append

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) START: $(date) ==="
echo -e "============================================\n"

# ==================== #

wd="/data01/home/users/{{USER}}/Analysis/{{BATCH}}-{{SAMPLE}}"
input_dir="${wd}/filter"
output_dir="${wd}/rmdup"
temp_dir="${wd}/temp"
gp={{BATCH}}
libtype={{TYPE}}

mkdir -p "${output_dir}"
mkdir -p "${temp_dir}"

i7={{I7}}
if [[ -n $i7 ]]; then
  barcode_dir="/data01/home/liulab/barcode/{{BATCH}}/${i7}"
  summary_file="${barcode_dir}/cb_{{SAMPLE_RAW}}.txt"
  
  declare -a bases
  bases=($(awk '{print $1}' "${summary_file}"))
  base=${bases[$SLURM_ARRAY_TASK_ID]}
  file="${input_dir}/${base}_CB_TB.bam"
else
  mapfile -t files < <(find "${input_dir}" -maxdepth 1 -type f -name "*_CB_TB.bam" | sort)
  file="${files[$SLURM_ARRAY_TASK_ID]}"
  base=$(basename "${file}" _CB_TB.bam)
fi

source /home/software/anaconda3/etc/profile.d/conda.sh

### picard

conda activate picard_env

# add header

java -Djava.io.tmpdir=$temp_dir -Xmx30g -Xmx30g -jar /home/software/anaconda3/envs/picard_env/share/picard-3.4.0-0/picard.jar \
AddOrReplaceReadGroups \
	-INPUT "${file}" \
	-OUTPUT "${output_dir}/${base}_head.bam" \
	-RGID "$SLURM_ARRAY_TASK_ID" \
	-RGLB CUTTAG \
	-RGPL MGI \
	-RGPU "${gp}" \
	-RGSM "${base}"

# rmdu

if [[ $libtype == "mo" ]]; then
# mo
  java -Djava.io.tmpdir=$temp_dir -Xms30g -Xmx30g -XX:ParallelGCThreads=$SLURM_CPUS_PER_TASK -jar /home/software/anaconda3/envs/picard_env/share/picard-3.4.0-0/picard.jar \
  MarkDuplicates \
  	-INPUT "${output_dir}/${base}_head.bam" \
  	-OUTPUT "${output_dir}/${base}_rmdup.bam" \
  	-M "${output_dir}/${base}_rmdup_metrics.txt" \
    --BARCODE_TAG BC \
  	-REMOVE_DUPLICATES true \
  	-READ_NAME_REGEX null
else
# repli
  java -Djava.io.tmpdir=$temp_dir -Xms30g -Xmx30g -XX:ParallelGCThreads=$SLURM_CPUS_PER_TASK -jar /home/software/anaconda3/envs/picard_env/share/picard-3.4.0-0/picard.jar \
  MarkDuplicates \
  	-INPUT "${output_dir}/${base}_head.bam" \
  	-OUTPUT "${output_dir}/${base}_rmdup.bam" \
  	-M "${output_dir}/${base}_rmdup_metrics.txt" \
    --BARCODE_TAG CB \
  	-REMOVE_DUPLICATES true \
  	-READ_NAME_REGEX null
fi

rm "${output_dir}/${base}_head.bam"

# ==================== #

echo -e "\n============================================"
echo -e "=== Job $SLURM_JOB_NAME ($SLURM_JOB_ID) END: $(date) ==="
echo -e "============================================\n"
