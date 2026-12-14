#!/usr/bin/env bash
# =============================================================================
#  Dosya Arama Motoru
#  Dizin, uzantı, ad, boyut veya içerikte geçen kelimeye göre arama yapan
#  menülü Bash aracı.
#
#  Kullanım:  ./dosya_arama.sh [başlangıç_dizini]
# =============================================================================

# ---------------------------- Renkler ----------------------------------------
if [[ -t 1 ]]; then
    KIRMIZI=$'\e[31m'; YESIL=$'\e[32m'; SARI=$'\e[33m'
    MAVI=$'\e[34m';    CYAN=$'\e[36m';  KALIN=$'\e[1m'; SIFIR=$'\e[0m'
else
    KIRMIZI=""; YESIL=""; SARI=""; MAVI=""; CYAN=""; KALIN=""; SIFIR=""
fi

# ---------------------------- Global değişkenler -----------------------------
ARAMA_DIZINI="${1:-.}"     # Aramanın yapılacağı dizin
SONUCLAR=()                # Son aramanın sonuçları (dosya yolları)
SON_ARAMA=""               # Son aramanın açıklaması

# ---------------------------- Yardımcı fonksiyonlar --------------------------
hata()  { echo "${KIRMIZI}[HATA]${SIFIR} $*" >&2; }
bilgi() { echo "${CYAN}[i]${SIFIR} $*"; }

devam_et() {
    echo
    read -rp "Devam etmek için Enter'a basın..." _
}

# Bayt değerini okunabilir biçime çevirir: 1536 -> 1.5K
okunur_boyut() {
    awk -v b="$1" 'BEGIN {
        split("B K M G T", u, " "); i = 1
        while (b >= 1024 && i < 5) { b /= 1024; i++ }
        if (i == 1) printf "%d%s", b, u[i]; else printf "%.1f%s", b, u[i]
    }'
}

# "10K", "5M", "1G", "300" gibi girdileri bayta çevirir. Geçersizse 1 döner.
bayta_cevir() {
    local girdi="${1^^}"           # büyük harfe çevir
    girdi="${girdi%B}"             # sondaki B'yi at (10MB -> 10M)
    if [[ ! "$girdi" =~ ^([0-9]+)([KMG]?)$ ]]; then
        return 1
    fi
    local sayi="${BASH_REMATCH[1]}" birim="${BASH_REMATCH[2]}"
    case "$birim" in
        K) echo $(( sayi * 1024 )) ;;
        M) echo $(( sayi * 1024 * 1024 )) ;;
        G) echo $(( sayi * 1024 * 1024 * 1024 )) ;;
        *) echo "$sayi" ;;
    esac
}

# Dosya boyutunu bayt olarak verir (Linux ve BSD/macOS uyumlu)
dosya_boyutu() {
    stat -c %s "$1" 2>/dev/null || stat -f %z "$1" 2>/dev/null || echo 0
}

# -----------------------------------------------------------------------------
#  Çekirdek arama fonksiyonu
#  Parametreler (boş bırakılanlar filtre olarak kullanılmaz):
#    $1 = ad deseni    $2 = uzantı    $3 = min bayt    $4 = max bayt
#    $5 = içerik kelimesi
# -----------------------------------------------------------------------------
ara() {
    local ad="$1" uzanti="$2" min="$3" max="$4" kelime="$5"
    local -a find_args=("$ARAMA_DIZINI" -type f)

    [[ -n "$ad"     ]] && find_args+=(-iname "*${ad}*")
    [[ -n "$uzanti" ]] && find_args+=(-iname "*.${uzanti#.}")
    # 'c' son eki = bayt; find'ın K/M yuvarlama sorununu önler
    [[ -n "$min"    ]] && find_args+=(-size "+$(( min - 1 ))c")
    [[ -n "$max"    ]] && find_args+=(-size "-$(( max + 1 ))c")

    SONUCLAR=()
    local dosya
    if [[ -n "$kelime" ]]; then
        # find sonuçlarını grep'e ver: -l eşleşen dosya adı, -I ikili dosyaları atla,
        # -i büyük/küçük harf duyarsız, -F kelimeyi düz metin olarak ara
        while IFS= read -r -d '' dosya; do
            SONUCLAR+=("$dosya")
        done < <(find "${find_args[@]}" -print0 2>/dev/null \
                 | xargs -0 -r grep -lIiF --null -- "$kelime" 2>/dev/null)
    else
        while IFS= read -r -d '' dosya; do
            SONUCLAR+=("$dosya")
        done < <(find "${find_args[@]}" -print0 2>/dev/null)
    fi
}

