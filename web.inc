; Geliştirme sunucusu: yalnız IPv4 loopback, GET / ve tek yerel şablon.
WEB_ISTEK_SINIRI = 8192
WEB_CIKTI_SINIRI = 524288

web_basla:
    mov [web_kaynak], rsi
    mov [web_son], rdi
    mov ecx, 0202h
    lea rdx, [web_wsa]
    call [ws_baslat]
    test eax, eax
    jnz web_acma_hatasi
    mov ecx, 2                  ; AF_INET
    mov edx, 1                  ; SOCK_STREAM
    mov r8d, 6                  ; IPPROTO_TCP
    call [ws_yuva]
    cmp rax, -1
    je web_acma_hatasi
    mov [web_dinleyici], rax
    mov rcx, rax
    mov edx, 0FFFFh             ; SOL_SOCKET
    mov r8d, -5                 ; SO_EXCLUSIVEADDRUSE
    lea r9, [web_etkin]
    mov qword [rsp+32], 4
    call [ws_ayar]
    test eax, eax
    jnz web_acma_hatasi
    mov rcx, [web_dinleyici]
    lea rdx, [web_adres]
    mov r8d, 16
    call [ws_bagla]
    test eax, eax
    jnz web_acma_hatasi
    mov rcx, [web_dinleyici]
    mov edx, 8
    call [ws_dinle]
    test eax, eax
    jnz web_acma_hatasi
    mov rcx, [stdout]
    lea rdx, [web_acildi]
    mov r8d, web_acildi_boyut
    call cikti_yaz

web_bekle:
    mov rcx, [web_dinleyici]
    xor edx, edx
    xor r8d, r8d
    call [ws_kabul]
    cmp rax, -1
    je web_acma_hatasi
    mov [web_istemci], rax
    mov rcx, rax
    mov edx, 0FFFFh
    mov r8d, 1006h              ; SO_RCVTIMEO
    lea r9, [web_zaman]
    mov qword [rsp+32], 4
    call [ws_ayar]
    test eax, eax
    jnz web_birak
    mov rcx, [web_istemci]
    mov edx, 0FFFFh
    mov r8d, 1005h              ; SO_SNDTIMEO
    lea r9, [web_zaman]
    mov qword [rsp+32], 4
    call [ws_ayar]
    test eax, eax
    jnz web_birak
    xor r12d, r12d              ; alınan baytlar
    xor r13d, r13d              ; taranmış başlangıç konumları
    call [GetTickCount64]
    add rax, 2500
    mov rbx, rax                ; toplam istek süresini de sınırla
.oku:
    call [GetTickCount64]
    cmp rax, rbx
    jae web_birak
    mov rcx, [web_istemci]
    lea rdx, [web_istek]
    add rdx, r12
    mov r8d, WEB_ISTEK_SINIRI
    sub r8d, r12d
    xor r9d, r9d
    call [ws_oku]
    test eax, eax
    jle web_birak
    add r12d, eax
    lea rdx, [web_istek]
    lea eax, [r12-4]
.tara:
    cmp r13d, eax
    jg .eksik
    cmp dword [rdx+r13], 0A0D0A0Dh
    je web_istek_hazir
    inc r13d
    jmp .tara
.eksik:
    cmp r12d, WEB_ISTEK_SINIRI
    jb .oku
    jmp web_400

web_istek_hazir:
    cmp r12d, 18
    jb web_400
    cmp dword [rdx], 'GET '
    jne web_405
    cmp dword [rdx+4], '/ HT'
    jne web_404
    cmp dword [rdx+8], 'TP/1'
    jne web_404
    cmp byte [rdx+12], '.'
    jne web_400
    mov al, [rdx+13]
    cmp al, '0'
    je .surum
    cmp al, '1'
    jne web_400
.surum:
    cmp word [rdx+14], 0A0Dh
    jne web_400
    mov [web_degerlendir], 1
    mov [web_uzunluk], 0
    mov [degisken_sayisi], 0
    xor r15d, r15d
    mov rax, [web_kaynak]
    mov [web_imlec], rax

