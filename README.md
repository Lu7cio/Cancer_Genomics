# Cancer Genomics: somatic variant calling, variant prioritization and mutational signatures

**Course project, Cancer Genomics, Autumn Semester 2026, University of Bern** (team of three)

## Highlights

- Tumor/normal whole-exome pipeline (HCC1395 vs HCC1395 BL) following GATK best practices: BWA-MEM2, MarkDuplicates, BQSR, Mutect2 with gnomAD and a panel of normals, FilterMutectCalls.
- QC at every step (FastQC, fastp, Picard/GATK metrics, hybrid-selection metrics, MultiQC): de-duplicated target coverage of 114x (tumor) and 84x (normal).
- 132 high-confidence somatic variants (PASS) in HCC1395.
- Head and neck (tongue) tumor AD2881: VEP/ClinVar annotation and prioritization of somatic variants against known cancer genes (TP53 p.Arg213Ter, TERT promoter C228T, CDKN2A in-frame deletion), and mutational signatures with MutationalPatterns.
- All steps run as SLURM jobs with Apptainer containers on the IBU HPC cluster.

## Authors

Marin Garcia Guillermo, Edrinë Krasniqi, Mario Lucio Kummer

## Description

The goal of this course project was to analyze cancer genomic data.

### Biological samples
- **Part 1 (variant calling):** whole-exome sequencing (WES) data from paired cell lines
  - Tumor: triple-negative breast cancer HCC1395
  - Normal: matched normal HCC1395 BL
- **Parts 2 and 3 (mutational signatures, variant annotation and prioritization):** primary tongue tumor `AD2881` and paired adjacent normal tongue tissue `AD2882`, from a patient with clinically early-stage (T2N0M0) tongue cancer (ENA `ERP147586`)

## Software and Tool Versions

All analyses were performed using fixed software versions.

| Tool / Software | Version |
|---|---:|
| FastQC | 0.12.1 |
| fastp | 0.24.1 |
| multiqc | 1.33 |
| BWA-MEM2 | 0.7.19 |
| samtools | 1.21 |
| GATK | 4.6.2.0 |
| bcftools | 1.19 |
| R | 4.3.2 |
| MutationalPatterns, BSgenome (hg19, hg38) | Bioconductor |
| Ensembl VEP | 116 |

## Workflow of Analysis

### First Part: Variant Calling

All the scripts for this part of the are located in
[`scripts/variant_calling_scripts/`](scripts/variant_calling_scripts/). Run the SLURM scripts in the following order for both the normal and tumor samples (Scripts with `normal` and `a` in the name are for the normal sample, and scripts with `tumor` and `b` in the name are for the tumor sample). Submit each script with `sbatch myscript.sh`:

