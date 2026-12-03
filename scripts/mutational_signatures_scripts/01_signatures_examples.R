# =============================================================================
# Mutational signatures - Part 1: the 9 example samples 
# Run from: ~/scripts/mutational_signatures_scripts
# =============================================================================

library(MutationalPatterns)
library(BSgenome)
library(ggplot2)

ref_genome <- "BSgenome.Hsapiens.UCSC.hg19"
library(ref_genome, character.only = TRUE)

out_dir <- "output/examples"
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

# -----------------------------------------------------------------------------
# 1. Load the 9 VCFs 
# -----------------------------------------------------------------------------
vcf_files    <- sort(list.files("input", pattern = "^sample_.*\\.vcf$", full.names = TRUE))
sample_names <- sub("\\.vcf$", "", basename(vcf_files))

grl <- read_vcfs_as_granges(vcf_files, sample_names, ref_genome,
                            predefined_dbs_mbs = TRUE)   # only SNVs; warnings can be ignored

# Effect of standardization: 6 types (C/T convention)
type_occ <- mut_type_occurrences(grl, ref_genome)
print(type_occ)
ggsave(file.path(out_dir, "spectrum_6types.pdf"),
       plot_spectrum(type_occ, by = sample_names, CT = TRUE), width = 12, height = 8)

# -----------------------------------------------------------------------------
# 2. 96-channel matrix + profiles 
# -----------------------------------------------------------------------------
mut_mat <- mut_matrix(vcf_list = grl, ref_genome = ref_genome)
write.table(mut_mat, file.path(out_dir, "mut_matrix_96.tsv"), sep = "\t", quote = FALSE)

ggsave(file.path(out_dir, "profiles_96.pdf"),
       plot_96_profile(mut_mat), width = 12, height = 14)

# -----------------------------------------------------------------------------
# 3. Known signatures: COSMIC v3.2 (default), GRCh37 
# -----------------------------------------------------------------------------
signatures <- get_known_signatures(genome = "GRCh37")

# -----------------------------------------------------------------------------
# 4. Fit: default vs strict 
# -----------------------------------------------------------------------------
fit_res    <- fit_to_signatures(mut_mat, signatures)
strict     <- fit_to_signatures_strict(mut_mat, signatures, max_delta = 0.004)
fit_strict <- strict$fit_res

# Contributions as percentages
pct_default <- prop.table(fit_res$contribution, 2) * 100
pct_strict  <- prop.table(fit_strict$contribution, 2) * 100

# Number of signatures with > 10% contribution per sample
n_above10 <- data.frame(
  default = colSums(pct_default > 10),
  strict  = colSums(pct_strict  > 10)
)

# Cosine similarity original vs reconstructed
cos_default <- diag(cos_sim_matrix(mut_mat, fit_res$reconstructed))
cos_strict  <- diag(cos_sim_matrix(mut_mat, fit_strict$reconstructed))

fit_summary <- cbind(n_above10, cos_default = round(cos_default, 3),
                     cos_strict = round(cos_strict, 3))
print(fit_summary)
write.table(fit_summary, file.path(out_dir, "fit_comparison.tsv"), sep = "\t", quote = FALSE)

# Which signatures are > 10% in each sample
for (s in colnames(mut_mat)) {
  cat("\n", s, "\n  default:", names(which(pct_default[, s] > 10)),
      "\n  strict: ", names(which(pct_strict[, s] > 10)), "\n")
}

ggsave(file.path(out_dir, "contribution_strict.pdf"),
       plot_contribution(fit_strict$contribution, coord_flip = TRUE, mode = "relative"),
       width = 10, height = 7)

# sample_02: original vs reconstructed (3rd row = difference)
ggsave(file.path(out_dir, "sample_02_compare_default.pdf"),
       plot_compare_profiles(mut_mat[, "sample_02"], fit_res$reconstructed[, "sample_02"],
                             profile_names = c("Original", "Reconstructed (default)"),
                             condensed = TRUE), width = 12, height = 7)
ggsave(file.path(out_dir, "sample_02_compare_strict.pdf"),
       plot_compare_profiles(mut_mat[, "sample_02"], fit_strict$reconstructed[, "sample_02"],
                             profile_names = c("Original", "Reconstructed (strict)"),
                             condensed = TRUE), width = 12, height = 7)

# -----------------------------------------------------------------------------
# 5. Cosine similarities 
# -----------------------------------------------------------------------------
# A: sample vs sample
cos_samples <- cos_sim_matrix(mut_mat, mut_mat)
ggsave(file.path(out_dir, "cosine_samples.pdf"),
       plot_cosine_heatmap(cos_samples, cluster_rows = TRUE, cluster_cols = TRUE, plot_values = TRUE),
       width = 9, height = 8)

# B: samples vs COSMIC
cos_cosmic <- cos_sim_matrix(mut_mat, signatures)
ggsave(file.path(out_dir, "cosine_vs_cosmic.pdf"),
       plot_cosine_heatmap(cos_cosmic, cluster_rows = TRUE, cluster_cols = TRUE),
       width = 18, height = 6)

# Top 3 most similar COSMIC signatures per sample
for (s in rownames(cos_cosmic)) {
  top <- sort(cos_cosmic[s, ], decreasing = TRUE)[1:3]
  cat(s, ":", paste0(names(top), " (", round(top, 2), ")", collapse = ", "), "\n")
}

save(grl, mut_mat, signatures, fit_res, fit_strict, cos_samples, cos_cosmic,
     file = file.path(out_dir, "examples_results.RData"))
cat("\nDone. Results in", out_dir, "\n")

# Effect of standardization: original REF>ALT vs pyrimidine-standardized type
gr  <- grl[["sample_01"]]
raw <- mutations_from_vcf(gr)   
std <- mut_type(gr)             
print(head(data.frame(original = raw, standardized = std), 10))
print(table(raw))   # 12 possible substitution types
print(table(std))   # collapsed to 6 types