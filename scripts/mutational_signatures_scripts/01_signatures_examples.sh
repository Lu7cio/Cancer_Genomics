#!/bin/bash
#SBATCH --job-name=sig_examples
#SBATCH --partition=pibu_el8
#SBATCH --ntasks-per-node=2
#SBATCH --mem=16G
#SBATCH --time=01:00:00
#SBATCH --output=sig_examples_%j.log

module load R/4.3.2-foss-2021a
Rscript 01_signatures_examples.R
