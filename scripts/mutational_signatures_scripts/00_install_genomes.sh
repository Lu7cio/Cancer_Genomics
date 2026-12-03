#!/bin/bash
#SBATCH --job-name=install_genomes
#SBATCH --partition=pibu_el8
#SBATCH --ntasks-per-node=1
#SBATCH --mem=8G
#SBATCH --time=02:00:00
#SBATCH --output=install_genomes_%j.log

module load R/4.3.2-foss-2021a
Rscript -e 'BiocManager::install(c("BSgenome.Hsapiens.UCSC.hg19", "BSgenome.Hsapiens.UCSC.hg38"), ask = FALSE, update = FALSE)'
