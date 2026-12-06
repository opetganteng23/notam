# Mendaftarkan pemantau tunnel NOTAM (tiap 2 menit) dan mematikan tidur otomatis PC saat tersambung listrik.
# Jalankan PowerShell sebagai Administrator, dari folder app:
#   powershell -ExecutionPolicy Bypass -File deploy\windows\pasang-pemantau.ps1
# Batalkan: Unregister-ScheduledTask -TaskName 'NOTAM - Pemantau tunnel' -Confirm:$false
$ErrorActionPreference = 'Stop'
$script = (Resolve-Path "$PSScriptRoot\pemantau-tunnel.ps1").Path
$arg = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$script`""
$action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument $arg
$trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 2) -RepetitionDuration (New-TimeSpan -Days 3650)
# Juga dijalankan 1 menit setelah PC bangun dari tidur (event Power-Troubleshooter 1): jadwal 2 menitan bisa terlewat saat bangun.
$cls = Get-CimClass -ClassName MSFT_TaskEventTrigger -Namespace Root/Microsoft/Windows/TaskScheduler
$wake = New-CimInstance -CimClass $cls -ClientOnly
$wake.Enabled = $true
$wake.Delay = 'PT1M'
$wake.Subscription = '<QueryList><Query Id="0" Path="System"><Select Path="System">*[System[Provider[@Name=''Microsoft-Windows-Power-Troubleshooter''] and EventID=1]]</Select></Query></QueryList>'
$principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType S4U -RunLevel Limited
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 3)
Register-ScheduledTask -TaskName 'NOTAM - Pemantau tunnel' -Action $action -Trigger @($trigger, $wake) -Principal $principal -Settings $settings -Description 'Memeriksa jalur publik NOTAM tiap 2 menit dan memulai ulang tunnel/backend bila mati.' -Force | Out-Null
"Terdaftar: pemantau tunnel berjalan tiap 2 menit (catatan: $env:USERPROFILE\notam-data\logs\pemantau.log)"
powercfg /change standby-timeout-ac 0
powercfg /change hibernate-timeout-ac 0
"Tidur dan hibernasi otomatis saat tersambung listrik dimatikan."
