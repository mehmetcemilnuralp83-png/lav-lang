param([string]$Paket = 'dagitim\Lav-0.2.0-Windows-x64-Kurulum.exe')
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $Paket -PathType Leaf)) { throw "Kurulum paketi bulunamadi: $Paket" }
$paketYolu = (Resolve-Path -LiteralPath $Paket).Path
$anahtar = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\{023D578A-1E23-4C79-8EC4-30788D37FF71}_is1'
if (Test-Path -LiteralPath $anahtar) { throw 'Mevcut Lav kurulumu var; yalitilmis test bu kuruluma dokunmaz.' }
$portMesgul = [bool](Get-NetTCPConnection -LocalPort 8080 -State Listen -ErrorAction SilentlyContinue)
if (-not $env:LAV_TEST_KOKU) { throw 'LAV_TEST_KOKU mevcut bir gecici klasor olmali.' }
$grup = 'Lav-Kurulum-Testi-' + [guid]::NewGuid().ToString('N')
$testKoku = Join-Path $env:LAV_TEST_KOKU $grup
$yer = Join-Path $testKoku 'Test Kurulumu'
$null = New-Item -ItemType Directory -Path $testKoku
$stdout = Join-Path $testKoku 'web.log'
$sunucu = $null
$kaldirildi = $false
$kurulumBasladi = $false
$wsh = New-Object -ComObject WScript.Shell
$menu = Join-Path ($wsh.SpecialFolders.Item('Programs')) $grup
try {
    $kurulumBasladi = $true
    $q = Start-Process -FilePath $paketYolu -ArgumentList @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART',"/DIR=`"$yer`"","/GROUP=$grup") -PassThru -Wait
    if ($q.ExitCode -ne 0) { throw "Kurucu cikis kodu: $($q.ExitCode)" }
    $kayit = Get-ItemProperty -LiteralPath $anahtar
    if ($kayit.DisplayVersion -ne '0.2.0' -or $kayit.InstallLocation.TrimEnd('\') -ne $yer) { throw 'Kurulum kaydi yanlis.' }
    $exe = Join-Path $yer 'lav.exe'
    foreach ($ad in 'lav.exe','site.lav','ornek.lav','KURULUM.txt') {
        if (-not (Test-Path -LiteralPath (Join-Path $yer $ad) -PathType Leaf)) { throw "Kurulumda eksik: $ad" }
    }
    if (((& $exe (Join-Path $yer 'ornek.lav')) | Select-Object -Last 1) -ne '150' -or $LASTEXITCODE -ne 0) { throw 'Kurulu ornek calismadi.' }
    $kisayol = @(Get-ChildItem -LiteralPath $menu -Filter '*.lnk') | Where-Object { $_.BaseName -like '*Web*' } | Select-Object -First 1
    if (-not $kisayol) { throw 'Baslat Menusu web kisayolu yok.' }
    $kisayolKopyasi = Join-Path $testKoku 'web.lnk'
    Copy-Item -LiteralPath $kisayol.FullName -Destination $kisayolKopyasi
    $link = $wsh.CreateShortcut($kisayolKopyasi)
    $beklenenArg = '--web "' + (Join-Path $yer 'site.lav') + '"'
    if ($link.TargetPath -ne $exe -or $link.WorkingDirectory -ne $yer -or $link.Arguments -ne $beklenenArg) {
        throw "Kisayol: hedef=[$($link.TargetPath)], klasor=[$($link.WorkingDirectory)], arguman=[$($link.Arguments)]; beklenen klasor=[$yer], arguman=[$beklenenArg]"
    }
    if ($portMesgul) {
        Write-Output '8080 kullaniliyor; calisan sunucuya dokunulmadi. Kurulu web ornegi HTTP testi atlandi.'
    } else {
        $sunucu = Start-Process -FilePath $link.TargetPath -ArgumentList $link.Arguments -WorkingDirectory $link.WorkingDirectory -NoNewWindow -PassThru -RedirectStandardOutput $stdout
        $html = $null
        for ($i=0; $i -lt 25; $i++) {
            if ($sunucu.HasExited) { throw "Web ornegi baslamadi: $($sunucu.ExitCode)" }
            $html = & curl.exe --noproxy '*' --max-time 2 --fail --silent http://127.0.0.1:8080/
            if ($LASTEXITCODE -eq 0) { break }
            Start-Sleep -Milliseconds 80
        }
        if ($LASTEXITCODE -ne 0 -or ($html -join "`n") -notmatch '<strong>150\s*</strong>') { throw 'Kurulu web ornegi 150 sonucunu vermedi.' }
        Write-Output 'Kurulu web ornegi HTTP 200 ve 150 dondu.'
    }
} finally {
    if ($null -ne $sunucu -and -not $sunucu.HasExited) { $sunucu.Kill(); $sunucu.WaitForExit() }
    $uninstaller = Join-Path $yer 'unins000.exe'
    if ($kurulumBasladi -and (Test-Path -LiteralPath $uninstaller)) {
        $u = Start-Process -FilePath $uninstaller -ArgumentList '/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART' -PassThru -Wait
        $kaldirildi = $u.ExitCode -eq 0
    }
    $kalinti = (Test-Path -LiteralPath $anahtar) -or (Test-Path -LiteralPath $menu) -or (Test-Path -LiteralPath (Join-Path $yer 'lav.exe'))
    if (-not $kalinti) { Remove-Item -LiteralPath $testKoku -Recurse -Force }
}
if (-not $kaldirildi -or $kalinti) { throw 'Kaldirma veya temizlik dogrulanamadi.' }
Write-Output 'Kurulum, Baslat Menusu kisayolu, kurulu CLI ornegi ve kaldirma gecti.'