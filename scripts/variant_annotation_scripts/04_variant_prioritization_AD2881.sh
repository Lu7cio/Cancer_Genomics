#!/bin/bash
#SBATCH --job-name=04_prioritization_AD2881
#SBATCH --partition=pibu_el8
#SBATCH --nodes=1
#SBATCH --ntasks-per-node=1
#SBATCH --mem=8G
#SBATCH --time=00:30:00
#SBATCH --account=class-407009-ws-2026
#SBATCH --output=/data/users/gmaringarcia/Cancer_Genomics/logs/variant_annotation/prioritization_%j.o
#SBATCH --error=/data/users/gmaringarcia/Cancer_Genomics/logs/variant_annotation/prioritization_%j.e

# Summary plots, comparison with known cancer genes and candidate ranking
# for AD2881 (runs 04_variant_prioritization_AD2881.R).

# Define directories and input files
BASE_DIR="/data/users/gmaringarcia/Cancer_Genomics"
SCRIPT_DIR="$BASE_DIR/scripts/variant_annotation_scripts"
IN_DIR="$BASE_DIR/output/variant_annotation"

# Output definitions
OUT_DIR="$IN_DIR/04_prioritization"

# Ensure output directory exists
mkdir -p "$OUT_DIR"

module load R/4.3.2-foss-2021a

# data.table is needed by the R script; install it in the user library if missing
Rscript -e 'if (!requireNamespace("data.table", quietly = TRUE)) {
  lib <- Sys.getenv("R_LIBS_USER"); dir.create(lib, recursive = TRUE, showWarnings = FALSE)
  install.packages("data.table", lib = lib, repos = "https://cloud.r-project.org") }'

Rscript "$SCRIPT_DIR/04_variant_prioritization_AD2881.R" \
  "$IN_DIR/02_VEP/AD2881_PASS_annotated.txt" \
  "$IN_DIR/03_filter_vep/AD2881_PASS_annotated_filtered.txt" \
  "$IN_DIR/03_filter_vep/cancerGeneList.txt" \
  "$OUT_DIR"
