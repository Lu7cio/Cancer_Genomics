#!/usr/bin/env Rscript
# -----------------------------------------------------------------------------
# Variant prioritization of the head and neck (tongue) tumor AD2881
#
# Input : VEP default output (annotations as key=value pairs in the Extra column)
#         - all PASS variants          (step 02)
#         - variants kept by filter_vep (step 03)
#         - course list of known cancer genes (cancerGeneList.txt)
# Output: summary tables, plots, and a ranked candidate table used to choose
#         the top 3 variants
#
# Usage : Rscript 04_variant_prioritization_AD2881.R <annotated.txt> \
#                 <filtered.txt> <cancerGeneList.txt> <outdir>
# -----------------------------------------------------------------------------

suppressPackageStartupMessages({
  library(data.table)
  library(ggplot2)
})

args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 4) {
  stop("Usage: Rscript 04_variant_prioritization_AD2881.R <annotated.txt> <filtered.txt> <cancerGeneList.txt> <outdir>")
}
annotated_file <- args[1]
filtered_file  <- args[2]
cancer_file    <- args[3]
outdir         <- args[4]
plotdir        <- file.path(outdir, "plots")
dir.create(plotdir, recursive = TRUE, showWarnings = FALSE)

# Approximate size of the sequenced genome in Mb (WGS, GRCh38 without N gaps)
GENOME_MB <- 2900

# Keys extracted from the Extra column
EXTRA_KEYS <- c("IMPACT", "SYMBOL", "VARIANT_CLASS", "BIOTYPE", "CANONICAL",
                "EXON", "INTRON", "HGVSc", "HGVSp", "SIFT", "PolyPhen",
                "gnomADe_AF", "gnomADg_AF", "ClinVar_CLNSIG", "ClinVar_CLNDN",
                "ClinVar_CLNREVSTAT")

# ---- reading and parsing ----------------------------------------------------

read_vep <- function(file) {
  lines  <- readLines(file)
  lines  <- lines[!startsWith(lines, "##")]
  header <- sub("^#", "", lines[1])
  dt <- fread(text = c(header, lines[-1]), sep = "\t", header = TRUE,
              quote = "", colClasses = "character", na.strings = NULL)
  parse_extra(dt)
}

# Split "KEY=value;KEY=value" into one column per key in EXTRA_KEYS
parse_extra <- function(dt) {
  pairs <- strsplit(dt$Extra, ";", fixed = TRUE)
  for (key in EXTRA_KEYS) {
    prefix <- paste0(key, "=")
    set(dt, j = key, value = vapply(pairs, function(p) {
      hit <- p[startsWith(p, prefix)]
      if (length(hit) == 0) NA_character_ else substring(hit[1], nchar(prefix) + 1)
    }, character(1)))
  }
  dt[, CHROM := sub(":.*", "", Location)]
  # first term = most severe consequence of the picked transcript
  dt[, MAIN_CONSEQUENCE := sub(",.*", "", Consequence)]
  # SIFT / PolyPhen come as "class(score)"
  dt[, SIFT_class     := sub("\\(.*", "", SIFT)]
  dt[, SIFT_score     := as.numeric(sub(".*\\((.*)\\)", "\\1", SIFT))]
  dt[, PolyPhen_class := sub("\\(.*", "", PolyPhen)]
  dt[, PolyPhen_score := as.numeric(sub(".*\\((.*)\\)", "\\1", PolyPhen))]
  # population frequency: highest of gnomAD exomes / genomes
  dt[, gnomADe_AF := suppressWarnings(as.numeric(gnomADe_AF))]
  dt[, gnomADg_AF := suppressWarnings(as.numeric(gnomADg_AF))]
  dt[, POP_AF := pmax(gnomADe_AF, gnomADg_AF, na.rm = TRUE)]
  dt[, POP_AF_BIN := cut(POP_AF, breaks = c(-Inf, 0.001, 0.01, 0.05, Inf),
                         labels = c("< 0.1%", "0.1-1%", "1-5%", ">= 5%"),
                         right = FALSE)]
  dt[, POP_AF_BIN := factor(ifelse(is.na(POP_AF), "not in gnomAD",
                                   as.character(POP_AF_BIN)),
                            levels = c("not in gnomAD", "< 0.1%", "0.1-1%",
                                       "1-5%", ">= 5%"))]
  dt[, CLINVAR := simplify_clinvar(ClinVar_CLNSIG)]
  dt[, IMPACT := factor(IMPACT, levels = c("HIGH", "MODERATE", "LOW", "MODIFIER"))]
  dt[, CHROM := factor(CHROM, levels = chrom_order(unique(CHROM)))]
  dt[]
}

simplify_clinvar <- function(x) {
  x <- tolower(x)
  out <- rep("not in ClinVar", length(x))
  out[!is.na(x)] <- "other"
  out[grepl("benign", x)] <- "benign / likely benign"
  out[grepl("uncertain", x)] <- "uncertain significance"
  out[grepl("pathogenic", x) & !grepl("conflicting", x)] <- "pathogenic / likely pathogenic"
  out[grepl("conflicting", x)] <- "conflicting"
  factor(out, levels = c("pathogenic / likely pathogenic", "conflicting",
                         "uncertain significance", "benign / likely benign",
                         "other", "not in ClinVar"))
}

