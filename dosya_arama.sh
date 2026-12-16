#!/bin/bash
# =============================================================
#  DOSYA ARAMA MOTORU
#  Menüden seçim yaparak dosya arayan basit bir Bash programı.
#  Kullanım:  ./dosya_arama.sh [aranacak_dizin]
# =============================================================

DIZIN="${1:-.}"    # Aranacak dizin. Parametre verilmezse bulunduğumuz dizin (.) kullanılır
SONUCLAR=()        # Bulunan dosyaları tutacağımız boş bir dizi (liste)


# -------------------------------------------------------------
# Sonuçları ekrana numaralı şekilde yazar
# -------------------------------------------------------------
sonuclari_goster() {
    if [ ${#SONUCLAR[@]} -eq 0 ]; then              # ${#SONUCLAR[@]} = dizideki eleman sayısı. 0 ise:
        echo "Hiç sonuç bulunamadı."
        return                                      # Fonksiyondan çık
    fi

    echo "----------------------------------------"
    for i in "${!SONUCLAR[@]}"; do                  # Dizideki her eleman için döngü (i = 0, 1, 2 ...)
        boyut=$(du -h "${SONUCLAR[$i]}" | cut -f1)  # du -h: dosya boyutunu okunur yazar (4.0K gibi), cut: sadece boyutu alır
        echo "$((i + 1))) [$boyut] ${SONUCLAR[$i]}" # Numara, boyut ve dosya yolunu yaz (numara 1'den başlasın diye +1)
    done
    echo "----------------------------------------"
    echo "Toplam ${#SONUCLAR[@]} dosya bulundu."
}


# -------------------------------------------------------------
# 1) Arama dizinini değiştirir
# -------------------------------------------------------------
dizin_degistir() {
    read -p "Yeni dizin: " yeni                     # Kullanıcıdan dizin adını al
    if [ -d "$yeni" ]; then                         # -d: böyle bir dizin var mı?
        DIZIN="$yeni"                               # Varsa arama dizini olarak ayarla
        echo "Arama dizini artık: $DIZIN"
    else
        echo "Hata: '$yeni' diye bir dizin yok."
    fi
}


# -------------------------------------------------------------
# 2) Dosya adına göre arar
# -------------------------------------------------------------
ada_gore_ara() {
    read -p "Dosya adında geçen kelime: " ad
    # find    : dosya arar
    # -type f : sadece dosyalar (klasörler değil)
    # -iname  : ada göre arar, büyük/küçük harf fark etmez. * = önü ve arkası ne olursa olsun
    # 2>/dev/null : "izin yok" gibi hata mesajlarını gizler
    # mapfile -t  : çıkan her satırı SONUCLAR dizisine bir eleman olarak koyar
    mapfile -t SONUCLAR < <(find "$DIZIN" -type f -iname "*$ad*" 2>/dev/null)
    sonuclari_goster
}


# -------------------------------------------------------------
# 3) Dosya uzantısına göre arar (txt, sh, pdf ...)
# -------------------------------------------------------------
uzantiya_gore_ara() {
    read -p "Uzantı (örn: txt): " uzanti
    mapfile -t SONUCLAR < <(find "$DIZIN" -type f -iname "*.$uzanti" 2>/dev/null)   # Adı ".uzanti" ile bitenler
    sonuclari_goster
}


# -------------------------------------------------------------
# 4) Dosya boyutuna göre arar
# -------------------------------------------------------------
boyuta_gore_ara() {
    echo "1) Belirtilen boyuttan BÜYÜK dosyalar"
    echo "2) Belirtilen boyuttan KÜÇÜK dosyalar"
    read -p "Seçim: " secim
    read -p "Boyut (KB olarak, örn: 100): " kb

    if [ "$secim" = "1" ]; then
        isaret="+"                                  # find'da + işareti "büyük" demektir
    elif [ "$secim" = "2" ]; then
        isaret="-"                                  # find'da - işareti "küçük" demektir
    else
        echo "Geçersiz seçim."
        return
    fi

    bayt=$((kb * 1024))                             # KB'ı bayta çevir (1 KB = 1024 bayt)
    mapfile -t SONUCLAR < <(find "$DIZIN" -type f -size "${isaret}${bayt}c" 2>/dev/null)   # c = bayt (örn: +102400c)
    sonuclari_goster
}


# -------------------------------------------------------------
# 5) Dosyaların içinde kelime arar
# -------------------------------------------------------------
icerige_gore_ara() {
    read -p "Aranacak kelime: " kelime
    # grep : dosyaların içinde metin arar
    # -r : alt klasörlere de bakar
    # -l : sadece kelimenin geçtiği dosyanın adını yazar
    # -I : resim, program gibi metin olmayan dosyaları atlar
    # -i : büyük/küçük harf fark etmez
    mapfile -t SONUCLAR < <(grep -rlIi -- "$kelime" "$DIZIN" 2>/dev/null)
    sonuclari_goster
}


# -------------------------------------------------------------
# 6) Kaydedilen sonuç dosyalarını listeler, seçileni açar
# -------------------------------------------------------------
dosya_goruntule() {
    if ! ls sonuclar_*.txt > /dev/null 2>&1; then   # Hiç kayıtlı dosya yoksa (ls hata verirse)
        echo "Henüz kaydedilmiş bir dosya yok. Önce 7 ile kaydedin."
        return
    fi

    echo "Kaydedilen dosyalar:"
    ls sonuclar_*.txt                               # sonuclar_ ile başlayan .txt dosyalarını listele

    read -e -p "Açmak istediğiniz dosyanın adı: " dosya   # -e: Tab tuşuyla dosya adını tamamlayabilirsiniz
    if [ -f "$dosya" ]; then                        # -f: böyle bir dosya var mı?
        echo "----------------------------------------"
        cat "$dosya"                                # cat: dosyanın içini ekrana yazar
        echo "----------------------------------------"
        read -p "Menüye dönmek için Enter'a basın..."   # Kullanıcı okuyana kadar bekle
    else
        echo "Hata: '$dosya' diye bir dosya yok."
    fi
}


# -------------------------------------------------------------
# 7) Sonuçları bir dosyaya kaydeder
# -------------------------------------------------------------
sonuclari_kaydet() {
    if [ ${#SONUCLAR[@]} -eq 0 ]; then
        echo "Kaydedilecek sonuç yok. Önce bir arama yapın."
        return
    fi

    dosya="sonuclar_$(date +%Y%m%d_%H%M%S).txt"     # Tarih ve saatli dosya adı (örn: sonuclar_20261216_143000.txt)
    printf "%s\n" "${SONUCLAR[@]}" > "$dosya"       # Her sonucu bir satıra yaz. > : çıktıyı dosyaya kaydeder
    echo "Sonuçlar '$dosya' dosyasına kaydedildi."
}


# =============================================================
#  ANA PROGRAM
# =============================================================
if [ ! -d "$DIZIN" ]; then                          # Verilen dizin yoksa programı bitir
    echo "Hata: '$DIZIN' geçerli bir dizin değil."
    exit 1
fi

while true; do                                      # Kullanıcı 0 seçene kadar menüyü tekrar tekrar göster
    echo
    echo "========== DOSYA ARAMA MOTORU =========="
    echo "Arama dizini: $DIZIN"
    echo "1) Arama dizinini değiştir"
    echo "2) Ada göre ara"
    echo "3) Uzantıya göre ara"
    echo "4) Boyuta göre ara"
    echo "5) İçerikte geçen kelimeye göre ara"
    echo "6) Kaydedilen dosyaları görüntüle"
    echo "7) Sonuçları dosyaya kaydet"
    echo "0) Çıkış"
    read -p "Seçiminiz: " secim                     # Kullanıcının seçimini al

    case $secim in                                  # Seçime göre ilgili fonksiyonu çalıştır
        1) dizin_degistir ;;
        2) ada_gore_ara ;;
        3) uzantiya_gore_ara ;;
        4) boyuta_gore_ara ;;
        5) icerige_gore_ara ;;
        6) dosya_goruntule ;;
        7) sonuclari_kaydet ;;
        0) echo "Güle güle!"; exit 0 ;;             # exit: programı bitirir
        *) echo "Geçersiz seçim!" ;;                # * : yukarıdakilerin hiçbiri değilse
    esac
done
