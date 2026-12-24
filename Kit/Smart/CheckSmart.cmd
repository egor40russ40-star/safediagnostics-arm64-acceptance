@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem Read existing SMART data and logs only. No SMART self-test or setting changes.
set "NATIVE_ARCH=%PROCESSOR_ARCHITEW6432%"
if not defined NATIVE_ARCH set "NATIVE_ARCH=%PROCESSOR_ARCHITECTURE%"
set "SMART_ROUTE=NATIVE_X86"
set "SMART_EXE=%~dp0x86\smartctl.exe"
if /I "%NATIVE_ARCH%"=="AMD64" set "SMART_EXE=%~dp0x64\smartctl.exe"
if /I "%NATIVE_ARCH%"=="AMD64" set "SMART_ROUTE=NATIVE_X64"
if /I "%NATIVE_ARCH%"=="ARM64" set "SMART_ROUTE=X86_EMULATION_UNVERIFIED"
if /I "%NATIVE_ARCH%"=="ARM64" set "SMART_EXE=%~dp0x86\smartctl.exe"
set "SMART_DB=%~dp0drivedb.h"
set "REPORT=%~dp0..\LatestSmart.txt"
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%PS%" (
  echo SMART_STATUS=WINDOWS_POWERSHELL_UNAVAILABLE > "%REPORT%"
  exit /b 3
)
"%PS%" -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Continue'; $exe=$env:SMART_EXE; $db=$env:SMART_DB; Write-Output 'SafeDiagnostics SMART read-only 1.0'; Write-Output ('ARCH_ROUTE='+$env:SMART_ROUTE); Write-Output '=== WINDOWS_STORAGE_HEALTH_OPTIONAL ==='; if(Get-Command Get-PhysicalDisk -ErrorAction SilentlyContinue){try{$pd=@(Get-PhysicalDisk -ErrorAction Stop); $pd | Select-Object FriendlyName,MediaType,HealthStatus,OperationalStatus,Size | Format-List | Out-String -Width 180 | Write-Output; Write-Output 'WINDOWS_STORAGE_STATUS=OK'}catch{Write-Output 'WINDOWS_STORAGE_STATUS=UNAVAILABLE'}}else{Write-Output 'WINDOWS_STORAGE_STATUS=NOT_SUPPORTED'}; if(-not (Test-Path -LiteralPath $exe) -or -not (Test-Path -LiteralPath $db)){Write-Output 'SMART_STATUS=TOOL_MISSING'; exit 3}; $scan=@(& $exe -B $db --scan 2>&1); $scanCode=$LASTEXITCODE; Write-Output ('SMART_SCAN_EXIT='+$scanCode); $ok=0; $warn=0; $unavailable=0; $count=0; foreach($line in $scan){if([string]$line -match '^(/dev/(?:sd[a-z]{1,3}|pd[0-9]{1,3}|nvme[0-9]{1,3}(?:n[0-9]{1,3})?))\s+-d\s+([A-Za-z0-9_,.+-]+)(?:\s+\#.*)?$'){if($count -ge 32){Write-Output 'DEVICE_LIMIT_REACHED';break}; $dev=$matches[1]; $kind=$matches[2]; $count++; Write-Output ('=== SMART_DEVICE '+$dev+' TYPE='+$kind+' ==='); $a=@('-B',$db,'-q','noserial','-d',$kind,'-H','-A','-l','error','-l','selftest',$dev); $data=@(& $exe @a 2>&1); $rc=$LASTEXITCODE; $data | ForEach-Object {Write-Output ([string]$_)}; Write-Output ('SMART_EXIT_BITMASK='+$rc); if(($rc -band 7) -ne 0){$unavailable++;Write-Output 'SMART_DEVICE_STATUS=READ_PARTIAL_OR_UNAVAILABLE'}elseif(($rc -band 248) -ne 0){$warn++;Write-Output 'SMART_DEVICE_STATUS=READ_WITH_HEALTH_OR_LOG_WARNING'}else{$ok++;Write-Output 'SMART_DEVICE_STATUS=READ_OK'}}}; Write-Output ('SMART_SUMMARY_READ_OK='+$ok+' SMART_SUMMARY_WARN='+$warn+' SMART_SUMMARY_UNAVAILABLE='+$unavailable+' SMART_DEVICES='+$count); if(($ok+$warn) -eq 0){Write-Output 'SMART_STATUS=NO_READABLE_DEVICE';exit 2}; if($unavailable -gt 0){Write-Output 'SMART_STATUS=PARTIAL_DEVICE_COVERAGE'}elseif($warn -gt 0){Write-Output 'SMART_STATUS=READ_WITH_WARNINGS'}else{Write-Output 'SMART_STATUS=READ_OK'}; exit 0" > "%REPORT%" 2>&1
set "SMART_RC=%ERRORLEVEL%"
echo SMART_REPORT=%REPORT%
echo SMART_EXIT=%SMART_RC%
exit /b %SMART_RC%
