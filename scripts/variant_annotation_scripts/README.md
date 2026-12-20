# Variant annotation and prioritization of the tongue tumor AD2881

Cancer Genomics course project, University of Bern, autumn 2026 — report of practical day 3 (group 5).

Authors: Guillermo Marin Garcia, Edrinë Krasniqi, Mario Lucio Kummer.

Somatic variants of the primary tongue squamous cell carcinoma `AD2881` (whole-genome sequencing, GATK best practices, GRCh38) were annotated with Ensembl VEP, reduced to a candidate list, compared with a curated list of cancer genes, and ranked to propose the three most relevant variants of the sample. The mutational signatures of the same tumor are covered in the day 4 report.

## Data and tools

| Item | Value |
|---|---|
| Input VCF | `/data/courses/cancergenomics/2026/VEP/input/Panagiotis_Chouvardas_2026/AD2881.PASS.vcf.gz` |
| Reference | GRCh38 |
| Cancer gene list | `cancerGeneList.txt` of the course (OncoKB) |
| Ensembl VEP | 116 (course Apptainer container, offline cache) |
| bcftools | 1.19 (course container) |
| R | 4.3.2 with data.table and ggplot2 |

All steps ran as SLURM jobs on the IBU cluster. Create `logs/variant_annotation/` once, then submit the scripts in order with `sbatch`.

| Script | What it does |
|---|---|
| [`01_PASS_filter_AD2881.sh`](01_PASS_filter_AD2881.sh) | keeps `FILTER = PASS` variants and counts SNVs and indels per chromosome |
| [`02_VEP_annotation_AD2881.sh`](02_VEP_annotation_AD2881.sh) | VEP annotation with `--everything`, `--pick` and ClinVar as custom annotation |
| [`03_filter_vep_AD2881.sh`](03_filter_vep_AD2881.sh) | `filter_vep` with the filter recommended in the course |
| [`04_variant_prioritization_AD2881.sh`](04_variant_prioritization_AD2881.sh) / [`.R`](04_variant_prioritization_AD2881.R) | summary plots, overlap with the cancer gene list, ranking of candidates |

## Methods

**PASS filter.** Only variants flagged `PASS` by FilterMutectCalls are annotated, so that calls rejected as artefacts, germline events or weak evidence are left out.

**Annotation.** VEP was run offline against the GRCh38 cache. `--everything` adds the predicted impact (HIGH, MODERATE, LOW, MODIFIER), the variant class, SIFT and PolyPhen predictions, and gnomAD allele frequencies; ClinVar was added as a custom annotation (`CLNSIG`, `CLNREVSTAT`, `CLNDN`). `--pick` reports a single consequence per variant, so that each variant is counted once in the summaries instead of once per transcript. It chooses the transcript by an ordered set of criteria (MANE Select, MANE Plus Clinical, canonical, APPRIS, TSL, biotype, CCDS) and only then by the rank of the consequence, so the consequence reported is not necessarily the most severe one across all transcripts of the gene.

**Candidate filter.** A variant is kept if at least one of the following holds:

- `IMPACT is HIGH or IMPACT is MODERATE`: the variant changes the protein (stop gained, frameshift, splice site, missense, in-frame indel). LOW and MODIFIER variants, such as synonymous, intronic and intergenic changes, rarely have a predictable effect on the protein.
- `SIFT match deleterious or PolyPhen match probably_damaging`: the amino acid change is predicted to damage the protein by at least one of the two tools.
- `ClinVar_CLNSIG match pathogenic`: the variant is already reported as pathogenic. Note that `match` is a substring test, so it also keeps `likely_pathogenic` and `conflicting_classifications_of_pathogenicity`.

The three criteria are combined with OR on purpose. An impact-only filter would drop regulatory variants, which is exactly what would have happened to the TERT promoter mutation described below.

**Ranking.** To order the candidates, each filtered variant received a simple score: +3 if the gene is in the cancer gene list, +2 for HIGH and +1 for MODERATE impact, +1 for SIFT deleterious, +1 for PolyPhen probably damaging, +2 for a pathogenic ClinVar class, +1 if the variant is rare or absent in gnomAD (below 0.1 %), and −2 if it is common in gnomAD (1 % or more), because a common variant in a somatic call set is more likely a germline variant that escaped the filters. The score is only a starting point; the final three variants were chosen by inspecting the evidence by hand.