chrom_order <- function(chroms) {
  base <- sub("^chr", "", chroms)
  key  <- suppressWarnings(as.numeric(base))
  key[base == "X"] <- 23; key[base == "Y"] <- 24; key[base %in% c("M", "MT")] <- 25
  key[is.na(key)] <- 26
  chroms[order(key, chroms)]
}

read_cancer_genes <- function(file) {
  cg <- fread(file, sep = "\t", header = TRUE, quote = "", colClasses = "character")
  sym_col <- grep("hugo|symbol|gene", names(cg), ignore.case = TRUE, value = TRUE)[1]
  if (is.na(sym_col)) sym_col <- names(cg)[1]
  onc_col <- grep("oncogene", names(cg), ignore.case = TRUE, value = TRUE)[1]
  tsg_col <- grep("suppressor", names(cg), ignore.case = TRUE, value = TRUE)[1]
  res <- data.table(SYMBOL = cg[[sym_col]])
# OncoKB cancer gene list: one "Gene Type" column (ONCOGENE, TSG, ...)
  type_col <- grep("^gene type$", names(cg), ignore.case = TRUE, value = TRUE)[1]
  if (!is.na(type_col)) {
    res[, CANCER_GENE_ROLE := cg[[type_col]]]
    return(unique(res, by = "SYMBOL"))
  }
  role <- rep("", nrow(cg))
  if (!is.na(onc_col)) role <- ifelse(tolower(cg[[onc_col]]) %in% c("yes", "true", "1"), "oncogene", role)
  if (!is.na(tsg_col)) role <- ifelse(tolower(cg[[tsg_col]]) %in% c("yes", "true", "1"),
                                      ifelse(role == "", "TSG", paste(role, "TSG", sep = "/")), role)
  res[, CANCER_GENE_ROLE := role]
  unique(res, by = "SYMBOL")
}

# ---- plotting helpers -------------------------------------------------------

save_plot <- function(p, name, width = 8, height = 5) {
  ggsave(file.path(plotdir, paste0(name, ".pdf")), p, width = width, height = height)
  ggsave(file.path(plotdir, paste0(name, ".png")), p, width = width, height = height, dpi = 150)
}

bar_count <- function(dt, col, title, fill = NULL) {
  d <- dt[, .N, by = c(col, fill)]
  if (is.null(fill)) {
    ord <- d[order(N), get(col)]
    d[, (col) := factor(get(col), levels = unique(ord))]
    p <- ggplot(d, aes(x = .data[[col]], y = N)) + geom_col(fill = "grey40") +
      geom_text(aes(label = N), hjust = -0.15, size = 3)
  } else {
    tot <- d[, .(T = sum(N)), by = col][order(T)]
    d[, (col) := factor(get(col), levels = unique(tot[[col]]))]
    p <- ggplot(d, aes(x = .data[[col]], y = N, fill = .data[[fill]])) + geom_col()
  }
  p + coord_flip() + labs(title = title, x = NULL, y = "Number of variants") +
    scale_y_continuous(expand = expansion(mult = c(0, 0.12))) + theme_bw()
}

summary_plots <- function(dt, tag, label) {
  save_plot(bar_count(dt, "VARIANT_CLASS", paste0("Variant classes (", label, ")")),
            paste0(tag, "_01_variant_class"))
  save_plot(bar_count(dt, "MAIN_CONSEQUENCE", paste0("Consequences (", label, ")")),
            paste0(tag, "_02_consequence"), height = 6)
  save_plot(bar_count(dt, "MAIN_CONSEQUENCE", paste0("Consequence by variant class (", label, ")"),
                      fill = "VARIANT_CLASS"), paste0(tag, "_03_consequence_by_class"), height = 6)
  p <- ggplot(dt[, .N, by = .(CHROM, IMPACT)], aes(CHROM, N, fill = IMPACT)) + geom_col() +
    labs(title = paste0("Variants per chromosome by impact (", label, ")"), x = NULL,
         y = "Number of variants") + theme_bw() +
    theme(axis.text.x = element_text(angle = 90, vjust = 0.5))
  save_plot(p, paste0(tag, "_04_chromosome_by_impact"), width = 10)
  p <- ggplot(dt[, .N, by = .(IMPACT, POP_AF_BIN)], aes(IMPACT, N, fill = POP_AF_BIN)) +
    geom_col(position = "fill") +
    labs(title = paste0("gnomAD population frequency by impact (", label, ")"),
         x = "VEP impact", y = "Fraction of variants", fill = "gnomAD AF") + theme_bw()
  save_plot(p, paste0(tag, "_05_impact_vs_population_frequency"))
  save_plot(bar_count(dt, "CLINVAR", paste0("ClinVar interpretation (", label, ")")),
            paste0(tag, "_06_clinvar"))
  save_plot(bar_count(dt, "CLINVAR", paste0("ClinVar interpretation by impact (", label, ")"),
                      fill = "IMPACT"), paste0(tag, "_07_clinvar_by_impact"))
  scores <- rbind(
    dt[!is.na(SIFT_score), .(tool = "SIFT (low = deleterious)", class = SIFT_class, score = SIFT_score)],
    dt[!is.na(PolyPhen_score), .(tool = "PolyPhen (high = damaging)", class = PolyPhen_class, score = PolyPhen_score)])
  if (nrow(scores) > 0) {
    p <- ggplot(scores, aes(score, fill = class)) + geom_histogram(bins = 20) +
      facet_wrap(~tool) + labs(title = paste0("SIFT and PolyPhen scores (", label, ")"),
                               x = "Score", y = "Number of variants") + theme_bw()
    save_plot(p, paste0(tag, "_08_sift_polyphen_scores"), width = 10)
  }
}

