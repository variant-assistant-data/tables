#!/usr/bin/env bash
# AlphaMissense ve REVEL skorlarından eklentinin missense tablosunu üretir. GitHub'da .github/workflows/missense.yml
# çalıştırır; Linux ya da Cloud Shell'de elle de çalışır.
#
#   bash missense_tablo_uret.sh <çıktı klasörü> ["chr21 chrY"]
#
# İkinci değer verilmezse bütün kromozomlar üretilir. Kurallar şartname paketindeki patojenite_tablo_uret.sh ile
# aynıdır. Farkları:
#   - Kaynak dosyalar önce diske iner ve bütünlükleri kontrol edilir. Yarım inen dosyayla tablo üretilmez.
#   - Bir kromozomda hiç satır çıkmazsa iş hatayla durur (paketteki betik o kromozomu atlayıp devam ediyordu).
#
# Kaynaklar (Google Cloud'da herkese açık, hesap gerekmez):
#   AlphaMissense hg38 (CC BY 4.0, 643 MB)
#   REVEL v1.3 (ticari olmayan kullanım serbest, 679 MB), gnomAD'in kopyası
#
# Çıktı, kromozom başına:
#   chrN.tsv.gz    Başlık yok, pozisyona göre sıralı, sekmeyle ayrılmış 5 sütun:
#                  pozisyon farkı, REF, ALT, AlphaMissense × 1000, REVEL × 1000 (boşsa o aracın skoru yok)
#                  Dosya, 100 kb'lik blokların ayrı ayrı sıkıştırılıp art arda eklenmesinden oluşur.
#                  Her bloğun ilk satırında pozisyon farkı yerine gerçek pozisyon yazar.
#   chrN.blok.tsv  Blok dizini: blok numarası (pozisyon / 100000), bayt başlangıcı, bayt uzunluğu, satır sayısı
# Aynı varyant için birden fazla skor varsa (örtüşen genler, farklı transkriptler) en yükseği yazılır.
set -euo pipefail
export LC_ALL=C

CIKTI="${1:?Kullanım: bash missense_tablo_uret.sh <çıktı klasörü> [kromozomlar]}"
KROMOZOMLAR="${2:-$(printf 'chr%s ' {1..22} X Y)}"
BLOK_BOYU=100000
AM_ADRES="${AM_ADRES:-https://storage.googleapis.com/dm_alphamissense/AlphaMissense_hg38.tsv.gz}"
REVEL_ADRES="${REVEL_ADRES:-https://storage.googleapis.com/gcp-public-data--gnomad/resources/grch38/in_silico_predictors/revel-v1.3_all_chromosomes_with_transcript_ids.csv.bgz}"

G="$CIKTI/gecici"
mkdir -p "$G"

# Kaynağı indirir. Yarıda kalırsa kaldığı yerden 3 kez dener, sonunda dosyanın sağlam olduğunu kontrol eder.
indir() {
  local adres="$1" dosya="$2"
  if [ -s "$dosya" ] && gzip -t "$dosya" 2>/dev/null; then echo "$dosya zaten inmiş"; return; fi
  for deneme in 1 2 3; do
    if curl -sSfL -C - --retry 3 -o "$dosya" "$adres" && gzip -t "$dosya"; then
      echo "$dosya indi: $(du -h "$dosya" | cut -f1)"
      return
    fi
    echo "$dosya indirilemedi ya da bozuk ($deneme. deneme)"
    rm -f "$dosya"
  done
  echo "HATA: $adres indirilemedi"
  exit 1
}

AM="$G/alphamissense.tsv.gz"
REVEL="$G/revel.csv.bgz"
indir "$AM_ADRES" "$AM"
indir "$REVEL_ADRES" "$REVEL"
rm -f "$G"/*.ham
SECILI=" $KROMOZOMLAR "

# 1) AlphaMissense'i kromozomlara böl. Satır: pozisyon, ref, alt, kaynak (A), skor × 1000
echo "AlphaMissense okunuyor..."
gzip -dc "$AM" | awk -F'\t' -v secili="$SECILI" -v g="$G" '
  /^#/ { next }
  index(secili, " " $1 " ") { printf "%s\t%s\t%s\tA\t%d\n", $2, $3, $4, $9 * 1000 + 0.5 >> (g "/" $1 ".ham") }'

# 2) REVEL: GRCh38 pozisyonu olmayan satırlar (".") atlanır. Satır: pozisyon, ref, alt, kaynak (R), skor × 1000
echo "REVEL okunuyor..."
gzip -dc "$REVEL" | awk -F',' -v secili="$SECILI" -v g="$G" '
  NR == 1 || $3 == "." { next }
  index(secili, " chr" $1 " ") { printf "%s\t%s\t%s\tR\t%d\n", $3, $4, $5, $8 * 1000 + 0.5 >> (g "/chr" $1 ".ham") }'

# 3) Her kromozomu sırala, aynı varyantın skorlarını birleştir, 100 kb'lik bloklara böl, her bloğu ayrı sıkıştır
toplam=0
for k in $KROMOZOMLAR; do
  [ -s "$G/$k.ham" ] || { echo "HATA: $k için kaynakta satır yok"; exit 1; }
  rm -f "$G/$k".b.*
  sort -T "$G" -k1,1n -k2,2 -k3,3 "$G/$k.ham" \
  | awk -F'\t' -v on="$G/$k.b." -v blokboy="$BLOK_BOYU" 'BEGIN { OFS = "\t"; anahtar = ""; blok = -1; dosya = "" }
      function yaz(   b) {
        if (anahtar == "") return
        b = int(p / blokboy)
        if (b != blok) { if (dosya != "") close(dosya); blok = b; dosya = sprintf("%s%05d", on, b); onceki = 0 }
        print p - onceki, r, a, am, rv > dosya
        onceki = p
      }
      { yeni = $1 SUBSEP $2 SUBSEP $3
        if (yeni != anahtar) { yaz(); anahtar = yeni; p = $1; r = $2; a = $3; am = ""; rv = "" }
        if ($4 == "A" && (am == "" || $5 > am + 0)) am = $5
        if ($4 == "R" && (rv == "" || $5 > rv + 0)) rv = $5 }
      END { yaz() }'

  : > "$CIKTI/$k.tsv.gz"
  : > "$CIKTI/$k.blok.tsv"
  ofs=0
  for b in "$G/$k".b.*; do
    n=$(wc -l < "$b" | tr -d ' ')
    gzip -9 -c "$b" > "$b.gz"
    boy=$(wc -c < "$b.gz" | tr -d ' ')
    cat "$b.gz" >> "$CIKTI/$k.tsv.gz"
    printf '%d\t%d\t%d\t%d\n' "$((10#${b##*.}))" "$ofs" "$boy" "$n" >> "$CIKTI/$k.blok.tsv"
    ofs=$((ofs + boy))
    rm -f "$b" "$b.gz"
  done
  rm -f "$G/$k.ham"
  gzip -t "$CIKTI/$k.tsv.gz"
  satir=$(awk '{ s += $4 } END { print s }' "$CIKTI/$k.blok.tsv")
  toplam=$((toplam + satir))
  echo "$k bitti: $satir varyant, $(wc -l < "$CIKTI/$k.blok.tsv" | tr -d ' ') blok, $(du -k "$CIKTI/$k.tsv.gz" | cut -f1) KB"
done

rm -rf "$G"
echo "Tamamlandı: $toplam varyant, $(du -sh "$CIKTI" | cut -f1)"