1. **Raw-read quality control with FastQC** \
   Run [`01a_fastQC_raw_reads_normal.sh`](scripts/variant_calling_scripts/01a_fastQC_raw_reads_normal.sh) and [`01b_fastQC_raw_reads_tumor.sh`](scripts/variant_calling_scripts/01b_fastQC_raw_reads_tumor.sh).

   - **Description**\
   Asses quality of the raw reads, in terms of potential artifacts, low-quality bases, or adapter contamination etc. This was done for both reverse and forwards reads for the normal and tumor samples.

   - **Main findings**\
   For both Reads R1 and R2 for both the tumor and normal sample, the quality was overall fine (high per-base sequence quality, no signifcant detoirate towards 3' end, no adapter contamination), nothing alarming was found.

2. **Read trimming and filtering with fastp** \
   Run [`02a_fastP_raw_reads_normal.sh`](scripts/variant_calling_scripts/02a_fastP_raw_reads_normal.sh) and [`02b_fastP_raw_reads_tumor.sh`](scripts/variant_calling_scripts/02b_fastP_raw_reads_tumor.sh)
 
   - **Description**\
   Improve the quality of the reads form both samples by trimming. It was run with paramter auto_detect_adapter_for_pe enabled, which allows fastp to automatically detect the adapter sequence and trim it from the paired end reads. 

   - **Main findings**\
   When looking at the output report of fastp, it was found that nothing was trimmed or filtered form the reads for boths samples. Which make sense, since as seen in the previous step the quality of both reads for both samples was overall good and therfroe not trimming/filtering was needed. The insert peaks were 169 for both samples, total reads before and after filtering for tumor sample is 15.913646 M and for normal sample 12.228064 M. No reads were dropped for both samples tumor/normal. (Here it was performed just as step for the sake of the completness of the workflow. It would have also beeen possible to skip initial fastqc and just do directly the fastp.)

3. **Quality control of trimmed reads with FastQC** \
   Run [`03a_fastQC_trimmed_reads_normal.sh`](scripts/variant_calling_scripts/03a_fastQC_trimmed_reads_normal.sh)
   and [`03b_fastQC_trimmed_reads_tumor.sh`](scripts/variant_calling_scripts/03b_fastQC_trimmed_reads_tumor.sh)
   with FastQC.

   - **Description**\
   Asses quality of the raw reads, as in step 1, but now for the trimmed reads.

   - **Main findings**\
   As seen in the previous step, nothinhg was trimmed or filtered from the reads, therefore the quality of the trimmed reads is the same as in step 1. Nothing alarming was found. 

4. **Initial quality-control report with MultiQC** \
   Run [`04_multiqc_fastQC_and_fastp.sh`](scripts/variant_calling_scripts/04_multiqc_fastQC_and_fastp.sh)
   with MultiQC.

   - **Description**\
   Here, the ouptut reports of the intital fastqc, fastp and the fastqc after trimming were aggregated into a single report for both samples.

   - **Main findings**\
   No new finidings were made (Findings from step 1-3), since the quality of the reads was overall good and nothing was trimmed or filtered from the reads.

5. **Read alignment with BWA-MEM2** \
   Run [`05a_mapping_BWA-MEM2_normal.sh`](scripts/variant_calling_scripts/05a_mapping_BWA-MEM2_normal.sh)
   and [`05b_mapping_BWA-MEM2_tumor.sh`](scripts/variant_calling_scripts/05b_mapping_BWA-MEM2_tumor.sh)
   with BWA-MEM2.

   - **Description**\
   Map the trimmed reads of both samples to the reference genome using BWA-MEM2. For this the reference genome FASTA file mus be indexed using bwa-mem2 index. The preindex reference genome was provided by the course. Morover in this step the ouput SAM files were directly converted to the compressed, binary BAM format using samtools view (To save disk sapce).

   - **Main findings**\
   The mapping was and the conversion from the humanreadable SAM files to BAM format was successful for both samples.

6. **Sorting and indexing with samtools** \
   Run [`06a_sort_index_samtools_normal.sh`](scripts/variant_calling_scripts/06a_sort_index_samtools_normal.sh)
   and [`06b_sort_index_samtools_tumor.sh`](scripts/variant_calling_scripts/06b_sort_index_samtools_tumor.sh)
   with samtools sort and index.

   - **Description**\
   For the downstream analysis/tools, the BAM files need to be sorted to query the BAM file seffciently. For thsi it has to be coordinate-sorted and habe and index file (.bai).
   
   - **Main findings**\
   The indexing and sorting was successful for both samples. The sorted BAM files and the index files (.bai) were generated successfully.

7. **Duplicate marking with GATK** \
   Run [`07a_GATK_MarkDuplicates_normal.sh`](scripts/variant_calling_scripts/07a_GATK_MarkDuplicates_normal.sh)
   and [`07b_GATK_MarkDupilcates_tumor.sh`](scripts/variant_calling_scripts/07b_GATK_MarkDupilcates_tumor.sh)
   with GATK MarkDuplicates.

   - **Description**\
   GATK MarkDuplicates marks PCR duplicates (identical DNA fragments produced by over-amplification during library preparation) and optical duplicates (generated during sequencing cluster generation). These are marked since they do not represent independent molecurar sampling. If we leave them uncorrected it can arificallc inflate coverage and bias variant allele frequencies, leading to false-positive variant calls or distorted expression estimates. Makring let the downstream analysis/tools (e.g variant callers) decide if theses are inlincluded or ignored instead of removing them compeltely.

   - **Main findings**\
   For the normal sample 6'113'950 reads were examined, which contained 10.6% non-optical duplicate reads (648'943), with only about 0.3% of duplicate pairs classified as optical duplicates (2'011). For the tumor sample 7'956'714 reads were exampined, which contained 10.8% non-optical duplicate reads (856'347), with only about 0.3% of duplicate pairs classified as optical duplicates (2'571). Therefore the duplicate rate is acceptable.

8. **Alignment metrics with GATK** \
   Run [`08a_GATK_CollectMultipleMetrics_normal.sh`](scripts/variant_calling_scripts/08a_GATK_CollectMultipleMetrics_normal.sh)
   and [`08b_GATK_CollectMultipleMetrics_tumor.sh`](scripts/variant_calling_scripts/08b_GATK_CollectMultipleMetrics_tumor.sh)
   with GATK CollectMultipleMetrics.

   - **Description**\
   After aligning and marking the duplicates, we quantitatively assessed the quality of our BAM files in terms of various metrics (e.g., insert size distributions, mean read length, etc.). For thsi GATK CollectMultipleMetrics was used.

   - **Main findings**\
   Will be discussed in the next step 9. Multqic report. Since it genrate quite some metrics in .txt fromat and plots in .pdf format, it is more convenient to look at the aggregated report generated by MultiQC in the next step.

9. **Post-alignment quality-control report with MultiQC** \
   Run [`09_multiqc.sh`](scripts/variant_calling_scripts/09_multiqc.sh)
   with multiqc.

   - **Description**\
   Here again for a better overview of the quality of the BAM files a mutliqc report was genrated. In fact one complete multiqc report from intial fastqc, fastp, fastqc after trimming, and the post-alignment quality control metrics was generated in this step. You can find in here `output/multiqc/`.

   - **Main findings**\

10. **BASE QUALITY SCORE RECALIBRATION (BQSR)** \
    Run [`10a_GATK_BaseRecalibrator_normal.sh`](scripts/variant_calling_scripts/10a_GATK_BaseRecalibrator_normal.sh)
    and [`10b_GATK_BaseRecalibrator_tumor.sh`](scripts/variant_calling_scripts/10b_GATK_BaseRecalibrator_tumor.sh)
    with GATK BaseRecalibrator.

    - **Description**\
    BQSR is a tool which uses machine learning to model these errors adn adjust quality scores (The Phred scores assigned by the sequencing machines, which are often systematically biased by machine cycle, sequence context, or technical artifacts) to match true empirical error rate.

    - **Main findings**\
    The outut is just the caluclated error modle and it generates only the correction table, it doesnet actually change any bases or quality scores in our BAM files.

11. **Apply base quality score recalibration with ApplyBQSR** \
    Run [`11a_GATK_ApplyBQSR_normal.sh`](scripts/variant_calling_scripts/11a_GATK_ApplyBQSR_normal.sh)
    and [`11b_GATK_ApplyBQSR_tumor.sh`](scripts/variant_calling_scripts/11b_GATK_ApplyBQSR_tumor.sh)
    with GATK ApplyBQSR.

    - **Description**\
    ApplyBQSR uses thhe correction table produced in step 10. to rewrite the quality scores in our BAM files with the help of the empirical error models.

    - **Main findings**\
    The output is the recalibrated BAM files, where the read's Phred quality scores accurately reflect the true probability of error now.

**From this point onward, the provided BAM files from the course are used instead
of the BAM files generated in the preceding steps.**

12. **Inspect the provided BAM files** \
    Run [`12_inspect_quality_control_bam_files.sh`](scripts/variant_calling_scripts/12_inspect_quality_control_bam_files.sh)
    with samtools view.

    - **Description**\
    Quick inspection of the provided BAM files to understand file content and processing details with samtools view.

    - **Main findings**\
    The @HD tag shows "@HD VN:1.6   SO:coordinate" which indicates that the bam file is sored by coordinate. The @SG tag shows "@SQ SN:chr6  LN:170805979, @SQ SN:chr17 LN:83257441" which indicates the that the chromosome 6 and 17 were used as the reference genome. The @PG tag shwos "@PG ID:bwa   PN:bwa   VN:0.7.17-r1188   CL:bwa mem /config/data/reference//ref_genome.fa /config/data/reads/tumor_R1.fastq.gz /config/data/reads/tumor_R2.fastq.gz" which indicates the processing programm. Here the aligner bwa-mem was used. By inseocing a few alginemtn lines we can infer theat the original reads were 100 base pairs length based on from the CIGAR strings (100M, 100M, 100M).

13. **Calculate alignment statistics with samtools flagstat** \
    Run [`13a_samtools_flagstat_normal.sh`](scripts/variant_calling_scripts/13a_samtools_flagstat_normal.sh)
    and [`13b_samtools_flagstat_tumor.sh`](scripts/variant_calling_scripts/13b_samtools_flagstat_tumor.sh) with samtools flagstat.

    - **Description**\
    With samtools flagstat we get a comprehensive summary directly from our BAM files of some alignment categories, e.g. reporting total reads, mapped vs. unmapped reads, proper pairs, and duplicate statistics.

    - **Main findings**\
    For the tumor sample, there are 16674562 total readsand 1871521 duplicate alignements.
    For the normal sample, there are 12744793 total reads and 1397598 duplicate alignements.

14. **Calculate hybrid-selection metrics with GATK CollectHsMetrics** \
    Run [`14a_GATK_CollectHsMetrics_normal.sh`](scripts/variant_calling_scripts/14a_GATK_CollectHsMetrics_normal.sh)
    and [`14b_GATK_CollectHsMetrics_tumor.sh`](scripts/variant_calling_scripts/14b_GATK_CollectHsMetrics_tumor.sh)
    with GATK CollectHsMetrics. 

    - **Description**\
    Due to the fact that the data is whole-exome sequencing (WES), we want to asses/evaluate wheter the reads algin to the target regions and coverage.

    - **Main findings**\
    The resulting output .txt files for both sampels tumor and normal can be aggregate in a multiqcr report (next step 15.).

15. **Aggregate quality-control metrics with MultiQC** \
    Run [`15_multiqc_quality_bam_files.sh`](scripts/variant_calling_scripts/15_multiqc_quality_bam_files.sh) with multiqc.

    - **Description**\
    We inspect hybrid-selection metrics such as target folding, mean target coverage, and zero-coverage genes.

    - **Main findings**\
    For the tumor sample the Fold enrichment is approx. 23 and for the normal sample is approx. 22. For tumor sample 46.1 % usable on traget basse and for the normals ample 44.3%. Approximately 89.9% of bases are within 250 bp of target regions (selected bases) for normal sample and 90.9% for tumor sample. De-duplicated coverage is 84x for the normal sample and 114x for the tumor sample, indicating sufficient coverage for downstream analysis. All the stats can be seen in the corresponding multiqc report.

16. **Somatic Variant Calling** \
    Run [`16_GATK_Mutect2.sh`](scripts/variant_calling_scripts/16_GATK_Mutect2.sh) with GATK Mutect2.

    - **Description**\
    Performs somatic variant calling by comparing the tumor BAM against the matched normal BAM. It utilizes a germline resource (gnomAD) and a Panel of Normals (PoN) to accurately distinguish true somatic tumor mutations from inherited germline variants and technical sequencing artifacts.

    - **Main findings**\
    The raw somatic variants were successfully called and saved in a compressed VCF file (`somatic_raw.vcf.gz`).

17. **Variant Filtering and PASS Extraction** \
    Run [`17_GATK_FilterMutectCalls.sh`](scripts/variant_calling_scripts/17_GATK_FilterMutectCalls.sh) with GATK FilterMutectCalls and bcftools.

    - **Description**\
    Evaluates the raw variants from Mutect2 using statistical error models to compute error probabilities. Subsequently, `bcftools` is used to filter the dataset, isolating exclusively the high-confidence variants (those tagged with the `PASS` filter) and generating the final indexed VCF for downstream biological annotation.

    - **Main findings**\
    After applying the stringent filters, exactly 132 high-confidence somatic variants (PASS) were successfully isolated in the tumor sample. This provides a clean dataset of true somatic mutations for the downstream mutational signature analysis.


### Second Part: Mutational signatures

All the scripts for this part are located in [`scripts/mutational_signatures_scripts/`](scripts/mutational_signatures_scripts/). Each step has a SLURM wrapper (`.sh`) that runs the matching R script (`.R`). Submit them in order with `sbatch myscript.sh`:

1. **Install reference genomes** \
   Run [`00_install_genomes.sh`](scripts/mutational_signatures_scripts/00_install_genomes.sh).

   - **Description**\
   Installs the Bioconductor reference genomes `BSgenome.Hsapiens.UCSC.hg19` and `BSgenome.Hsapiens.UCSC.hg38` (R 4.3.2), needed to get the trinucleotide context of each mutation. The installed reference files (~6 GB) are in `scripts/mutational_signatures_scripts/reference/` and are not tracked in git.

2. **Mutational signatures on example data** \
   Run [`01_signatures_examples.sh`](scripts/mutational_signatures_scripts/01_signatures_examples.sh), which calls [`01_signatures_examples.R`](scripts/mutational_signatures_scripts/01_signatures_examples.R).

   - **Description**\
   Loads the VCFs of the nine example samples, builds the 96-channel (trinucleotide context) mutation matrix, plots the mutation spectra and profiles, and fits them to the COSMIC reference signatures.

3. **Mutational signatures of the tongue tumor AD2881** \
   Run [`02_signatures_AD2881.sh`](scripts/mutational_signatures_scripts/02_signatures_AD2881.sh), which calls [`02_signatures_AD2881.R`](scripts/mutational_signatures_scripts/02_signatures_AD2881.R).

   - **Description**\
   Loads the PASS SNVs of AD2881 (hg38), builds and plots its 96-channel mutation profile, and estimates the contribution of the COSMIC reference signatures by signature refitting.


### Third Part: Variant annotation and prioritization (AD2881)

All the scripts for this part are located in [`scripts/variant_annotation_scripts/`](scripts/variant_annotation_scripts/). The sample is the primary tongue squamous cell carcinoma `AD2881` (whole-genome sequencing, GATK best practices, hg38). Create `logs/variant_annotation/` once, then submit the scripts in order with `sbatch myscript.sh`:

1. **Keep PASS variants** \
   Run [`01_PASS_filter_AD2881.sh`](scripts/variant_annotation_scripts/01_PASS_filter_AD2881.sh).

   - **Description**\
   Keeps variants with `FILTER = PASS` (`bcftools view -f PASS`) and counts SNVs and indels per chromosome.

   - **Main findings**\
   All 4,878 variants of the provided VCF already had `FILTER = PASS`, so nothing was removed. The step was kept as a check and for the counts.

2. **Annotation with VEP** \
   Run [`02_VEP_annotation_AD2881.sh`](scripts/variant_annotation_scripts/02_VEP_annotation_AD2881.sh).

   - **Description**\
   Ensembl VEP 116 (course container, offline cache, GRCh38) with `--everything` (impact, variant class, SIFT, PolyPhen, gnomAD frequencies, ...) and ClinVar as custom annotation (`CLNSIG`, `CLNREVSTAT`, `CLNDN`). `--pick` reports one consequence per variant, so every variant is counted once. The transcript is chosen by an ordered set of criteria (MANE Select, canonical, APPRIS, TSL, biotype, CCDS) before the rank of the consequence, so the reported consequence is not necessarily the most severe one.

   - **Main findings**\
   4,737 variants were annotated: 4,109 SNVs and 628 indels or other classes. The remaining 141 variants lie on decoy contigs (`chrUn_..._decoy`), which have no annotation, and were skipped by VEP. Over about 2,900 Mb of genome this is roughly 1.6 mutations per Mb. Exome studies of head and neck squamous cell carcinoma report non-synonymous mutation rates between 0.43 and 17.1 per Mb (mean 3.3; Stransky et al., *Science* 2011). The two figures are not directly comparable: they count different regions of the genome and, in the exome studies, only non-synonymous changes, so the comparison gives an order of magnitude and not a position within that range. The low tumor content of the sample (about 30 %) also lowers the number of mutations that can be called.

3. **Filtering with filter_vep** \
   Run [`03_filter_vep_AD2881.sh`](scripts/variant_annotation_scripts/03_filter_vep_AD2881.sh).

   - **Description**\
   Filter recommended in the course. A variant is kept if at least one of these is true:
     - `IMPACT is HIGH or IMPACT is MODERATE`: the variant changes the protein (stop gained, frameshift, splice site, missense, in-frame indel);
     - `SIFT match deleterious or PolyPhen match probably_damaging`: the amino acid change is predicted to damage the protein;
     - `ClinVar_CLNSIG match pathogenic`: the variant is reported as pathogenic. `match` also keeps `likely_pathogenic` and `conflicting_classifications_of_pathogenicity`.

   - **Main findings**\
   21 of the 4,737 variants (0.4 %) passed the filter.

4. **Summary plots and candidate ranking** \
   Run [`04_variant_prioritization_AD2881.sh`](scripts/variant_annotation_scripts/04_variant_prioritization_AD2881.sh), which calls [`04_variant_prioritization_AD2881.R`](scripts/variant_annotation_scripts/04_variant_prioritization_AD2881.R).

   - **Description**\
   The R script splits the VEP `Extra` column into fields and makes the same plots for all variants and for the filtered ones (`output/variant_annotation/04_prioritization/plots/`): variant classes, consequences, consequence by class, variants per chromosome by impact, impact against gnomAD frequency, ClinVar classes and SIFT/PolyPhen scores. The filtered variants are compared with the course list of cancer genes (`cancerGeneList.txt`, OncoKB), including the role of each gene (oncogene or tumor suppressor). Each filtered variant gets a simple score to help the ranking: +3 if the gene is a known cancer gene, +2 for HIGH and +1 for MODERATE impact, +1 for SIFT deleterious, +1 for PolyPhen probably damaging, +2 for ClinVar pathogenic, +1 if rare or absent in gnomAD (< 0.1 %), and −2 if common in gnomAD (≥ 1 %), since a common variant in a somatic call set is more likely a missed germline variant. The ranked list (`candidates_ranked.tsv`) was a starting point; the final choice was checked by hand.

   - **Main findings**\
   5 of the 21 filtered variants fall in known cancer genes: TP53 (tumor suppressor), TERT (oncogene), FGFR1 (oncogene), CDKN2A (tumor suppressor) and RNF213 (no role given in the list). None of the 21 has a gnomAD frequency of 1 % or more.

   ![Consequences of all annotated variants](docs/variant_annotation/all_02_consequence.png)

   **Top 3 candidate variants**

   | Gene (role) | Variant | Consequence / impact | SIFT / PolyPhen | ClinVar | gnomAD AF |
   |---|---|---|---|---|---|
   | TP53 (TSG) | chr17:7,674,894 G>A, c.637C>T, p.Arg213Ter | stop gained / HIGH | – | Pathogenic | 1.4·10⁻⁶ |
   | TERT (oncogene) | chr5:1,295,113 G>A, promoter C228T | upstream gene variant / MODIFIER | – | Likely pathogenic | 1.3·10⁻⁴ |
   | CDKN2A (TSG) | chr9:21,974,771, c.52_57del, p.Thr18_Ala19del | in-frame deletion / MODERATE | – | – | absent |

   *TP53 p.Arg213Ter.* A stop codon in the DNA-binding domain truncates the protein, so this tumor suppressor loses its function. ClinVar gives it an aggregate classification of Pathogenic and lists squamous cell carcinoma of the head and neck among the eight conditions it has been reported for, most of them germline cancer predisposition syndromes. It is almost absent from gnomAD. Loss-of-function TP53 mutations are found in nearly all smoking-related head and neck carcinomas (TCGA, *Nature* 2015).

   *TERT promoter C228T.* VEP labels it as an upstream variant with MODIFIER impact; it passed the filter only through the ClinVar criterion. Its position corresponds to the C228T hotspot of the TERT promoter (chr5:1,295,228 in hg19), which creates a new ETS binding site and reactivates TERT transcription, so the tumor cells can keep their telomeres. The mutation fits the site: Killela et al. (*PNAS* 2013) list squamous cell carcinoma of the tongue among the nine tumor types in which the TERT promoter is mutated in at least 15 % of cases, and Chang et al. (*Head & Neck* 2017) found C228T in 52.5 % (104 of 201) of oral cavity squamous cell carcinomas. This variant also shows a limit of an impact-only filter, which would have missed it.

   *CDKN2A p.Thr18_Ala19del.* An in-frame deletion of two residues in p16INK4a (canonical transcript ENST00000304494), the second tumor suppressor most often inactivated in head and neck carcinoma, together with TP53 (TCGA, *Nature* 2015). The evidence is weaker than for the other two: the variant is not in ClinVar or gnomAD, and SIFT/PolyPhen do not score indels. It was preferred over FGFR1 p.Glu467Lys (SIFT deleterious with low confidence, PolyPhen benign, ClinVar of uncertain significance) and RNF213 p.Asp2508Asn (tolerated and benign by both predictors), which look like passenger mutations.

## Folder Structure

```text
Cancer_Genomics/
├── README.md
├── .gitignore
├── containers/
│   ├── bwa-mem2.sif
│   ├── gatk_4.6.2.0.sif
│   └── multiqc_1.32.sif
├── docs/                 (figures used in the README)
│   └── variant_annotation/
├── input/
│   ├── alignments/
│   ├── bwa_idx/
│   ├── reference/
│   └── raw_reads/
├── output/
│   ├── bwa-mem2/
│   ├── fastp/
│   ├── fastqc/
│   ├── GATK/
│   │   └── ApplyBQSR/
│   ├── multiqc/
│   ├── quality_control_bam/
│   │   ├── collect_hs_metrics/
│   │   ├── first_inspection/
│   │   ├── multiqc/
│   │   └── samtools_flagstat/
│   └── samtools_sorted/
├── logs/
│   ├── bwa-mem2/
│   ├── fastp/
│   ├── fastqc/
│   ├── GATK/
│   ├── multiqc/
│   ├── quality_control_bam/
│   │   ├── collect_hs_metrics/
│   │   ├── inspection/
│   │   └── samtools_flagstat/
│   └── sort_samtools/
└── scripts/
    ├── mutational_signatures_scripts/
    │   ├── 00_install_genomes.sh
    │   ├── 01_signatures_examples.R
    │   ├── 01_signatures_examples.sh
    │   ├── 02_signatures_AD2881.R
    │   ├── 02_signatures_AD2881.sh
    │   └── reference/            (installed genomes, not tracked in git)
    ├── variant_annotation_scripts/
    │   ├── 01_PASS_filter_AD2881.sh
    │   ├── 02_VEP_annotation_AD2881.sh
    │   ├── 03_filter_vep_AD2881.sh
    │   ├── 04_variant_prioritization_AD2881.R
    │   └── 04_variant_prioritization_AD2881.sh
    └── variant_calling_scripts/
        ├── 01a_fastQC_raw_reads_normal.sh
        ├── 01b_fastQC_raw_reads_tumor.sh
        ├── 02a_fastP_raw_reads_normal.sh
        ├── 02b_fastP_raw_reads_tumor.sh
        ├── 03a_fastQC_trimmed_reads_normal.sh
        ├── 03b_fastQC_trimmed_reads_tumor.sh
        ├── 04_multiqc_fastQC_and_fastp.sh
        ├── 05a_mapping_BWA-MEM2_normal.sh
        ├── 05b_mapping_BWA-MEM2_tumor.sh
        ├── 06a_sort_index_samtools_normal.sh
        ├── 06b_sort_index_samtools_tumor.sh
        ├── 07a_GATK_MarkDuplicates_normal.sh
        ├── 07b_GATK_MarkDupilcates_tumor.sh
        ├── 08a_GATK_CollectMultipleMetrics_normal.sh
        ├── 08b_GATK_CollectMultipleMetrics_tumor.sh
        ├── 09_multiqc.sh
        ├── 10a_GATK_BaseRecalibrator_normal.sh
        ├── 10b_GATK_BaseRecalibrator_tumor.sh
        ├── 11a_GATK_ApplyBQSR_normal.sh
        ├── 11b_GATK_ApplyBQSR_tumor.sh
        ├── 12_inspect_quality_control_bam_files.sh
        ├── 13a_samtools_flagstat_normal.sh
        ├── 13b_samtools_flagstat_tumor.sh
        ├── 14a_GATK_CollectHsMetrics_normal.sh
        ├── 14b_GATK_CollectHsMetrics_tumor.sh
        ├── 15_multiqc_quality_bam_files.sh
        ├── 16_GATK_Mutect2.sh
        └── 17_GATK_FilterMutectCalls.sh
```
