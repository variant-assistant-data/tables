#!/usr/bin/env python3
"""GENCODE GTF dosyasından MANE Select transkriptleri için "NMD'den kaçış bölgesi" dosyasını üretir.

Kural (Abou Tayoun ve ark. 2018, ClinGen PVS1 karar ağacı): erken durdurma kodonu transkriptin son ekzonunda ya da
sondan bir önceki ekzonun son 50 nükleotidindeyse mRNA'nın NMD ile yıkılması beklenmez. Tek ekzonlu genlerde bütün
ekzon kaçış bölgesidir. Kurallar şartname paketindeki nmd_bolge_uret.py ile aynıdır.

Kullanım: python3 nmd_bolge_uret.py gencode.v49.annotation.gtf.gz nmd_kacis.bed.gz
Çıktı:    kromozom, başlangıç (0 tabanlı), bitiş, gen sembolü, transkript, zincir (BED, pozisyona göre sıralı)
"""
import collections
import gzip
import re
import sys

gtf, cikti = sys.argv[1], sys.argv[2]
ekzonlar = collections.defaultdict(list)  # transkript -> [(başlangıç, bitiş)]
bilgi = {}
with gzip.open(gtf, "rt") as f:
    for satir in f:
        if satir.startswith("#"):
            continue
        a = satir.rstrip("\n").split("\t")
        if a[2] != "exon" or 'tag "MANE_Select"' not in a[8]:
            continue
        transkript = re.search(r'transcript_id "([^"]+)"', a[8]).group(1)
        gen = re.search(r'gene_name "([^"]+)"', a[8]).group(1)
        ekzonlar[transkript].append((int(a[3]), int(a[4])))  # GTF: 1 tabanlı, iki uç dahil
        bilgi[transkript] = (a[0], a[6], gen)

satirlar = []
for transkript, ex in ekzonlar.items():
    kromozom, zincir, gen = bilgi[transkript]
    ex.sort()
    if zincir == "-":
        ex = ex[::-1]  # transkript yönüne çevir
    son = ex[-1]
    satirlar.append((kromozom, son[0] - 1, son[1], gen, transkript, zincir))
    if len(ex) >= 2:
        b, e = ex[-2]
        if zincir == "+":
            satirlar.append((kromozom, max(b, e - 49) - 1, e, gen, transkript, zincir))  # son 50 nt: 3' ucu
        else:
            satirlar.append((kromozom, b - 1, min(e, b + 49), gen, transkript, zincir))

sira = {f"chr{c}": i for i, c in enumerate(list(range(1, 23)) + ["X", "Y", "M"])}
satirlar.sort(key=lambda s: (sira.get(s[0], 99), s[1]))
if len(ekzonlar) < 19000:
    sys.exit(f"HATA: yalnızca {len(ekzonlar)} MANE Select transkripti bulundu, dosya eksik olabilir")
with gzip.open(cikti, "wt", compresslevel=9) as f:
    for s in satirlar:
        f.write("\t".join(map(str, s)) + "\n")
print(f"{len(ekzonlar)} MANE Select transkripti, {len(satirlar)} aralık yazıldı: {cikti}")
