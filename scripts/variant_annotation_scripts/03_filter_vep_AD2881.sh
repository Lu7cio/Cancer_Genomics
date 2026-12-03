#!/bin/bash
#SBATCH --job-name=03_filter_vep_AD2881
#SBATCH --partition=pibu_el8
#SBATCH --nodes=1
#SBATCH --ntasks-per-node=1
#SBATCH --mem=8G
#SBATCH --time=00:30:00
#SBATCH --account=class-407009-ws-2026
#SBATCH --output=/data/users/gmaringarcia/Cancer_Genomics/logs/variant_annotation/filter_vep_%j.o
#SBATCH --error=/data/users/gmaringarcia/Cancer_Genomics/logs/variant_annotation/filter_vep_%j.e

# Reduce the annotated variants to candidates with the filter recommended in
# the course. A variant is kept if at least one is true:
#   - predicted impact on the protein is HIGH or MODERATE
#   - SIFT predicts deleterious or PolyPhen predicts probably damaging
#   - ClinVar classifies the variant as pathogenic

# Define directories and input files
BASE_DIR="/data/users/gmaringarcia/Cancer_Genomics"
VEP_DIR="/data/courses/cancergenomics/2026/VEP"
ANNOTATED="$BASE_DIR/output/variant_annotation/02_VEP/AD2881_PASS_annotated.txt"

# Output definitions
OUT_DIR="$BASE_DIR/output/variant_annotation/03_filter_vep"
FILTERED="$OUT_DIR/AD2881_PASS_annotated_filtered.txt"

# Ensure output directory exists
mkdir -p "$OUT_DIR"

# Run filter_vep (part of the VEP container, no cache needed)
apptainer exec \
  --bind /data \
  "$VEP_DIR/vep.sif" \
  filter_vep \
  -i "$ANNOTATED" \
  -o "$FILTERED" \
  --filter "(IMPACT is HIGH or IMPACT is MODERATE) or (SIFT match deleterious or PolyPhen match probably_damaging) or (ClinVar_CLNSIG match pathogenic)" \
  --force_overwrite

# Course list of known cancer genes, used in step 04
cp "$VEP_DIR/cancerGeneList.txt" "$OUT_DIR/"

echo "Variants before filtering: $(grep -vc '^#' "$ANNOTATED")"
echo "Variants after filtering:  $(grep -vc '^#' "$FILTERED")"
