# Lav

Lav, web sayfaları için Türkçe sözdizimi olan deneysel bir sunucu tarafı programlama dilidir. Çalışma zamanı x64 Assembly ile yazılmıştır; çalıştırmak için PHP, Python veya FASM gerekmez.

## Windows x64 kurulumu

1. Dağıtımın `Lav-0.2.0-Windows-x64-Kurulum.exe` dosyasını çalıştır. Bu önizleme paketi dijital olarak imzalı değildir.
2. Başlat menüsünden **Lav Web Örneği**'ni aç.
3. Açılan pencereyi açık bırak ve tarayıcıda `http://127.0.0.1:8080/` adresine git. Örnek sayfada **150** görünür.

Kurulum yalnızca mevcut Windows kullanıcısına yapılır. Kaldırmak için Windows Ayarları'ndaki yüklü uygulamalar listesini kullan.

## Bir sayfa yaz

```html
<h1>Ürünler</h1>
<?lav
    fiyat = 50
    adet = 3
    yaz fiyat * adet
?>
```

Dosyayı UTF-8 olarak `.lav` uzantısıyla kaydet. HTML doğrudan tarayıcıya gider; `<?lav ... ?>` içindeki kod sunucuda çalışır. Eski `<?td ... ?>` blokları da çalışmaya devam eder. Tam sayılar, değişkenler, dört işlem, parantezler, `#` yorumları ve `yaz` desteklenir. `yaz` çıktısı HTML metni olarak kaçırılır; dinamik JavaScript, CSS veya URL bağlamları desteklenmez.

Yerel sunucu yalnızca `127.0.0.1:8080` üzerinde `GET /` sunar. Dosyayı düzenledikten sonra sunucuyu yeniden başlat. Form, oturum ve veritabanı desteği henüz yoktur. Bu bir üretim sunucusu değildir.

## Kaynaktan derle ve paketle

Geliştirme araçları: Windows Flat Assembler (FASM) ve Inno Setup 6.5.3. Bunlar son kullanıcı için gerekli değildir. Proje klasöründe PowerShell'i aç ve kurulum yollarını kendi bilgisayarına göre değiştir:

```powershell
.\paketle.ps1 -Fasm 'C:\FASM\FASM.EXE' -Iscc 'C:\Program Files (x86)\Inno Setup 6\ISCC.exe'
```

Çıktılar `dagitim` klasörüne yazılır: Windows kurucusu, GitHub'a aktarılabilir kaynak ZIP'i ve SHA-256 doğrulama dosyası. `test.sh` terminal dil testlerini, `test-web.ps1` HTTP testlerini, `test-kurulum.ps1` ise kurup kaldırmayı doğrular. Kurulum testi için `LAV_TEST_KOKU` değişkenini mevcut bir geçici klasöre ayarla. Web testleri boş bir yerel 8080 portu gerektirir.

Windows kurucusu ve SHA-256 doğrulama dosyası GitHub'daki **Releases** bölümündedir. `v0.2.0` bir ön sürümdür.

## Geliştirme yol haritası

1. Birden çok sayfa adresini tanımlama ve uygun `404` yanıtları.
2. Form verisini okuma, doğrulama ve Türkçe hata mesajları.
3. SQLite ile parametreli sorgular; ardından oturum desteği.
4. Şablonu her istekte yeniden ayrıştırmak yerine önceden hazırlama; değişiklikleri tekrar edilebilir HTTP ölçümleriyle sınama.

Yeni özellikleri ayrı dallarda geliştir. `main` dalına birleştirmeden önce Windows derlemesini ve dil/HTTP testlerini çalıştır. GitHub Actions bu kontrolleri `main` değişikliklerinde ve pull request'lerde çalıştırır.

Bu proje için henüz bir açık kaynak lisansı seçilmedi.