## Results

**Variants and mutation burden.** All 4,878 variants of the provided VCF already carried `FILTER = PASS`, so the first step removed nothing; it was kept as a check and for the counts. VEP annotated 4,737 of them, 4,109 SNVs and 628 indels or other classes. The remaining 141 lie on decoy contigs (`chrUn_..._decoy`), which carry no annotation and were skipped.

Over roughly 2,900 Mb of genome this corresponds to about 1.6 mutations per Mb. Exome studies of head and neck squamous cell carcinoma report non-synonymous mutation rates between 0.43 and 17.1 per Mb, with a mean of 3.3 (Stransky et al., *Science* 2011). The two figures are not directly comparable: they count different regions of the genome and, in the exome studies, only non-synonymous changes. The comparison is given as an order of magnitude, not as a position within the published range. The low tumor cell content of the sample also reduces how many somatic variants can be called at all, so the figure is best read as a lower bound.

![Consequences of all annotated variants](../../docs/variant_annotation/all_02_consequence.png)

The consequence distribution is what a whole genome looks like: the vast majority of variants are intergenic or intronic, and only a small minority touch coding sequence.

**Candidate filter.** 21 of the 4,737 annotated variants passed the filter, that is 0.4 %.

![Consequences after filtering](../../docs/variant_annotation/filtered_02_consequence.png)

**Cancer genes.** Five of the 21 candidates fall in genes of the OncoKB list used in the course:

| Gene | Role in the list | Variant | Consequence / impact |
|---|---|---|---|
| TP53 | tumor suppressor | p.Arg213Ter | stop gained / HIGH |
| TERT | oncogene | promoter C228T | upstream gene variant / MODIFIER |
| FGFR1 | oncogene | p.Glu467Lys | missense / MODERATE |
| CDKN2A | tumor suppressor | p.Thr18_Ala19del | in-frame deletion / MODERATE |
| RNF213 | not specified | p.Asp2508Asn | missense / MODERATE |

None of the 21 candidates has a gnomAD allele frequency of 1 % or more, so none of them is a common population variant. A rare germline variant cannot be ruled out on allele frequency alone, since pathogenic germline variants can be very rare or absent from gnomAD.

![SIFT and PolyPhen scores of the 21 filtered variants](../../docs/variant_annotation/filtered_08_sift_polyphen_scores.png)

## Top three candidate variants

| Gene (role) | Variant | Consequence / impact | ClinVar | gnomAD AF |
|---|---|---|---|---|
| TP53 (TSG) | chr17:7674894 G>A — c.637C>T, p.Arg213Ter | stop gained / HIGH | Pathogenic | 1.4·10⁻⁶ |
| TERT (oncogene) | chr5:1295113 G>A — promoter C228T | upstream gene variant / MODIFIER | Likely pathogenic | 1.3·10⁻⁴ |
| CDKN2A (TSG) | chr9:21974771 — c.52_57del, p.Thr18_Ala19del | in-frame deletion / MODERATE | absent | absent |

SIFT and PolyPhen give no score for any of the three: two of them are not missense changes, and the third is an indel.

**TP53 p.Arg213Ter.** A stop codon in the DNA-binding domain truncates the protein, so this tumor suppressor loses its function. ClinVar gives it an aggregate classification of Pathogenic and lists squamous cell carcinoma of the head and neck among the eight conditions it has been reported for, most of them germline cancer predisposition syndromes. It is almost absent from gnomAD. TP53 is the most frequently mutated gene in this tumor type: TCGA describes near universal loss-of-function TP53 mutations in smoking-related head and neck carcinomas (TCGA, *Nature* 2015). This is the strongest candidate of the sample.