; Her çağrıda HTML bölgesini kopyala, ardından bir kod bloğunu yorumla.
; Yorumlayıcı blok bitince buraya döner. Değişkenler sayfa boyunca kalır.
web_tara:
    mov rdx, [web_imlec]
    mov r12, [web_son]
    mov r13, rdx
.acilis:
    mov rax, r12
    sub rax, r13
    cmp rax, 4
    jb .kalan_html
    cmp dword [r13], '<?td'
    je .eski_blok
    cmp rax, 5
    jb .siradaki
    cmp dword [r13], '<?la'
    jne .siradaki
    cmp byte [r13+4], 'v'
    je .yeni_blok
.siradaki:
    inc r13
    jmp .acilis
.kalan_html:
    mov r8, r12
    sub r8, rdx
    call web_ham_yaz
    test eax, eax
    jz web_500
    jmp web_200
.eski_blok:
    mov ebx, 4
    jmp .blok
.yeni_blok:
    mov ebx, 5
.blok:
    mov r8, r13
    sub r8, rdx
    call web_ham_yaz
    test eax, eax
    jz web_500
    lea rsi, [r13+rbx]
    mov rdi, rsi
    xor ecx, ecx                ; 0 normal, 1 metin, 2 yorum
.kapanis:
    cmp rdi, r12
    jae web_500
    mov al, [rdi]
    cmp ecx, 2
    je .yorum
    cmp ecx, 1
    je .metin
    cmp al, 34
    je .metin_ac
    cmp al, '#'
    je .yorum_ac
    cmp al, '?'
    jne .ilerle
    lea rax, [rdi+1]
    cmp rax, r12
    jae web_500
    cmp byte [rax], '>'
    jne .ilerle
    lea rax, [rdi+2]
    mov [web_imlec], rax
    jmp satir
.metin_ac:
    mov ecx, 1
    jmp .ilerle
.yorum_ac:
    mov ecx, 2
    jmp .ilerle
.metin:
    cmp al, 34
    je .normal
    cmp al, 10
    je .normal
    cmp al, 13
    je .normal
    jmp .ilerle
.yorum:
    cmp al, 10
    je .normal
    cmp al, 13
    jne .ilerle
.normal:
    xor ecx, ecx
.ilerle:
    inc rdi
    jmp .kapanis

; RDX: sabit şablon HTML'i, R8D: uzunluk.
web_ham_yaz:
    mov eax, [web_uzunluk]
    lea ecx, [eax+r8d]
    cmp ecx, WEB_CIKTI_SINIRI
    ja .dolu
    mov [web_uzunluk], ecx
    push rdi
    push rsi
    lea rdi, [web_govde]
    add rdi, rax
    mov rsi, rdx
    mov ecx, r8d
    rep movsb
    pop rsi
    pop rdi
    mov eax, 1
    ret
.dolu:
    xor eax, eax
    ret

; yaz çıktısını HTML metni olarak kaçır. JavaScript/CSS/URL bağlamı değildir.
web_guvenli_yaz:
    lea r9, [web_govde]
    mov eax, [web_uzunluk]
    lea r10, [r9+rax]
    lea r11, [r9+WEB_CIKTI_SINIRI]
.sonraki:
    test r8d, r8d
    jz .bitti
    mov al, [rdx]
    inc rdx
    dec r8d
    cmp al, '&'
    je .amp
    cmp al, '<'
    je .lt
    cmp al, '>'
    je .gt
    cmp al, 34
    je .quot
    cmp al, 39
    je .apos
    cmp r10, r11
    jae .dolu
    mov [r10], al
    inc r10
    jmp .sonraki
.amp:
    lea rax, [web_amp]
    mov ecx, 5
    jmp .karakter
.lt:
    lea rax, [web_lt]
    mov ecx, 4
    jmp .karakter
.gt:
    lea rax, [web_gt]
    mov ecx, 4
    jmp .karakter
.quot:
    lea rax, [web_quot]
    mov ecx, 6
    jmp .karakter
.apos:
    lea rax, [web_apos]
    mov ecx, 5
.karakter:
    cmp r10, r11
    jae .dolu
    push rdx
    mov dl, [rax]
    mov [r10], dl
    pop rdx
    inc rax
    inc r10
    dec ecx
    jnz .karakter
    jmp .sonraki
.bitti:
    sub r10, r9
    mov [web_uzunluk], r10d
    mov eax, 1
    ret