# Sonuçları tablo halinde gösterir
sonuclari_goster() {
    local kelime="$1"
    echo
    echo "${KALIN}Arama:${SIFIR} $SON_ARAMA"
    echo "${KALIN}Dizin:${SIFIR} $ARAMA_DIZINI"
    echo "------------------------------------------------------------"

    if (( ${#SONUCLAR[@]} == 0 )); then
        echo "${SARI}Hiç sonuç bulunamadı.${SIFIR}"
        return
    fi

    local i=1 dosya
    for dosya in "${SONUCLAR[@]}"; do
        printf "%s%4d)%s %8s  %s\n" "$MAVI" "$i" "$SIFIR" \
               "$(okunur_boyut "$(dosya_boyutu "$dosya")")" "$dosya"
        # İçerik aramasıysa eşleşen ilk 3 satırı göster
        if [[ -n "$kelime" ]]; then
            grep -niF -m 3 -- "$kelime" "$dosya" 2>/dev/null \
                | sed "s/^/          ${YESIL}satır ${SIFIR}/"
        fi
        (( i++ ))
    done
    echo "------------------------------------------------------------"
    echo "${YESIL}Toplam ${#SONUCLAR[@]} dosya bulundu.${SIFIR}"
}

# ---------------------------- Menü işlemleri ---------------------------------
dizin_degistir() {
    read -rp "Yeni arama dizini: " yeni
    yeni="${yeni/#\~/$HOME}"        # ~ işaretini ev dizinine çevir
    if [[ -d "$yeni" ]]; then
        ARAMA_DIZINI="$yeni"
        bilgi "Arama dizini: $ARAMA_DIZINI"
    else
        hata "'$yeni' bir dizin değil veya mevcut değil."
    fi
}

ada_gore_ara() {
    read -rp "Dosya adında geçen ifade: " ad
    [[ -z "$ad" ]] && { hata "Boş ifade girilemez."; return; }
    SON_ARAMA="Ad içeriyor: '$ad'"
    ara "$ad" "" "" "" ""
    sonuclari_goster
}

uzantiya_gore_ara() {
    read -rp "Uzantı (örn: txt, sh, pdf): " uz
    uz="${uz#.}"
    [[ -z "$uz" ]] && { hata "Uzantı girilmedi."; return; }
    SON_ARAMA="Uzantı: .$uz"
    ara "" "$uz" "" "" ""
    sonuclari_goster
}

boyuta_gore_ara() {
    echo "  1) Belirli boyuttan BÜYÜK"
    echo "  2) Belirli boyuttan KÜÇÜK"
    echo "  3) İki boyut ARASINDA"
    read -rp "Seçim: " s
    echo "Birimler: B (bayt), K, M, G   örn: 500K, 10M, 2G"

    local min="" max="" g
    case "$s" in
        1) read -rp "En az: " g;  min=$(bayta_cevir "$g") || { hata "Geçersiz boyut."; return; }
           SON_ARAMA="Boyut >= $g" ;;
        2) read -rp "En çok: " g; max=$(bayta_cevir "$g") || { hata "Geçersiz boyut."; return; }
           SON_ARAMA="Boyut <= $g" ;;
        3) read -rp "En az: " g;  min=$(bayta_cevir "$g") || { hata "Geçersiz boyut."; return; }
           local g2
           read -rp "En çok: " g2; max=$(bayta_cevir "$g2") || { hata "Geçersiz boyut."; return; }
           (( min > max )) && { hata "Alt sınır üst sınırdan büyük olamaz."; return; }
           SON_ARAMA="Boyut $g - $g2 arası" ;;
        *) hata "Geçersiz seçim."; return ;;
    esac
    ara "" "" "$min" "$max" ""
    sonuclari_goster
}

icerige_gore_ara() {
    read -rp "Dosya içinde aranacak kelime: " kelime
    [[ -z "$kelime" ]] && { hata "Boş kelime girilemez."; return; }
    SON_ARAMA="İçerikte geçen: '$kelime'"
    ara "" "" "" "" "$kelime"
    sonuclari_goster "$kelime"
}

