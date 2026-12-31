#!/usr/bin/env bash
set -eu
cd -- "$(dirname -- "$0")"
work=$(mktemp -d .test.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT

case "${1:-metin}" in
  metin)
    printf '\357\273\277yaz "Merhaba dünya!"\r\nyaz "İkinci satır"\r\n' > "$work/program.lav"
    printf 'Merhaba dünya!\r\nİkinci satır\r\n' > "$work/beklenen"
    ./lav.exe "$work/program.lav" > "$work/cikti"
    cmp "$work/beklenen" "$work/cikti"
    printf 'yaz "iyi" metin\n' > "$work/hata.lav"
    if ./lav.exe "$work/hata.lav" > "$work/cikti" 2> "$work/hata"; then
      printf 'Geçersiz satır kabul edildi.\n' >&2; exit 1
    fi
    test ! -s "$work/cikti"
    test -s "$work/hata"
    ;;
  hesap)
    printf '# Bir örnek\nfiyat = 50\nadet = 3\nyaz fiyat * adet\nyaz 2 + 3 * 4\nyaz (2 + 3) * 4\nölçü = -13\nyaz ölçü / 5\nyaz 10 - 3 - 2\nfiyat = fiyat + 1\nyaz fiyat # yenilendi' > "$work/program.lav"
    printf '150\r\n14\r\n20\r\n-2\r\n5\r\n51\r\n' > "$work/beklenen"
    ./lav.exe "$work/program.lav" > "$work/cikti"
    cmp "$work/beklenen" "$work/cikti"
    for ifade in '1 / 0' 'bilinmeyen' '9223372036854775807 + 1' '(2 + 3' '3 4' '(-9223372036854775807 - 1) / -1' "$(printf '%080d' 0 | tr 0 '(')1"; do
      printf 'yaz %s\n' "$ifade" > "$work/hata.lav"
      if ./lav.exe "$work/hata.lav" > "$work/cikti" 2> "$work/hata"; then
        printf 'Geçersiz ifade kabul edildi: %s\n' "$ifade" >&2; exit 1
      else
        test "$?" -eq 1
      fi
      test ! -s "$work/cikti"
      test -s "$work/hata"
    done
    ;;
  *) exit 2;;
esac
printf 'Test geçti: %s\n' "${1:-metin}"