**TERT promoter C228T.** VEP labels this variant as an upstream gene variant with MODIFIER impact, and it passed the filter only through the ClinVar criterion. Its position corresponds to the C228T hotspot of the TERT promoter (chr5:1,295,228 in hg19), which creates a new ETS binding site; the transcription factor GABP binds the mutant promoter selectively and reactivates TERT transcription (Bell et al., *Science* 2015), so the tumor cells maintain their telomeres and become immortal. The variant also fits the site of the tumor: Killela et al. list squamous cell carcinoma of the tongue among the nine tumor types in which the TERT promoter is mutated in at least 15 % of cases, and Chang et al. found C228T in 52.5 % (104 of 201) of oral cavity squamous cell carcinomas. This is also why the filter combines three criteria: an impact-only filter would have discarded it.

**CDKN2A p.Thr18_Ala19del.** An in-frame deletion of two residues in p16INK4a (canonical transcript ENST00000304494). CDKN2A is, together with TP53, the tumor suppressor most often inactivated in head and neck squamous cell carcinoma (TCGA, *Nature* 2015). The evidence here is weaker than for the other two variants: it is absent from ClinVar and gnomAD, and SIFT and PolyPhen do not score indels, so no in silico prediction is available. It was still preferred over the two remaining cancer-gene candidates, FGFR1 p.Glu467Lys (SIFT deleterious with low confidence, PolyPhen benign, ClinVar of uncertain significance) and RNF213 p.Asp2508Asn (tolerated and benign by both predictors), which look like passenger mutations.

## Critical evaluation

The three variants are consistent with what is known about head and neck squamous cell carcinoma: loss of two tumor suppressors that control the cell cycle and the DNA damage response, and reactivation of telomerase. The analysis has several limitations.

The filter reduced 4,737 variants to 21, but it is built on VEP impact classes and two in silico predictors, which disagree often and are not calibrated for cancer. Variants in regulatory regions are almost invisible to it; the TERT promoter mutation only survived because ClinVar happens to have an entry for it, and an equivalent mutation in a less studied promoter would have been lost.

`--pick` keeps one consequence per variant, which makes the counts clean but hides variants that affect several genes or that have a milder consequence on the canonical transcript than on another one.

CDKN2A has no ClinVar entry and no prediction scores, so its ranking rests on the gene rather than on the variant. That is not evidence that the variant is harmless, only that there is nothing to judge it by. Conversely, the ranking cannot see mechanisms that are not written in the VCF, such as promoter methylation of CDKN2A or copy number loss.

Finally, the low tumor cell content of this sample means that variants present in only part of the tumor are called with few supporting reads or not called at all, so the list of 21 candidates is a conservative subset of what is really there.

## Main output files

| File | Content |
|---|---|
| `output/variant_annotation/01_PASS/AD2881_variant_counts.tsv` | variant counts before and after the PASS filter |
| `output/variant_annotation/02_VEP/AD2881_PASS_annotated.txt` | annotated variants (VEP default format) |
| `output/variant_annotation/02_VEP/AD2881_PASS_annotated_summary.html` | VEP summary report |
| `output/variant_annotation/03_filter_vep/AD2881_PASS_annotated_filtered.txt` | the 21 candidates |
| `output/variant_annotation/04_prioritization/key_numbers.tsv` | the key figures of this report |
| `output/variant_annotation/04_prioritization/candidates_ranked.tsv` | candidates with their score, ordered |
| `output/variant_annotation/04_prioritization/candidates_in_cancer_gene_list.tsv` | candidates in known cancer genes |
| `output/variant_annotation/04_prioritization/plots/` | all summary plots |

## References

- The Cancer Genome Atlas Network. Comprehensive genomic characterization of head and neck squamous cell carcinomas. *Nature* 517:576-582 (2015). doi:10.1038/nature14129
- Stransky N. et al. The mutational landscape of head and neck squamous cell carcinoma. *Science* 333:1157-1160 (2011). doi:10.1126/science.1208130
- Killela P.J. et al. TERT promoter mutations occur frequently in gliomas and a subset of tumors derived from cells with low rates of self-renewal. *PNAS* 110:6021-6026 (2013). doi:10.1073/pnas.1303607110
- Bell R.J.A. et al. The transcription factor GABP selectively binds and activates the mutant TERT promoter in cancer. *Science* 348:1036-1039 (2015). doi:10.1126/science.aab0015
- Chang K.P. et al. Prevalence of promoter mutations in the TERT gene in oral cavity squamous cell carcinoma. *Head & Neck* 39:1131-1137 (2017). doi:10.1002/hed.24728