#!/bin/bash
#SBATCH --job-name=01_PASS_filter_AD2881
#SBATCH --partition=pibu_el8
#SBATCH --nodes=1
#SBATCH --ntasks-per-node=1
#SBATCH --mem=4G
#SBATCH --time=00:30:00
#SBATCH --account=class-407009-ws-2026
#SBATCH --output=/data/users/gmaringarcia/Cancer_Genomics/logs/variant_annotation/PASS_filter_%j.o
#SBATCH --error=/data/users/gmaringarcia/Cancer_Genomics/logs/variant_annotation/PASS_filter_%j.e

# Keep only FILTER == PASS variants of the head and neck tumor AD2881
# (whole-genome sequencing, GATK best practices, hg38) and count them.

# Define directories and input files
BASE_DIR="/data/users/gmaringarcia/Cancer_Genomics"
INPUT_VCF="/data/courses/cancergenomics/2026/VEP/input/Panagiotis_Chouvardas_2026/AD2881.PASS.vcf.gz"

# Container
BCFTOOLS_SIF="$BASE_DIR/containers/bcftools.img"

# Output definitions
OUT_DIR="$BASE_DIR/output/variant_annotation/01_PASS"
PASS_VCF="$OUT_DIR/AD2881.PASS.vcf.gz"
COUNTS="$OUT_DIR/AD2881_variant_counts.tsv"

# Ensure output directories exist
mkdir -p "$OUT_DIR" "$BASE_DIR/logs/variant_annotation"

BCFTOOLS="apptainer exec --bind /data $BCFTOOLS_SIF bcftools"

# Step 1: Extract PASS variants and index
$BCFTOOLS view -f PASS "$INPUT_VCF" -Oz -o "$PASS_VCF"
$BCFTOOLS index --tbi "$PASS_VCF"

# Step 2: Counts before / after filtering, SNVs vs indels, per chromosome
{
  echo -e "category\tcount"
  echo -e "total_input\t$($BCFTOOLS view -H "$INPUT_VCF" | wc -l)"
  echo -e "PASS\t$($BCFTOOLS view -H "$PASS_VCF" | wc -l)"
  echo -e "PASS_SNV\t$($BCFTOOLS view -H -v snps "$PASS_VCF" | wc -l)"
  echo -e "PASS_indel\t$($BCFTOOLS view -H -v indels "$PASS_VCF" | wc -l)"
  $BCFTOOLS view -H "$PASS_VCF" | cut -f1 | sort -V | uniq -c | awk '{print "PASS_"$2"\t"$1}'
} > "$COUNTS"

cat "$COUNTS"
