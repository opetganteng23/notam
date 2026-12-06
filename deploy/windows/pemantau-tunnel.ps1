# Pemantau tunnel NOTAM: dijalankan berkala oleh tugas terjadwal.
# Bila backend lokal sehat tetapi domain publik tidak menjawab, tunnel dimulai ulang.
# Bila backend lokal mati, seluruh komponen dinyalakan lewat start-all.ps1.
# Catatan kejadian: %USERPROFILE%\notam-data\logs\pemantau.log
param([string]$PublicUrl = 'https://notam.ailabs.or.id', [string]$KeyPath = $env:NOTAM_SSH_KEY, [string]$VpsIp = '103.93.132.251')
$ErrorActionPreference = 'Stop'
$logDir = "$env:USERPROFILE\notam-data\logs"
New-Item -ItemType Directory -Force $logDir | Out-Null
$log = "$logDir\pemantau.log"
function Catat($m) { ('{0} {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m) | Add-Content $log }
if ((Test-Path $log) -and ((Get-Item $log).Length -gt 1MB)) { Move-Item $log "$log.lama" -Force }
function Sehat($u) { try { (Invoke-WebRequest -UseBasicParsing $u -TimeoutSec 8).StatusCode -eq 200 } catch { $false } }
function BisaKeVps {
  try { $c = New-Object Net.Sockets.TcpClient; $ar = $c.BeginConnect($VpsIp, 22, $null, $null); $ok = $ar.AsyncWaitHandle.WaitOne(5000) -and $c.Connected; $c.Close(); $ok } catch { $false }
}
try {
  if (-not $KeyPath) {
    $t = Get-ScheduledTask -TaskName 'NOTAM - Nyalakan layanan' -ErrorAction SilentlyContinue
    if ($t -and ($t.Actions[0].Arguments -match '-KeyPath "([^"]+)"')) { $KeyPath = $Matches[1] }
  }
  if (-not $KeyPath -or -not (Test-Path $KeyPath)) { Catat 'kunci SSH tidak ditemukan; pemantau berhenti'; exit 1 }
  $start = Join-Path $PSScriptRoot 'start-all.ps1'

  if (-not (Sehat 'http://127.0.0.1:3300/api/health')) {
    Catat 'backend lokal tidak sehat: menjalankan start-all.ps1'
    & $start -KeyPath $KeyPath | ForEach-Object { Catat $_ }
    exit 0
  }
  if (Sehat "$PublicUrl/api/health") { exit 0 }
  Start-Sleep 20
  if (Sehat "$PublicUrl/api/health") { exit 0 }
  if (-not (BisaKeVps)) { Catat 'VPS tidak terjangkau dari PC (jaringan putus?): tunnel tidak disentuh'; exit 0 }

  Catat 'domain tidak menjawab padahal backend sehat: memulai ulang tunnel'
  $loops = Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -match 'notam-tunnel' }
  foreach ($l in $loops) {
    foreach ($ch in (Get-CimInstance Win32_Process -Filter "ParentProcessId=$($l.ProcessId)")) { Stop-Process -Id $ch.ProcessId -Force -ErrorAction SilentlyContinue }
    Stop-Process -Id $l.ProcessId -Force -ErrorAction SilentlyContinue
  }
  & $start -KeyPath $KeyPath | ForEach-Object { Catat $_ }
  Start-Sleep 20
  if (Sehat "$PublicUrl/api/health") { Catat 'pulih: domain menjawab lagi' } else { Catat 'masih belum menjawab setelah tunnel dimulai ulang' }
} catch { Catat "galat: $($_.Exception.Message)"; exit 1 }
