format PE64 console
entry basla
include 'win64a.inc'

KAYNAK_SINIRI = 65536
DEGISKEN_SINIRI = 128

section '.text' code readable executable
basla:
    sub rsp, 72                  ; Windows x64 gölge alanı ve yığın argümanları
    mov [ana_yigin], rsp         ; iç içe ifadede hata olursa buraya dön
    mov ecx, -11
    call [GetStdHandle]
    mov [stdout], rax
    mov ecx, -12
    call [GetStdHandle]
    mov [stderr], rax
    call [GetCommandLineW]
    mov rcx, rax
    lea rdx, [argc]
    call [CommandLineToArgvW]
    test rax, rax
    jz kullanim_hatasi
    mov r12, rax
    cmp [argc], 2
    je .dosyayi_ac
    cmp [argc], 3
    jne kullanim_hatasi
    mov rcx, [rax+8]
    cmp dword [rcx], 002D002Dh   ; UTF-16LE: --web
    jne kullanim_hatasi
    cmp dword [rcx+4], 00650077h
    jne kullanim_hatasi
    cmp dword [rcx+8], 00000062h
    jne kullanim_hatasi
    mov [web_modu], 1
    add rax, 8
.dosyayi_ac:
    mov rcx, [rax+8]
    mov edx, 80000000h           ; GENERIC_READ
    mov r8d, 1                   ; FILE_SHARE_READ
    xor r9d, r9d
    mov qword [rsp+32], 3        ; OPEN_EXISTING
    mov qword [rsp+40], 80h       ; FILE_ATTRIBUTE_NORMAL
    mov qword [rsp+48], 0
    call [CreateFileW]
    mov r13, rax
    mov rcx, r12
    call [LocalFree]
    cmp r13, -1
    je dosya_hatasi
    mov rcx, r13
    lea rdx, [boyut]
    call [GetFileSizeEx]
    test eax, eax
    jz dosya_kapat_hata
    cmp [boyut], KAYNAK_SINIRI
    ja dosya_kapat_hata
    mov rcx, r13
    lea rdx, [kaynak]
    mov r8d, dword [boyut]
    lea r9, [okunan]
    mov qword [rsp+32], 0
    call [ReadFile]
    test eax, eax
    jz dosya_kapat_hata
    mov eax, [okunan]
    cmp rax, [boyut]
    jne dosya_kapat_hata
    mov rcx, r13
    call [CloseHandle]
    cmp [okunan], 0
    je kaynak_hazir
    mov ecx, 65001
    mov edx, 8                   ; UTF-8 doğrula (dönüştürmeden boyutu ölç)
    lea r8, [kaynak]
    mov r9d, [okunan]
    mov qword [rsp+32], 0
    mov qword [rsp+40], 0
    call [MultiByteToWideChar]
    test eax, eax
    jz utf8_hatasi
kaynak_hazir:
    lea rsi, [kaynak]
    mov edi, [okunan]
    add rdi, rsi                 ; kaynak sonu (dahil değil)
    xor r15d, r15d               ; parantez derinliği
    cmp [okunan], 3
    jb kaynak_giris
    cmp word [rsi], 0BBEFh       ; UTF-8 BOM varsa atla
    jne kaynak_giris
    cmp byte [rsi+2], 0BFh
    jne kaynak_giris
    add rsi, 3
kaynak_giris:
    cmp [web_modu], 0
    jne web_basla

; Her komut tek satır. R14, CR/LF öncesindeki satır sonu.
satir:
    cmp rsi, rdi
    jae tamam
    mov r14, rsi
.son_ara:
    cmp r14, rdi
    jae .hazir
    mov al, [r14]
    cmp al, 10
    je .hazir
    cmp al, 13
    je .hazir
    inc r14
    jmp .son_ara
.hazir:
    call bosluk
    cmp rsi, r14
    je sonraki_satir
    cmp byte [rsi], '#'
    je sonraki_satir
    mov r12, rsi
    call isim_oku
    mov r13, rsi
    sub r13, r12
    cmp r13, 3
    jne atama
    cmp word [r12], 'ya'
    jne atama
    cmp byte [r12+2], 'z'
    jne atama
    cmp rsi, r14
    je sozdizimi_hatasi
    mov al, [rsi]
    cmp al, ' '
    je yaz_komutu
    cmp al, 9
    jne sozdizimi_hatasi

yaz_komutu:
    call bosluk
    cmp rsi, r14
    je sozdizimi_hatasi
    cmp byte [rsi], 34
    jne sayi_yaz
    inc rsi
    mov r12, rsi
.tirnak_ara:
    cmp rsi, r14
    jae sozdizimi_hatasi
    cmp byte [rsi], 34
    je .bulundu
    inc rsi
    jmp .tirnak_ara
