$ErrorActionPreference = 'Stop'
$kok = (Get-Location).Path
$gecici = Join-Path $kok ('.webtest-' + [guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $gecici
$exe = Join-Path $kok 'lav.exe'
$govde = Join-Path $gecici 'govde.html'
$curl = (Get-Command curl.exe).Source
$url = 'http://127.0.0.1:8080/'
$sunucu = $null

function Baslat {
    $p = Start-Process -FilePath $exe -ArgumentList '--web','site.lav' -WorkingDirectory $gecici -PassThru -NoNewWindow -RedirectStandardOutput (Join-Path $gecici 'sunucu.log')
    return $p
}

function Bekle {
    for ($i = 0; $i -lt 25; $i++) {
        if ($sunucu.HasExited) { throw "Sunucu acilamadi: $($sunucu.ExitCode)" }
        $log = Join-Path $gecici 'sunucu.log'
        if (Test-Path -LiteralPath $log) {
            $akis = [IO.File]::Open($log, 'Open', 'Read', 'ReadWrite')
            $okuyucu = [IO.StreamReader]::new($akis)
            try { if ($okuyucu.ReadToEnd().Contains($url)) { return } }
            finally { $okuyucu.Dispose() }
        }
        Start-Sleep -Milliseconds 80
    }
    throw 'Sunucu zamaninda acilmadi.'
}

function Istek([string]$yol, [string]$yontem) {
    $durum = & $curl --silent --show-error --max-time 4 --noproxy '*' -X $yontem -o $govde -w '%{http_code}' ($url + $yol)
    if ($LASTEXITCODE -ne 0) { throw "HTTP istemcisi hatasi $LASTEXITCODE" }
    return $durum
}

function Durdur {
    if ($null -ne $sunucu -and -not $sunucu.HasExited) {
        $sunucu.Kill()
        $sunucu.WaitForExit()
    }
}

try {
    Copy-Item (Join-Path $kok 'site.lav') $gecici
    [IO.File]::AppendAllText((Join-Path $gecici 'site.lav'), '<?lav yaz "?>" ?><?td yaz "eski-blok" ?>')
    $sunucu = Baslat
    Bekle
    if ((Istek '' 'GET') -ne '200') { throw 'Ana sayfa 200 olmali.' }
    $html = [IO.File]::ReadAllText($govde)
    if ($html -notmatch '<strong>150\s*</strong>') { throw 'Bloklar arasi hesap yanlis.' }
    if ($html -notmatch '&lt;Merhaba &amp; d\p{L}nya&gt;') { throw 'HTML kacirma yanlis.' }
    if ($html.Contains('<?lav') -or $html.Contains('<?td') -or -not $html.Contains('?&gt;') -or -not $html.Contains('eski-blok')) { throw 'Sablon ayraci yanlis.' }
    if ((Istek '' 'GET') -ne '200') { throw 'Ikinci HTTP istegi basarisiz.' }
    if ((Istek 'yok' 'GET') -ne '404') { throw 'Bilinmeyen yol 404 olmali.' }
    if ((Istek '' 'POST') -ne '405') { throw 'POST 405 olmali.' }
    if (@(Get-NetTCPConnection -OwningProcess $sunucu.Id -State Listen | Where-Object { $_.LocalAddress -ne '127.0.0.1' -or $_.LocalPort -ne 8080 }).Count) {
        throw 'Sunucu yalnizca loopback dinlemeli.'
    }
    if ($env:LAV_OLCUM -eq '1') {
        $istekBaytlari = [Text.Encoding]::ASCII.GetBytes("GET / HTTP/1.1`r`nHost: 127.0.0.1:8080`r`nConnection: close`r`n`r`n")
        $sureler = foreach ($i in 1..110) {
            $sure = [Diagnostics.Stopwatch]::StartNew()
            $tcp = [Net.Sockets.TcpClient]::new()
            try {
                $tcp.Connect('127.0.0.1', 8080)
                $akis = $tcp.GetStream()
                $akis.ReadTimeout = 3000
                $akis.Write($istekBaytlari, 0, $istekBaytlari.Length)
                $okuyucu = [IO.StreamReader]::new($akis)
                try { $yanit = $okuyucu.ReadToEnd() }
                finally { $okuyucu.Dispose() }
            } finally { $tcp.Dispose() }
            $sure.Stop()
            if (-not $yanit.StartsWith('HTTP/1.1 200 OK') -or -not $yanit.Contains('<strong>150')) { throw "Olcum istegi hatali: $i" }
            if ($i -gt 10) { $sure.Elapsed.TotalMilliseconds }
        }
        $sirali = @($sureler | Sort-Object)
        if ($sirali.Count -ne 100) { throw 'Olcum sayisi yanlis.' }
        Write-Output ('localhost 100 seri GET (10 isinma haric): medyan {0:F3} ms, p95 {1:F3} ms' -f (($sirali[49]+$sirali[50])/2), $sirali[94])
    }
    Durdur
    [IO.File]::WriteAllText((Join-Path $gecici 'site.lav'), '<p>yarim sayfa</p><?lav yaz 1 / 0 ?>')
    $sunucu = Baslat
    Bekle
    if ((Istek '' 'GET') -ne '500') { throw 'Sablon hatasi 500 olmali.' }
    if ([IO.File]::ReadAllText($govde).Length -ne 0) { throw 'Yarim sablon istemciye gonderildi.' }
    Write-Output 'Web testleri gecti: 200, 404, 405, 500; HTML kacirma ve bloklar arasi degiskenler.'
} finally {
    Durdur
    Remove-Item -LiteralPath $gecici -Recurse -Force
}