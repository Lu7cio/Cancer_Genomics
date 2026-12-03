# =============================================================================
# Mutational signatures - Part 2: head and neck cancer AD2881 (slides 9-11)
# =============================================================================

library(MutationalPatterns)
library(BSgenome)
library(ggplot2)

ref_genome <- "BSgenome.Hsapiens.UCSC.hg38"
library(ref_genome, character.only = TRUE)

vcf_file <- "/data/courses/cancergenomics/2026/VEP/input/Panagiotis_Chouvardas_2026/AD2881.PASS.vcf.gz"
out_dir  <- "output/AD2881"
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

# 1. Load VCF - hg38, SNVs only
grl <- read_vcfs_as_granges(vcf_file, "AD2881", ref_genome,
                            predefined_dbs_mbs = TRUE)
cat("Number of SNVs loaded:", length(grl[["AD2881"]]), "\n")

type_occ <- mut_type_occurrences(grl, ref_genome)
print(type_occ)

# 2. 96-channel matrix + profile 
mut_mat <- mut_matrix(vcf_list = grl, ref_genome = ref_genome)
write.table(mut_mat, file.path(out_dir, "AD2881_mut_matrix_96.tsv"), sep = "\t", quote = FALSE)

ggsave(file.path(out_dir, "AD2881_profile_96.pdf"),
       plot_96_profile(mut_mat), width = 12, height = 4)

# Compare with the 9 example samples
ex_file <- "output/examples/examples_results.RData"
if (file.exists(ex_file)) {
  ex <- new.env(); load(ex_file, envir = ex)
  cat("\nCosine similarity AD2881 vs the 9 example samples:\n")
  print(round(cos_sim_matrix(mut_mat, ex$mut_mat), 2))
  cat("\nSNVs per example sample (for comparison):\n")
  print(colSums(ex$mut_mat))
}

# 3. Known signatures: COSMIC v3.2, GRCh38 
signatures <- get_known_signatures(genome = "GRCh38")

# 4. Fit: default vs strict 
fit_res    <- fit_to_signatures(mut_mat, signatures)
strict     <- fit_to_signatures_strict(mut_mat, signatures, max_delta = 0.004)
fit_strict <- strict$fit_res

pct_default <- prop.table(fit_res$contribution, 2) * 100
pct_strict  <- prop.table(fit_strict$contribution, 2) * 100

fit_summary <- data.frame(
  n_above10 = c(sum(pct_default > 10), sum(pct_strict > 10)),
  cosine    = round(c(cos_sim(mut_mat[, 1], fit_res$reconstructed[, 1]),
                      cos_sim(mut_mat[, 1], fit_strict$reconstructed[, 1])), 3),
  row.names = c("default", "strict")
)
print(fit_summary)
write.table(fit_summary, file.path(out_dir, "AD2881_fit_comparison.tsv"), sep = "\t", quote = FALSE)

cat("\nSignatures > 10% (default):\n")
print(round(sort(pct_default[pct_default[, 1] > 10, 1], decreasing = TRUE), 1))
cat("\nSignatures > 0% (strict):\n")
print(round(sort(pct_strict[pct_strict[, 1] > 0, 1], decreasing = TRUE), 1))

ggsave(file.path(out_dir, "AD2881_compare_default.pdf"),
       plot_compare_profiles(mut_mat[, 1], fit_res$reconstructed[, 1],
                             profile_names = c("Original", "Reconstructed (default)"),
                             condensed = TRUE), width = 12, height = 7)
ggsave(file.path(out_dir, "AD2881_compare_strict.pdf"),
       plot_compare_profiles(mut_mat[, 1], fit_strict$reconstructed[, 1],
                             profile_names = c("Original", "Reconstructed (strict)"),
                             condensed = TRUE), width = 12, height = 7)

# 5. Profiles of the top two strict signatures 
rownames(signatures) <- rownames(mut_mat)

top2 <- names(sort(fit_strict$contribution[, 1], decreasing = TRUE))[1:2]
cat("\nTop two strict signatures:", top2, "\n")
cat("Cosine similarity between them:",
    round(cos_sim(signatures[, top2[1]], signatures[, top2[2]]), 3), "\n")

ggsave(file.path(out_dir, "AD2881_top2_signatures.pdf"),
       plot_compare_profiles(signatures[, top2[1]], signatures[, top2[2]],
                             profile_names = top2, condensed = TRUE),
       width = 12, height = 7)

# 6. Stability of the fit: bootstrapping 
set.seed(42)
contri_boots <- fit_to_signatures_bootstrapped(mut_mat, signatures,
                                               n_boots = 100, method = "strict")

boot_summary <- data.frame(
  selected_pct = round(colMeans(contri_boots > 0) * 100, 1),
  mean_contrib = round(colMeans(contri_boots), 1)
)
boot_summary <- boot_summary[order(-boot_summary$selected_pct), ]
print(boot_summary)
write.table(boot_summary, file.path(out_dir, "AD2881_bootstrap_summary.tsv"), sep = "\t", quote = FALSE)

ggsave(file.path(out_dir, "AD2881_bootstrap_contribution.pdf"),
       plot_bootstrapped_contribution(contri_boots), width = 10, height = 6)
ggsave(file.path(out_dir, "AD2881_bootstrap_correlation.pdf"),
       plot_correlation_bootstrap(contri_boots), width = 8, height = 7)

save(grl, mut_mat, signatures, fit_res, fit_strict, contri_boots,
     file = file.path(out_dir, "AD2881_results.RData"))
cat("\nDone. Results in", out_dir, "\n")
