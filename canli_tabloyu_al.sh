#!/usr/bin/env bash
# Sitede şu an yayında olan bir tabloyu yayın klasörüne indirir.
#
#   bash canli_tabloyu_al.sh <tablo adı: gnomad | missense> <yayın klasörü>
#
# GitHub Pages her yayında bütün siteyi değiştirir. Bir tablo yeniden yayınlanırken öbürünün silinmemesi için
# öbürü önce canlı siteden alınır, boyutu ve SHA-256 özeti manifestle karşılaştırılır.
# Site açıldığı halde tablo sitede yoksa (ilk yayın) uyarı verip çıkar. Başka her hatada yayın durur: aksi halde
# öbür tablo sitede silinmiş olurdu.
set -euo pipefail

AD="${1:?Kullanım: bash canli_tabloyu_al.sh <tablo adı> <yayın klasörü>}"
SITE="${2:?Kullanım: bash canli_tabloyu_al.sh <tablo adı> <yayın klasörü>}"
ADRES="${TABLO_ADRESI:-https://variant-assistant-data.github.io/tables}"

mkdir -p "$SITE/$AD"
kod=$(curl -sSL --retry 3 -o "$SITE/$AD/manifest.json" -w '%{http_code}' "$ADRES/$AD/manifest.json")
if [ "$kod" = "404" ]; then
  # Site açılıyorsa tablo gerçekten yok demektir. Site de açılmıyorsa adres yanlıştır: yayın durur.
  curl -sSfL --retry 3 -o /dev/null "$ADRES/README.md" || { echo "HATA: site açılmıyor ($ADRES). Yayın durduruldu."; exit 1; }
  rm -rf "${SITE:?}/$AD"
  echo "UYARI: $AD sitede yok, yalnızca yeni tablo yayınlanacak."
  exit 0
fi
[ "$kod" = "200" ] || { echo "HATA: $AD/manifest.json alınamadı (HTTP $kod). Yayın durduruldu."; exit 1; }

# Manifestten sürümü ve dosya listesini oku: her satır "ad boyut özet"
surum=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version"])' "$SITE/$AD/manifest.json" | tr -d '\r')
python3 -c '
import json, sys
for f in json.load(open(sys.argv[1]))["files"]:
    print(f["name"], f["sizeBytes"], f["sha256"])' "$SITE/$AD/manifest.json" | tr -d '\r' > "$SITE/$AD/.liste"

mkdir -p "$SITE/$AD/$surum"
while read -r ad boyut ozet; do
  hedef="$SITE/$AD/$surum/$ad"
  curl -sSfL --retry 3 -o "$hedef" "$ADRES/$AD/$surum/$ad"
  [ "$(wc -c < "$hedef" | tr -d ' ')" = "$boyut" ] || { echo "HATA: $ad boyutu tutmuyor"; exit 1; }
  [ "$(sha256sum < "$hedef" | cut -d' ' -f1)" = "$ozet" ] || { echo "HATA: $ad özeti tutmuyor"; exit 1; }
done < "$SITE/$AD/.liste"
rm "$SITE/$AD/.liste"
echo "Canlı $AD tablosu alındı: sürüm $surum, $(du -sh "$SITE/$AD" | cut -f1)"
