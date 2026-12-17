$ErrorActionPreference = 'Stop'
$device = 'fc5a23000512'
$adb = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe'

if (-not (Test-Path 'pubspec.yaml')) {
  Write-Host 'ERREUR : pubspec.yaml introuvable. Executez ce script depuis la racine du projet tawsila (contenant pubspec.yaml).' -ForegroundColor Red
  exit 1
}
if (-not (Test-Path $adb)) {
  Write-Host "ERREUR : adb introuvable ($adb)." -ForegroundColor Red
  exit 1
}

$devices = (& $adb devices) -join "`n"
if ($devices -notmatch "$device\s+device") {
  Write-Host 'ERREUR : telephone non detecte. Branchez le cable USB et acceptez le debogage USB.' -ForegroundColor Red
  Write-Host ($devices -join "`n")
  exit 1
}

foreach ($p in 9099, 8080, 5001) {
  $ok = Test-NetConnection -ComputerName 127.0.0.1 -Port $p -InformationLevel Quiet -WarningAction SilentlyContinue
  if (-not $ok) {
    Write-Host "ERREUR : rien n'ecoute sur le port $p. Lancez firebase emulators:start dans un autre terminal." -ForegroundColor Red
    exit 1
  }
}

foreach ($p in 9099, 8080, 5001) {
  & $adb -s $device reverse "tcp:$p" "tcp:$p" | Out-Null
}
Write-Host 'Ports rediriges :' -ForegroundColor Green
& $adb -s $device reverse --list

flutter run -d $device --dart-define=USE_EMULATORS=true --dart-define=EMULATOR_HOST=127.0.0.1
