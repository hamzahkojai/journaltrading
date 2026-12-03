# Trading Journal — buka MT5 sendiri bila laptop hidup / bangun dari sleep
$ErrorActionPreference = 'Stop'
$taskName = 'TradingJournal MT5 AutoStart'
$dir = Join-Path $env:USERPROFILE 'TradingJournal'
New-Item -ItemType Directory -Force -Path $dir | Out-Null

Write-Host ''
Write-Host '=== Trading Journal: setup MT5 auto-start ===' -ForegroundColor Yellow

# 1) cari MT5 (utamakan folder XM)
$mt5 = Get-ChildItem 'C:\Program Files','C:\Program Files (x86)' -Filter terminal64.exe -Recurse -Depth 2 -ErrorAction SilentlyContinue |
  Sort-Object { if ($_.FullName -match 'XM') { 0 } else { 1 } } | Select-Object -First 1 -ExpandProperty FullName
if ($mt5) { Write-Host "Jumpa MT5: $mt5" -ForegroundColor Green }
else { $mt5 = (Read-Host 'Tak jumpa MT5. Paste path penuh terminal64.exe').Trim('"') }
if (-not (Test-Path $mt5)) { Write-Host 'Path MT5 salah. Cuba lagi.' -ForegroundColor Red; Read-Host 'Tekan Enter'; exit 1 }

# 2) launcher: buka MT5 kalau belum terbuka
$launcher = Join-Path $dir 'buka-mt5.cmd'
@"
@echo off
tasklist /FI "IMAGENAME eq terminal64.exe" 2>nul | find /I "terminal64.exe" >nul
if errorlevel 1 start "" "$mt5"
"@ | Set-Content -Encoding ASCII $launcher

# 3) scheduled task: bila login + bila bangun dari sleep
$user = "$env:USERDOMAIN\$env:USERNAME"
$xml = @"
<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
  <RegistrationInfo><Description>Buka MT5 bila laptop hidup / bangun dari sleep supaya EA Trading Journal terus sync.</Description></RegistrationInfo>
  <Triggers>
    <LogonTrigger><Enabled>true</Enabled><UserId>$user</UserId><Delay>PT20S</Delay></LogonTrigger>
    <EventTrigger><Enabled>true</Enabled><Delay>PT20S</Delay><Subscription>&lt;QueryList&gt;&lt;Query Id="0" Path="System"&gt;&lt;Select Path="System"&gt;*[System[Provider[@Name='Microsoft-Windows-Power-Troubleshooter'] and EventID=1]]&lt;/Select&gt;&lt;/Query&gt;&lt;/QueryList&gt;</Subscription></EventTrigger>
  </Triggers>
  <Principals><Principal id="Author"><UserId>$user</UserId><LogonType>InteractiveToken</LogonType><RunLevel>LeastPrivilege</RunLevel></Principal></Principals>
  <Settings>
    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>
    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>
    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>
    <StartWhenAvailable>true</StartWhenAvailable>
    <ExecutionTimeLimit>PT1H</ExecutionTimeLimit>
    <Enabled>true</Enabled>
  </Settings>
  <Actions Context="Author"><Exec><Command>cmd.exe</Command><Arguments>/c "$launcher"</Arguments></Exec></Actions>
</Task>
"@
Register-ScheduledTask -TaskName $taskName -Xml $xml -Force | Out-Null
Write-Host "Task '$taskName' siap: MT5 buka sendiri bila login & bila bangun dari sleep." -ForegroundColor Green

# 4) buka MT5 sekarang untuk test
& cmd.exe /c "`"$launcher`""
Write-Host ''
Write-Host 'SIAP. Pastikan dalam MT5: EA TradingJournalSync ada atas satu chart (senyum di bucu kanan atas).' -ForegroundColor Yellow
Write-Host 'MT5 akan buka balik chart + EA yang sama setiap kali.' -ForegroundColor Yellow
Read-Host 'Tekan Enter untuk tutup'
