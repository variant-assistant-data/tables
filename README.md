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

For research use. Not for clinical decisions on its own.
