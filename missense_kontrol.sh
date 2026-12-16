#!/usr/bin/env bash
# Üretilen missense tablosunda bilinen varyantları arar. Değerler şartnamenin ölçümüyle aynı olmalı.
#
#   bash missense_kontrol.sh <tablo klasörü>
#
# Tablodan tek bir varyantı okumak, eklentinin yaptığı gibi yapılır: blok dizininden bloğun yeri bulunur,
# yalnızca o bayt aralığı açılır, pozisyon farkları toplanır.
set -euo pipefail

TABLO="${1:?Kullanım: bash missense_kontrol.sh <tablo klasörü>}"

# kromozom pozisyon ref alt → "AlphaMissense×1000 REVEL×1000"
oku() {
  local k="$1" pos="$2" ref="$3" alt="$4" blok bas uzun
  blok=$((pos / 100000))
  read -r bas uzun < <(awk -v b="$blok" '$1 == b { print $2, $3 }' "$TABLO/$k.blok.tsv")
  [ -n "${bas:-}" ] || { echo "yok"; return; }
  dd if="$TABLO/$k.tsv.gz" iflag=skip_bytes,count_bytes skip="$bas" count="$uzun" bs=1M status=none | gzip -dc \
    | awk -F'\t' -v p="$pos" -v r="$ref" -v a="$alt" '{ x += $1 } x == p && $2 == r && $3 == a { print $4, $5; f = 1 } END { if (!f) print "yok" }'
}

hata=0
kontrol() {
  local ad="$1" beklenen="$2" bulunan
  bulunan="$(oku "${@:3}")"
  if [ "$bulunan" = "$beklenen" ]; then echo "DOĞRU  $ad: $bulunan"; else echo "YANLIŞ $ad: beklenen $beklenen, bulunan $bulunan"; hata=1; fi
}

# CBS p.Ile278Thr, homosistinürinin en sık patojen varyantı (şartname §3.4): AlphaMissense 0,159, REVEL 0,740
kontrol "CBS p.Ile278Thr" "159 740" chr21 43063074 A G
# Missense olmayan bir değişim tabloda olmamalı (aynı konumda ref ile aynı harf)
kontrol "olmayan değişim" "yok" chr21 43063074 A A
exit $hata
