@echo off
:: Trading Journal - buang auto-start MT5
net session >nul 2>&1
if %errorlevel% neq 0 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
powershell -NoProfile -Command "Unregister-ScheduledTask -TaskName 'TradingJournal MT5 AutoStart' -Confirm:$false; Write-Host 'Auto-start dibuang.'; Read-Host 'Tekan Enter'"