.bulundu:
    mov r13, rsi
    sub r13, r12
    inc rsi
    call satir_sonu
    mov rcx, [stdout]
    mov rdx, r12
    mov r8d, r13d
    call cikti_yaz
    test eax, eax
    jz cikti_hatasi
    jmp satir_sonu_yaz
sayi_yaz:
    call ifade
    mov rbx, rax
    call satir_sonu
    ; RDX ve R8D'ye ondalık metnin adresi ve uzunluğu.
    lea r11, [sayi_tampon+24]
    mov r9, r11
    mov rax, rbx
    test rax, rax
    jns .rakam
    neg rax                       ; en küçük değer de işaretsiz bölünebilir
.rakam:
    xor edx, edx
    mov ecx, 10
    div rcx
    add dl, '0'
    dec r9
    mov [r9], dl
    test rax, rax
    jnz .rakam
    test rbx, rbx
    jns .hazir
    dec r9
    mov byte [r9], '-'
.hazir:
    mov rcx, [stdout]
    mov rdx, r9
    sub r11, r9
    mov r8d, r11d
    call cikti_yaz
    test eax, eax
    jz cikti_hatasi
satir_sonu_yaz:
    mov rcx, [stdout]
    lea rdx, [yenisatir]
    mov r8d, 2
    call cikti_yaz
    test eax, eax
    jz cikti_hatasi
sonraki_satir:
    mov rsi, r14
    cmp rsi, rdi
    jae tamam
    cmp byte [rsi], 13
    jne .tek_ayrac
    inc rsi
    cmp rsi, rdi
    jae tamam
    cmp byte [rsi], 10
    jne satir
.tek_ayrac:
    inc rsi
    jmp satir

atama:
    call bosluk
    cmp rsi, r14
    je sozdizimi_hatasi
    cmp byte [rsi], '='
    jne sozdizimi_hatasi
    inc rsi
    call ifade
    mov rbx, rax
    call satir_sonu
    mov rdx, r12
    mov rcx, r13
    call degisken_bul
    test rax, rax
    jnz .kaydet
    mov eax, [degisken_sayisi]
    cmp eax, DEGISKEN_SINIRI
    jae degisken_sinir_hatasi
    imul eax, 24
    lea r10, [degiskenler]
    add rax, r10
    mov [rax], r12
    mov [rax+8], r13
    inc [degisken_sayisi]
.kaydet:
    mov [rax+16], rbx
    jmp sonraki_satir

; ifade = terim { ('+' | '-') terim }
; terim = birim { ('*' | '/') birim }
; birim = [ '+' | '-' ] ( tam sayı | değişken | '(' ifade ')' )
ifade:
    call terim
.devam:
    push rax
    call bosluk
    cmp rsi, r14
    je .bitir
    movzx eax, byte [rsi]
    cmp al, '+'
    je .islem
    cmp al, '-'
    jne .bitir
.islem:
    push rax
    inc rsi
    call terim
    mov rcx, rax
    pop rdx
    pop rax
    cmp dl, '-'
    je .cikar
    add rax, rcx
    jo tasma_hatasi
    jmp .devam
.cikar:
    sub rax, rcx
    jo tasma_hatasi
    jmp .devam
.bitir:
    pop rax
    ret

terim:
    call birim
.devam:
    push rax
    call bosluk
    cmp rsi, r14
    je .bitir
    movzx eax, byte [rsi]
    cmp al, '*'
    je .islem
    cmp al, '/'
    jne .bitir
.islem:
    push rax
    inc rsi
    call birim
    mov rcx, rax
    pop rdx
    pop rax
    cmp dl, '/'
    je .bol
    imul rax, rcx
    jo tasma_hatasi
    jmp .devam
.bol:
    test rcx, rcx
    jz sifira_bolme_hatasi
    cmp rcx, -1
    jne .bol_guvenli
    neg rax
    jo tasma_hatasi
    jmp .devam
.bol_guvenli:
    cqo
    idiv rcx
    jmp .devam
.bitir:
    pop rax
    ret

birim:
    call bosluk
    cmp rsi, r14
    je sozdizimi_hatasi
    movzx eax, byte [rsi]
    cmp al, '-'
    je .isaretli
    cmp al, '+'
    jne atom
.isaretli:
    push rax
    inc rsi
    call bosluk
    call atom
    pop rdx
    cmp dl, '-'
    jne .son
    neg rax
    jo tasma_hatasi
.son:
    ret

atom:
    cmp rsi, r14
    je sozdizimi_hatasi
    movzx eax, byte [rsi]
    cmp al, '('
    je .parantez
    sub al, '0'
    cmp al, 9
    jbe .sayi
    push rsi
    call isim_oku
    pop rdx
    mov rcx, rsi
    sub rcx, rdx
    call degisken_bul
    test rax, rax
    jz tanimsiz_hatasi
    mov rax, [rax+16]
    ret
