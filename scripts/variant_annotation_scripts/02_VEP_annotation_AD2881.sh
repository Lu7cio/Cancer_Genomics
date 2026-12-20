#!/bin/bash
#SBATCH --job-name=02_VEP_AD2881
#SBATCH --partition=pibu_el8
#SBATCH --nodes=1
#SBATCH --ntasks-per-node=4
#SBATCH --mem=32G
#SBATCH --time=04:00:00
#SBATCH --account=class-407009-ws-2026
#SBATCH --output=/data/users/gmaringarcia/Cancer_Genomics/logs/variant_annotation/VEP_%j.o
#SBATCH --error=/data/users/gmaringarcia/Cancer_Genomics/logs/variant_annotation/VEP_%j.e

# Annotate the PASS variants of AD2881 with Ensembl VEP 116 (course container,
# offline cache) and ClinVar as custom annotation.
#   --everything : SIFT, PolyPhen, gnomAD frequencies, VARIANT_CLASS, BIOTYPE, ...
#   --pick       : one consequence per variant, so every variant is counted
#                  once in the summaries. The transcript is chosen by an
#                  ordered set of criteria (MANE Select, MANE Plus Clinical,
#                  canonical, APPRIS, TSL, biotype, CCDS) and only then by the
#                  rank of the consequence, so the reported consequence is not
#                  necessarily the most severe one across all transcripts.
# Default (non-tab) output: annotations are key=value pairs in the Extra
# column; this format is read by filter_vep (step 03) and the R script (step 04).

# Define directories and input files
BASE_DIR="/data/users/gmaringarcia/Cancer_Genomics"
VEP_DIR="/data/courses/cancergenomics/2026/VEP"
INPUT_VCF="$BASE_DIR/output/variant_annotation/01_PASS/AD2881.PASS.vcf.gz"

# Output definitions
OUT_DIR="$BASE_DIR/output/variant_annotation/02_VEP"
ANNOTATED="$OUT_DIR/AD2881_PASS_annotated.txt"

# Ensure output directory exists
mkdir -p "$OUT_DIR"

# Run VEP
apptainer exec \
  --bind /data \
  --bind "$VEP_DIR/vep_data:/vep_data" \
  "$VEP_DIR/vep.sif" \
  vep \
  --dir /vep_data --cache --offline \
  --assembly GRCh38 \
  --format vcf \
  --input_file "$INPUT_VCF" \
  --output_file "$ANNOTATED" \
  --stats_file "$OUT_DIR/AD2881_PASS_annotated_summary.html" \
  --everything \
  --pick \
  --custom /vep_data/clinvar/clinvar.vcf.gz,ClinVar,vcf,exact,0,CLNSIG,CLNREVSTAT,CLNDN \
  --fork 4 \
  --force_overwrite

echo "Annotated variants: $(grep -vc '^#' "$ANNOTATED")"