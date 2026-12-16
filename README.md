# Variant tables

Small lookup tables used by the Variant Analysis Assistant browser extension. They contain only public reference data,
no patient data. The extension downloads them from GitHub Pages and stores them in the browser.

## `gnomad/`

Allele frequencies derived from the **gnomAD v4.1** exomes release (https://gnomad.broadinstitute.org), available under
CC0. This project is not affiliated with or endorsed by the gnomAD consortium.

- `chrN.tsv.gz`: position difference, REF, ALT, GroupMax FAF95 (2 significant digits), homozygotes, hemizygotes
  (X and Y outside the PAR), filter (P = PASS, V = AS_VQSR, I = other).
  Rows: PASS variants with FAF95 >= 1e-5 or at least one homozygote/hemizygote, and variants that failed a filter.
- `iyi_kapsama.bed.gz`: regions where at least half of the individuals were sequenced.
- `manifest.json`: file sizes and SHA-256 checksums.

## `missense/`

Missense pathogenicity predictions and NMD escape regions. **Non-commercial use only** (REVEL licence).

- `chrN.tsv.gz`: position difference, REF, ALT, AlphaMissense × 1000, REVEL × 1000 (empty = no score from that tool).
  Every possible single-nucleotide missense change. The file is a series of separately gzipped 100 kb blocks;
  `chrN.blok.tsv` gives each block's number, byte offset, byte length and row count. When a variant has several scores
  (overlapping genes, other transcripts) the highest is kept.
- `nmd_kacis.bed.gz`: last exon and the last 50 nt of the penultimate exon of each MANE Select transcript.
- `manifest.json`: file sizes and SHA-256 checksums.

Sources:
- **AlphaMissense** (Cheng J et al., Science 2023), Google DeepMind, CC BY 4.0. https://github.com/google-deepmind/alphamissense
- **REVEL v1.3** (Ioannidis NM et al., Am J Hum Genet 2016), freely available for non-commercial use; commercial users
  must contact the REVEL authors. https://sites.google.com/site/revelgenomics/ (copy from the gnomAD public bucket)
- **GENCODE v49** MANE Select transcripts. https://www.gencodegenes.org

This project is not affiliated with or endorsed by the authors of these resources.

For research use. Not for clinical decisions on its own.