count_table <- function(dt, col) {
  d <- dt[, .N, by = col][order(-N)]
  setnames(d, col, "category"); d[, variable := col]
  d[, percent := round(100 * N / sum(N), 1)]
  d[, .(variable, category, N, percent)]
}

# ---- main -------------------------------------------------------------------

all_var  <- read_vep(annotated_file)
filt_var <- read_vep(filtered_file)
cancer_genes <- read_cancer_genes(cancer_file)

all_var[, IN_CANCER_GENE_LIST := SYMBOL %in% cancer_genes$SYMBOL]
filt_var <- merge(filt_var, cancer_genes, by = "SYMBOL", all.x = TRUE, sort = FALSE)
filt_var[, IN_CANCER_GENE_LIST := !is.na(CANCER_GENE_ROLE)]

summary_plots(all_var,  "all",      "all PASS variants")
summary_plots(filt_var, "filtered", "after filter_vep")

# Summary tables
summary_cols <- c("VARIANT_CLASS", "MAIN_CONSEQUENCE", "IMPACT", "BIOTYPE",
                  "POP_AF_BIN", "CLINVAR", "SIFT_class", "PolyPhen_class")
fwrite(rbindlist(lapply(summary_cols, count_table, dt = all_var)),
       file.path(outdir, "summary_all_variants.tsv"), sep = "\t")
fwrite(rbindlist(lapply(summary_cols, count_table, dt = filt_var)),
       file.path(outdir, "summary_filtered_variants.tsv"), sep = "\t")

# Candidate ranking (used as a help to choose the top 3, not as a final answer)
filt_var[, PRIORITY_SCORE :=
           3 * IN_CANCER_GENE_LIST +
           2 * (IMPACT %in% "HIGH") + 1 * (IMPACT %in% "MODERATE") +
           1 * (SIFT_class %in% c("deleterious")) +
           1 * (PolyPhen_class %in% c("probably_damaging")) +
           2 * (CLINVAR == "pathogenic / likely pathogenic") +
           1 * (is.na(POP_AF) | POP_AF < 0.001) -
           2 * (!is.na(POP_AF) & POP_AF >= 0.01)]
cand_cols <- c("PRIORITY_SCORE", "SYMBOL", "IN_CANCER_GENE_LIST", "CANCER_GENE_ROLE",
               "Location", "Allele", "VARIANT_CLASS", "MAIN_CONSEQUENCE", "IMPACT",
               "HGVSp", "HGVSc", "SIFT", "PolyPhen", "POP_AF", "ClinVar_CLNSIG",
               "ClinVar_CLNDN", "Existing_variation", "BIOTYPE")
candidates <- filt_var[order(-PRIORITY_SCORE, IMPACT), ..cand_cols]
fwrite(candidates, file.path(outdir, "candidates_ranked.tsv"), sep = "\t")
fwrite(candidates[IN_CANCER_GENE_LIST == TRUE],
       file.path(outdir, "candidates_in_cancer_gene_list.tsv"), sep = "\t")

# Key numbers
n_all  <- nrow(all_var)
n_snv  <- all_var[VARIANT_CLASS == "SNV", .N]
key <- data.table(
  metric = c("PASS variants annotated", "of which SNV", "of which indel / other",
             "approx. mutations per Mb (all / ~2900 Mb)",
             "variants after filter_vep", "filtered variants in cancer gene list",
             "distinct cancer genes hit (filtered)",
             "filtered variants with gnomAD AF >= 1% (possible germline)"),
  value = c(n_all, n_snv, n_all - n_snv, round(n_all / GENOME_MB, 2),
            nrow(filt_var), filt_var[IN_CANCER_GENE_LIST == TRUE, .N],
            filt_var[IN_CANCER_GENE_LIST == TRUE, uniqueN(SYMBOL)],
            filt_var[!is.na(POP_AF) & POP_AF >= 0.01, .N]))
fwrite(key, file.path(outdir, "key_numbers.tsv"), sep = "\t")
print(key)
cat("\nTop 15 candidates:\n")
print(head(candidates[, .(PRIORITY_SCORE, SYMBOL, CANCER_GENE_ROLE, MAIN_CONSEQUENCE,
                          IMPACT, HGVSp, SIFT, PolyPhen, POP_AF, ClinVar_CLNSIG)], 15))
