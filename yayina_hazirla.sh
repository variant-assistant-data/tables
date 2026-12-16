#!/usr/bin/env bash
# Üretilen bir tabloyu yayın klasörüne koyar ve eklentinin okuduğu dosya listesini (manifest.json) yazar.
#
#   bash yayina_hazirla.sh <tablo adı: gnomad | missense> <tablo klasörü> <yayın klasörü>
#
# Sonuç:  <yayın>/<tablo adı>/manifest.json  ve  <yayın>/<tablo adı>/<sürüm>/<dosyalar>
# Sürüm, tablonun üretildiği gündür. Eksik ya da bozuk dosya varsa hiçbir şey yazılmaz.
set -euo pipefail

AD="${1:?Kullanım: bash yayina_hazirla.sh <tablo adı> <tablo klasörü> <yayın klasörü>}"
TABLO="${2:?Kullanım: bash yayina_hazirla.sh <tablo adı> <tablo klasörü> <yayın klasörü>}"
SITE="${3:?Kullanım: bash yayina_hazirla.sh <tablo adı> <tablo klasörü> <yayın klasörü>}"

case "$AD" in
  gnomad)   DOSYALAR="$(printf 'chr%s.tsv.gz ' {1..22} X Y) iyi_kapsama.bed.gz surum.json" ;;
  missense) DOSYALAR="$(for k in {1..22} X Y; do printf 'chr%s.tsv.gz chr%s.blok.tsv ' $k $k; done) nmd_kacis.bed.gz surum.json" ;;
  *) echo "HATA: bilinmeyen tablo adı: $AD"; exit 1 ;;
esac

for f in $DOSYALAR; do
  [ -s "$TABLO/$f" ] || { echo "HATA: $f yok. Tablo üretimi bitmemiş olabilir."; exit 1; }
  case "$f" in *.gz) gzip -t "$TABLO/$f" || { echo "HATA: $f bozuk."; exit 1; } ;; esac
done

surum="$(sed -n 's/.*"uretim":"\([0-9-]*\)T.*/\1/p' "$TABLO/surum.json")"
kaynak="$(sed -n 's/.*"kaynak":"\([^"]*\)".*/\1/p' "$TABLO/surum.json")"
[ -n "$surum" ] && [ -n "$kaynak" ] || { echo "HATA: surum.json okunamadı."; exit 1; }

mkdir -p "$SITE/$AD"
rm -rf "${SITE:?}/$AD/"*        # eski sürüm kalırsa 1 GB'lık site sınırı dolar
mkdir "$SITE/$AD/$surum"
touch "$SITE/.nojekyll"          # GitHub Pages dosyaları olduğu gibi sunsun

liste=""
for f in $DOSYALAR; do
  cp "$TABLO/$f" "$SITE/$AD/$surum/$f"
  boyut="$(wc -c < "$TABLO/$f" | tr -d ' ')"
  ozet="$(sha256sum < "$TABLO/$f" | cut -d' ' -f1)"
  liste="$liste${liste:+,}
  {\"name\":\"$f\",\"sizeBytes\":$boyut,\"sha256\":\"$ozet\"}"
done
printf '{"version":"%s","source":"%s","files":[%s\n]}\n' "$surum" "$kaynak" "$liste" > "$SITE/$AD/manifest.json"
echo "Hazır: $AD/$surum, $(du -sh "$SITE/$AD" | cut -f1)"