.sayi:
    xor eax, eax
.rakam:
    movzx ecx, byte [rsi]
    sub ecx, '0'
    cmp ecx, 9
    ja .son
    imul rax, rax, 10
    jo tasma_hatasi
    add rax, rcx
    jo tasma_hatasi
    inc rsi
    cmp rsi, r14
    jb .rakam
.son:
    ret
.parantez:
    inc r15d
    cmp r15d, 64
    ja derinlik_hatasi
    inc rsi
    call ifade
    cmp rsi, r14
    je sozdizimi_hatasi
    cmp byte [rsi], ')'
    jne sozdizimi_hatasi
    inc rsi
    dec r15d
    ret

; Adlar harf, alt çizgi veya ASCII dışı karakterle başlar;
; devamında ASCII rakamı da olabilir. UTF-8 daha önce doğrulandı.
isim_oku:
    cmp rsi, r14
    je sozdizimi_hatasi
    mov al, [rsi]
    call isim_baslangici
    jnc sozdizimi_hatasi
.ilerle:
    inc rsi
    cmp rsi, r14
    je .son
    mov al, [rsi]
    cmp al, '0'
    jb .harf
    cmp al, '9'
    jbe .ilerle
.harf:
    call isim_baslangici
    jc .ilerle
.son:
    ret

isim_baslangici:
    test al, 80h
    jnz .evet
    cmp al, '_'
    je .evet
    or al, 20h
    sub al, 'a'
    cmp al, 26                   ; CF=1 ise geçerli
    ret
.evet:
    stc
    ret

; RDX = ad adresi, RCX = ad uzunluğu. RAX = kayıt adresi veya sıfır.
degisken_bul:
    lea r10, [degiskenler]
    mov r9d, [degisken_sayisi]
.kayit:
    test r9d, r9d
    jz .yok
    cmp rcx, [r10+8]
    jne .atla
    mov rax, [r10]
    xor r11d, r11d
.bayt:
    mov r8b, [rdx+r11]
    cmp r8b, [rax+r11]
    jne .atla
    inc r11
    cmp r11, rcx
    jb .bayt
    mov rax, r10
    ret
.atla:
    add r10, 24
    dec r9d
    jmp .kayit
.yok:
    xor eax, eax
    ret

bosluk:
    cmp rsi, r14
    jae .son
    mov al, [rsi]
    cmp al, ' '
    je .atla
    cmp al, 9
    jne .son
.atla:
    inc rsi
    jmp bosluk
.son:
    ret

satir_sonu:
    call bosluk
    cmp rsi, r14
    je .son
    cmp byte [rsi], '#'
    jne sozdizimi_hatasi
.son:
    ret

; RCX = çıktı kolu, RDX = UTF-8 adresi, R8D = bayt sayısı.
; Konsolda Unicode yaz; dosya veya boruya yönlendirilince UTF-8 baytlarını yaz.
cikti_yaz:
    cmp [web_degerlendir], 0
    jne web_guvenli_yaz
    test r8d, r8d
    jz .bos
    sub rsp, 88
    mov [rsp+48], rcx
    mov [rsp+56], rdx
    mov [rsp+64], r8d
    lea rdx, [konsol_modu]
    call [GetConsoleMode]
    test eax, eax
    jz .ham
    mov ecx, 65001
    mov edx, 8                  ; MB_ERR_INVALID_CHARS
    mov r8, [rsp+56]
    mov r9d, [rsp+64]
    lea rax, [utf16]
    mov [rsp+32], rax
    mov qword [rsp+40], KAYNAK_SINIRI
    call [MultiByteToWideChar]
    test eax, eax
    jz .son
    mov [rsp+64], eax
    mov rcx, [rsp+48]
    lea rdx, [utf16]
    mov r8d, eax
    lea r9, [yazilan]
    mov qword [rsp+32], 0
    call [WriteConsoleW]
    jmp .kontrol
.ham:
    mov rcx, [rsp+48]
    mov rdx, [rsp+56]
    mov r8d, [rsp+64]
    lea r9, [yazilan]
    mov qword [rsp+32], 0
    call [WriteFile]
.kontrol:
    test eax, eax
    jz .son
    mov eax, [yazilan]
    cmp eax, [rsp+64]
    sete al
    movzx eax, al
.son:
    add rsp, 88
    ret
.bos:
    mov eax, 1
    ret

tamam:
    cmp [web_degerlendir], 0
    jne web_tara
    xor ecx, ecx
    call [ExitProcess]
dosya_kapat_hata:
    mov rcx, r13
    call [CloseHandle]
