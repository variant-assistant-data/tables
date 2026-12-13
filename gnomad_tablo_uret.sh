#!/usr/bin/env bash
# gnomAD v4.1 ekzom verisinden eklentinin frekans tablosunu üretir. GitHub'da .github/workflows/gnomad.yml çalıştırır;
# Linux ya da Cloud Shell'de elle de çalışır.
#
#   bash gnomad_tablo_uret.sh <çıktı klasörü> [paralel iş] ["chrY chr21 kapsama"]
#
# Üçüncü değer üretilecek parçalar: kromozomlar ve "kapsama" (iyi okunan bölgeler). Verilmezse hepsi.
#
# Ham dosyalar (~200 GB) diske inmez, akış halinde süzülür. Biten dosya yeniden üretilmez: iş kesilirse
# aynı komut kaldığı yerden devam eder. Kurallar gelen paketteki betikle aynıdır; farkı, yarıda kesilen
# indirmeyi fark edip dosyayı kaydetmemesi ve yeniden denemesidir.
set -euo pipefail

CIKTI="${1:?Kullanım: bash gnomad_tablo_uret.sh <çıktı klasörü> [paralel iş] [parçalar]}"
PARALEL="${2:-2}"
PARCALAR="${3:-$(printf 'chr%s ' {1..22} X Y) kapsama}"
KROMOZOMLAR="$(printf '%s\n' $PARCALAR | grep -v '^kapsama$' || true)"
export CIKTI
export KAYNAK="https://storage.googleapis.com/gcp-public-data--gnomad/release/4.1"
export FAF_ESIK="1e-5"     # PASS varyantlardan bu FAF95 ve üstü saklanır; altı zaten "çok nadir"
AN_ESIK=730947             # en yüksek allel sayısının (1.461.894) yarısı: konum kişilerin yarısında okunmuş
DENEME=3

command -v bcftools >/dev/null || { echo "bcftools yok. Önce: sudo apt-get update && sudo apt-get install -y bcftools"; exit 1; }
mkdir -p "$CIKTI"

kromozom_uret() {
  set -euo pipefail        # dışarıdaki ayar xargs'ın açtığı kabuğa geçmez
  local k="$1" hemizigot=""
  # X ve Y'de hemizigot erkek varsa satır yine saklanır
  if [ "$k" = chrX ] || [ "$k" = chrY ]; then hemizigot=" || INFO/AC_XY>0"; fi
  # Dosyayı curl okur: bağlantı koparsa hata koduyla biter ve dosya kaydedilmez.
  curl -sSf "$KAYNAK/vcf/exomes/gnomad.exomes.v4.1.sites.${k}.vcf.bgz" \
  | bcftools view -G -Ou \
      -i "(FILTER=\"PASS\" && (INFO/fafmax_faf95_max>=${FAF_ESIK} || INFO/nhomalt>0${hemizigot})) || (FILTER!=\"PASS\" && INFO/AC>0)" - \
  | bcftools query -f '%POS\t%REF\t%ALT\t%FILTER\t%INFO/fafmax_faf95_max\t%INFO/nhomalt\t%INFO/AC_XY\n' \
  | awk -F'\t' -v k="$k" 'BEGIN { onceki = 0 }
      {
        filtre = ($4 == "PASS") ? "P" : (($4 ~ /AS_VQSR/) ? "V" : "I")
        # PAR: X ve Y uçlarında erkekler de iki kopya taşır, orada hemizigot yazılmaz (GRCh38)
        par  = ($1 <= 2781479 || (k == "chrX" && $1 >= 155701383) || (k == "chrY" && $1 >= 56887903))
        hemi = ((k == "chrX" || k == "chrY") && !par && $7 != ".") ? $7 : 0
        printf "%d\t%s\t%s\t%.2g\t%d\t%d\t%s\n", $1 - onceki, $2, $3, ($5 == "." ? 0 : $5), ($6 == "." ? 0 : $6), hemi, filtre
        onceki = $1
      }' \
  | gzip -9n > "$CIKTI/$k.yarim"
  mv "$CIKTI/$k.yarim" "$CIKTI/$k.tsv.gz"
}

kromozom_isle() {
  local k="$1" i
  if [ -s "$CIKTI/$k.tsv.gz" ]; then echo "$k zaten var, atlandı"; return 0; fi
  for i in $(seq "$DENEME"); do
    # Ayrı kabuk: "if" içinde çağrılan fonksiyonda set -e çalışmaz
    if bash -c 'kromozom_uret "$1"' _ "$k"; then
      echo "$k bitti: $(gzip -dc "$CIKTI/$k.tsv.gz" | wc -l) satır"
      return 0
    fi
    echo "$k yarıda kaldı (deneme $i/$DENEME)"
    sleep 5
  done
  rm -f "$CIKTI/$k.yarim"
  echo "HATA: $k üretilemedi. Aynı komutu yeniden çalıştır."
  return 1
}
export DENEME
export -f kromozom_uret kromozom_isle

kapsama_uret() {
  curl -sSf "$KAYNAK/tsv/exomes/gnomad.exomes.v4.1.allele_number_all_sites.tsv.bgz" | gzip -dc \
  | awk -F'\t' -v esik="$AN_ESIK" 'BEGIN { OFS = "\t"; s = -1 }
      NR == 1 { next }
      $2 + 0 >= esik {
        split($1, a, ":"); c = a[1]; p = a[2] + 0
        if (c == chr && p == e + 1) { e = p; next }
        if (s >= 0) print chr, s - 1, e
        chr = c; s = p; e = p
      }
      END { if (s >= 0) print chr, s - 1, e }' \
  | gzip -9n > "$CIKTI/iyi_kapsama.yarim"
  mv "$CIKTI/iyi_kapsama.yarim" "$CIKTI/iyi_kapsama.bed.gz"
}

basla=$SECONDS
hata=0
if [ -n "$KROMOZOMLAR" ]; then
  printf '%s\n' $KROMOZOMLAR | xargs -P "$PARALEL" -I{} bash -c 'kromozom_isle {}' || hata=1
fi

# İyi okunan bölgeler: burada olmayan bir konumda "gnomAD'de yok" sonucu nadir anlamına gelmez
if [[ " $PARCALAR " != *" kapsama "* ]]; then
  :
elif [ -s "$CIKTI/iyi_kapsama.bed.gz" ]; then
  echo "iyi_kapsama zaten var, atlandı"
else
  kapsama_uret
  echo "iyi_kapsama bitti: $(gzip -dc "$CIKTI/iyi_kapsama.bed.gz" | wc -l) aralık"
fi

echo "{\"kaynak\":\"gnomAD v4.1 exomes\",\"genom\":\"GRCh38\",\"faf_esik\":${FAF_ESIK},\"an_esik\":${AN_ESIK},\"uretim\":\"$(date -u +%Y-%m-%dT%H:%M:%SZ)\"}" > "$CIKTI/surum.json"
echo "Süre: $(((SECONDS - basla) / 60)) dk $(((SECONDS - basla) % 60)) sn, kromozom dosyası: $(ls "$CIKTI"/chr*.tsv.gz 2>/dev/null | wc -l)/24, $(du -sh "$CIKTI" | cut -f1)"
if [ "$hata" -ne 0 ]; then echo "EKSİK VAR: yukarıdaki HATA satırlarına bak."; exit 1; fi