gelismis_ara() {
    echo "${SARI}Kullanmak istemediğiniz filtreleri boş bırakın.${SIFIR}"
    local ad uz gmin gmax kelime min="" max=""
    read -rp "Ad içeriyor     : " ad
    read -rp "Uzantı          : " uz
    read -rp "En az boyut     : " gmin
    read -rp "En çok boyut    : " gmax
    read -rp "İçerikte kelime : " kelime

    if [[ -n "$gmin" ]]; then min=$(bayta_cevir "$gmin") || { hata "Geçersiz en az boyut."; return; }; fi
    if [[ -n "$gmax" ]]; then max=$(bayta_cevir "$gmax") || { hata "Geçersiz en çok boyut."; return; }; fi

    SON_ARAMA="Gelişmiş ->"
    [[ -n "$ad"     ]] && SON_ARAMA+=" ad:'$ad'"
    [[ -n "$uz"     ]] && SON_ARAMA+=" uzantı:.${uz#.}"
    [[ -n "$gmin"   ]] && SON_ARAMA+=" min:$gmin"
    [[ -n "$gmax"   ]] && SON_ARAMA+=" max:$gmax"
    [[ -n "$kelime" ]] && SON_ARAMA+=" içerik:'$kelime'"

    ara "$ad" "$uz" "$min" "$max" "$kelime"
    sonuclari_goster "$kelime"
}

sonuclari_kaydet() {
    if (( ${#SONUCLAR[@]} == 0 )); then
        hata "Kaydedilecek sonuç yok. Önce bir arama yapın."
        return
    fi
    local varsayilan="arama_sonuc_$(date +%Y%m%d_%H%M%S).txt" dosya
    read -rp "Dosya adı [$varsayilan]: " dosya
    dosya="${dosya:-$varsayilan}"
    {
        echo "# Dosya Arama Motoru - Sonuç Raporu"
        echo "# Tarih : $(date '+%d.%m.%Y %H:%M:%S')"
        echo "# Dizin : $ARAMA_DIZINI"
        echo "# Arama : $SON_ARAMA"
        echo "# Toplam: ${#SONUCLAR[@]} dosya"
        echo
        printf '%s\n' "${SONUCLAR[@]}"
    } > "$dosya" && bilgi "Sonuçlar '$dosya' dosyasına kaydedildi."
}

sonuc_dosyasi_ac() {
    if (( ${#SONUCLAR[@]} == 0 )); then
        hata "Önce bir arama yapın."
        return
    fi
    read -rp "Görüntülenecek dosyanın numarası: " n
    if [[ "$n" =~ ^[0-9]+$ ]] && (( n >= 1 && n <= ${#SONUCLAR[@]} )); then
        less -- "${SONUCLAR[n-1]}" 2>/dev/null || cat -- "${SONUCLAR[n-1]}"
    else
        hata "Geçersiz numara."
    fi
}

# ---------------------------- Ana menü ---------------------------------------
menu_goster() {
    clear
    echo "${KALIN}${MAVI}"
    echo "  ╔══════════════════════════════════════════╗"
    echo "  ║          DOSYA ARAMA MOTORU              ║"
    echo "  ╚══════════════════════════════════════════╝${SIFIR}"
    echo "  Arama dizini: ${YESIL}$ARAMA_DIZINI${SIFIR}"
    echo
    echo "   1) Arama dizinini değiştir"
    echo "   2) Ada göre ara"
    echo "   3) Uzantıya göre ara"
    echo "   4) Boyuta göre ara"
    echo "   5) İçerikte geçen kelimeye göre ara"
    echo "   6) Gelişmiş arama (filtreleri birleştir)"
    echo "   7) Son sonuçlardan bir dosyayı görüntüle"
    echo "   8) Son sonuçları dosyaya kaydet"
    echo "   0) Çıkış"
    echo
}

main() {
    if [[ ! -d "$ARAMA_DIZINI" ]]; then
        hata "'$ARAMA_DIZINI' geçerli bir dizin değil."
        exit 1
    fi

    while true; do
        menu_goster
        read -rp "Seçiminiz: " secim
        case "$secim" in
            1) dizin_degistir ;;
            2) ada_gore_ara ;;
            3) uzantiya_gore_ara ;;
            4) boyuta_gore_ara ;;
            5) icerige_gore_ara ;;
            6) gelismis_ara ;;
            7) sonuc_dosyasi_ac ;;
            8) sonuclari_kaydet ;;
            0) echo "Güle güle!"; exit 0 ;;
            *) hata "Geçersiz seçim: '$secim'" ;;
        esac
        devam_et
    done
}

main