dosya_hatasi:
    lea rdx, [hata_dosya]
    mov r8d, hata_dosya_boyut
    jmp hata
kullanim_hatasi:
    lea rdx, [hata_kullanim]
    mov r8d, hata_kullanim_boyut
    jmp hata
sozdizimi_hatasi:
    lea rdx, [hata_sozdizimi]
    mov r8d, hata_sozdizimi_boyut
    jmp hata
utf8_hatasi:
    lea rdx, [hata_utf8]
    mov r8d, hata_utf8_boyut
    jmp hata
tasma_hatasi:
    lea rdx, [hata_tasma]
    mov r8d, hata_tasma_boyut
    jmp hata
sifira_bolme_hatasi:
    lea rdx, [hata_sifir]
    mov r8d, hata_sifir_boyut
    jmp hata
tanimsiz_hatasi:
    lea rdx, [hata_tanimsiz]
    mov r8d, hata_tanimsiz_boyut
    jmp hata
derinlik_hatasi:
    lea rdx, [hata_derinlik]
    mov r8d, hata_derinlik_boyut
    jmp hata
degisken_sinir_hatasi:
    lea rdx, [hata_degisken_sinir]
    mov r8d, hata_degisken_sinir_boyut
    jmp hata
cikti_hatasi:
    lea rdx, [hata_cikti]
    mov r8d, hata_cikti_boyut
hata:
    mov rsp, [ana_yigin]
    cmp [web_degerlendir], 0
    jne web_500
    mov rcx, [stderr]
    call cikti_yaz
    mov ecx, 1
    call [ExitProcess]

include 'web.inc'

section '.data' data readable writeable
    hata_kullanim db 'Kullanım: lav.exe program.lav veya lav.exe --web site.lav',13,10
    hata_kullanim_boyut = $ - hata_kullanim
    hata_dosya db 'Dosya okunamadı veya 64 KiB sınırını aşıyor.',13,10
    hata_dosya_boyut = $ - hata_dosya
    hata_sozdizimi db 'Sözdizimi hatası.',13,10
    hata_sozdizimi_boyut = $ - hata_sozdizimi
    hata_utf8 db 'Kaynak dosyası UTF-8 olmalı.',13,10
    hata_utf8_boyut = $ - hata_utf8
    hata_tasma db 'Tam sayı sınırı aşıldı.',13,10
    hata_tasma_boyut = $ - hata_tasma
    hata_sifir db 'Sıfıra bölünemez.',13,10
    hata_sifir_boyut = $ - hata_sifir
    hata_tanimsiz db 'Tanımsız değişken.',13,10
    hata_tanimsiz_boyut = $ - hata_tanimsiz
    hata_derinlik db 'Parantez derinliği sınırı aşıldı.',13,10
    hata_derinlik_boyut = $ - hata_derinlik
    hata_degisken_sinir db 'Değişken sayısı sınırı aşıldı.',13,10
    hata_degisken_sinir_boyut = $ - hata_degisken_sinir
    hata_cikti db 'Çıktı yazılamadı.',13,10
    hata_cikti_boyut = $ - hata_cikti
    yenisatir db 13,10
    align 8
    ana_yigin dq ?
    stdout dq ?
    stderr dq ?
    boyut dq ?
    argc dd ?
    okunan dd ?
    yazilan dd ?
    konsol_modu dd ?
    degisken_sayisi dd ?
    align 8
    degiskenler rq DEGISKEN_SINIRI * 3
    sayi_tampon rb 24
    kaynak rb KAYNAK_SINIRI
    utf16 rw KAYNAK_SINIRI

section '.idata' import data readable writeable
    library kernel32, 'KERNEL32.DLL', shell32, 'SHELL32.DLL', winsock, 'WS2_32.DLL'
    import kernel32, GetStdHandle,'GetStdHandle', GetCommandLineW,'GetCommandLineW', LocalFree,'LocalFree', CreateFileW,'CreateFileW', GetFileSizeEx,'GetFileSizeEx', ReadFile,'ReadFile', CloseHandle,'CloseHandle', GetConsoleMode,'GetConsoleMode', MultiByteToWideChar,'MultiByteToWideChar', WriteConsoleW,'WriteConsoleW', WriteFile,'WriteFile', GetTickCount64,'GetTickCount64', ExitProcess,'ExitProcess'
    import shell32, CommandLineToArgvW,'CommandLineToArgvW'
    import winsock, ws_baslat,'WSAStartup', ws_yuva,'socket', ws_bagla,'bind', ws_dinle,'listen', ws_kabul,'accept', ws_ayar,'setsockopt', ws_oku,'recv', ws_gonder,'send', ws_yarim_kapat,'shutdown', ws_kapat,'closesocket'