#!/usr/bin/env bash
# Üretilen gnomAD tablosunu yayın klasörüne koyar ve eklentinin okuduğu dosya listesini (manifest.json) yazar.
#
#   bash yayina_hazirla.sh <tablo klasörü> <yayın deposunun klasörü>
#
# Sonuç:  <depo>/gnomad/manifest.json  ve  <depo>/gnomad/<sürüm>/<dosyalar>
# Sürüm, tablonun üretildiği gündür. Eksik ya da bozuk dosya varsa hiçbir şey yazılmaz.
set -euo pipefail

TABLO="${1:?Kullanım: bash yayina_hazirla.sh <tablo klasörü> <yayın deposunun klasörü>}"
DEPO="${2:?Kullanım: bash yayina_hazirla.sh <tablo klasörü> <yayın deposunun klasörü>}"
DOSYALAR="$(printf 'chr%s.tsv.gz ' {1..22} X Y) iyi_kapsama.bed.gz surum.json"

for f in $DOSYALAR; do
  [ -s "$TABLO/$f" ] || { echo "HATA: $f yok. Tablo üretimi bitmemiş olabilir."; exit 1; }
  case "$f" in *.gz) gzip -t "$TABLO/$f" || { echo "HATA: $f bozuk."; exit 1; } ;; esac
done

surum="$(sed -n 's/.*"uretim":"\([0-9-]*\)T.*/\1/p' "$TABLO/surum.json")"
kaynak="$(sed -n 's/.*"kaynak":"\([^"]*\)".*/\1/p' "$TABLO/surum.json")"
[ -n "$surum" ] && [ -n "$kaynak" ] || { echo "HATA: surum.json okunamadı."; exit 1; }

mkdir -p "$DEPO/gnomad"
rm -rf "${DEPO:?}/gnomad/"*        # eski sürüm kalırsa 1 GB'lık site sınırı dolar
mkdir "$DEPO/gnomad/$surum"
touch "$DEPO/.nojekyll"            # GitHub Pages dosyaları olduğu gibi sunsun

liste=""
for f in $DOSYALAR; do
  cp "$TABLO/$f" "$DEPO/gnomad/$surum/$f"
  boyut="$(wc -c < "$TABLO/$f" | tr -d ' ')"
  ozet="$(sha256sum < "$TABLO/$f" | cut -d' ' -f1)"
  liste="$liste${liste:+,}
  {\"name\":\"$f\",\"sizeBytes\":$boyut,\"sha256\":\"$ozet\"}"
done
printf '{"version":"%s","source":"%s","files":[%s\n]}\n' "$surum" "$kaynak" "$liste" > "$DEPO/gnomad/manifest.json"
echo "Hazır: gnomad/$surum, $(du -sh "$DEPO/gnomad" | cut -f1)"