.dolu:
    xor eax, eax
    ret

web_200:
    mov [web_degerlendir], 0
    lea rdx, [web_ok]
    mov r8d, web_ok_boyut
    call web_tumunu_gonder
    test eax, eax
    jz web_birak
    lea rdx, [web_govde]
    mov r8d, [web_uzunluk]
    jmp web_yanit
web_400:
    lea rdx, [web_gecersiz]
    mov r8d, web_gecersiz_boyut
    jmp web_yanit
web_404:
    lea rdx, [web_bulunamadi]
    mov r8d, web_bulunamadi_boyut
    jmp web_yanit
web_405:
    lea rdx, [web_yontem]
    mov r8d, web_yontem_boyut
    jmp web_yanit
web_500:
    mov [web_degerlendir], 0
    lea rdx, [web_sablon_hata]
    mov r8d, web_sablon_hata_boyut
web_yanit:
    call web_tumunu_gonder
    mov rcx, [web_istemci]
    mov edx, 1                  ; SD_SEND
    call [ws_yarim_kapat]
web_birak:
    mov rcx, [web_istemci]
    call [ws_kapat]
    jmp web_bekle

web_tumunu_gonder:
    sub rsp, 56
    mov [rsp+32], rdx
    mov [rsp+40], r8d
.devam:
    mov r8d, [rsp+40]
    test r8d, r8d
    jz .bitti
    mov rcx, [web_istemci]
    mov rdx, [rsp+32]
    xor r9d, r9d
    call [ws_gonder]
    test eax, eax
    jle .basarisiz
    add [rsp+32], rax
    sub [rsp+40], eax
    jmp .devam
.bitti:
    mov eax, 1
    jmp .don
.basarisiz:
    xor eax, eax
.don:
    add rsp, 56
    ret

web_acma_hatasi:
    lea rdx, [web_acilamadi]
    mov r8d, web_acilamadi_boyut
    jmp hata

section '.webdata' data readable writeable
    web_adres dw 2
              db 31,144,127,0,0,1,0,0,0,0,0,0,0,0 ; 8080, 127.0.0.1
    web_etkin dd 1
    web_zaman dd 1000
    web_amp db '&amp;'
    web_lt db '&lt;'
    web_gt db '&gt;'
    web_quot db '&quot;'
    web_apos db '&#39;'
    web_acildi db 'Lav: http://127.0.0.1:8080/',13,10
    web_acildi_boyut = $ - web_acildi
    web_acilamadi db 'Yerel web sunucusu başlatılamadı (127.0.0.1:8080).',13,10
    web_acilamadi_boyut = $ - web_acilamadi
    web_ok db 'HTTP/1.1 200 OK',13,10,'Content-Type: text/html; charset=utf-8',13,10,'Connection: close',13,10,'X-Content-Type-Options: nosniff',13,10,13,10
    web_ok_boyut = $ - web_ok
    web_gecersiz db 'HTTP/1.1 400 Bad Request',13,10,'Connection: close',13,10,'Content-Length: 0',13,10,13,10
    web_gecersiz_boyut = $ - web_gecersiz
    web_bulunamadi db 'HTTP/1.1 404 Not Found',13,10,'Connection: close',13,10,'Content-Length: 0',13,10,13,10
    web_bulunamadi_boyut = $ - web_bulunamadi
    web_yontem db 'HTTP/1.1 405 Method Not Allowed',13,10,'Allow: GET',13,10,'Connection: close',13,10,'Content-Length: 0',13,10,13,10
    web_yontem_boyut = $ - web_yontem
    web_sablon_hata db 'HTTP/1.1 500 Internal Server Error',13,10,'Connection: close',13,10,'Content-Length: 0',13,10,13,10
    web_sablon_hata_boyut = $ - web_sablon_hata
    align 8
    web_dinleyici dq ?
    web_istemci dq ?
    web_kaynak dq ?
    web_son dq ?
    web_imlec dq ?
    web_uzunluk dd ?
    web_modu db ?
    web_degerlendir db ?
    align 8
    web_wsa rb 512
    web_istek rb WEB_ISTEK_SINIRI
    web_govde rb WEB_CIKTI_SINIRI