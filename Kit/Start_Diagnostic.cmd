@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem SafeDiagnostics 1.2: read-only local queries. No admin, network or policy changes.
if /I "%~1"=="--self-test" goto SELF_TEST
if not "%~1"=="" exit /b 64
set "REPORT=%~dp0LatestDiagnostics.txt"
call "%~dp0CheckWindows.cmd"
set "COMPATRC=%ERRORLEVEL%"
if not exist "%~dp0LatestReport.txt" (
  echo Compatibility report was not created. Diagnostics not started.
  exit /b 10
)
type "%~dp0LatestReport.txt" > "%REPORT%"
if errorlevel 1 (
  echo Diagnostics report not writable.
  exit /b 11
)
if not "%COMPATRC%"=="0" (
  echo DIAGNOSTICS_STATUS=NOT_STARTED_UNSUPPORTED_OR_UNKNOWN >> "%REPORT%"
  type "%REPORT%"
  exit /b 12
)
echo.>> "%REPORT%"
echo SafeDiagnostics 1.2 - local read-only inventory >> "%REPORT%"
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%PS%" (
  echo DIAGNOSTICS_STATUS=WINDOWS_POWERSHELL_UNAVAILABLE >> "%REPORT%"
  type "%REPORT%"
  exit /b 13
)
"%PS%" -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop'; $script:OK=0; $script:Empty=0; $script:Unavailable=0; $script:RequiredFailed=0; function Section([string]$Name,[string]$Namespace,[string]$Query,[string[]]$Properties,[bool]$Required){ Write-Output ('=== '+$Name+' ==='); try { $items=@(Get-WmiObject -Namespace $Namespace -Query $Query -ErrorAction Stop); if($items.Count -eq 0){ Write-Output 'SECTION_STATUS=NO_DATA'; $script:Empty++; if($Required){$script:RequiredFailed++}; return }; $items | Select-Object -Property $Properties | Format-List | Out-String -Width 200 | Write-Output; Write-Output 'SECTION_STATUS=OK'; $script:OK++ } catch { Write-Output 'SECTION_STATUS=UNAVAILABLE'; $script:Unavailable++; if($Required){$script:RequiredFailed++} } }; Section 'OS_MEMORY_UPTIME' 'root\cimv2' 'SELECT Caption,Version,BuildNumber,OSArchitecture,LastBootUpTime,TotalVisibleMemorySize,FreePhysicalMemory FROM Win32_OperatingSystem' @('Caption','Version','BuildNumber','OSArchitecture','LastBootUpTime','TotalVisibleMemorySize','FreePhysicalMemory') $true; Section 'CPU' 'root\cimv2' 'SELECT Name,NumberOfCores,NumberOfLogicalProcessors,MaxClockSpeed FROM Win32_Processor' @('Name','NumberOfCores','NumberOfLogicalProcessors','MaxClockSpeed') $true; Section 'RAM' 'root\cimv2' 'SELECT TotalPhysicalMemory,NumberOfLogicalProcessors FROM Win32_ComputerSystem' @('TotalPhysicalMemory','NumberOfLogicalProcessors') $true; Section 'FIXED_VOLUMES' 'root\cimv2' 'SELECT DeviceID,Size,FreeSpace,FileSystem FROM Win32_LogicalDisk WHERE DriveType=3' @('DeviceID','Size','FreeSpace','FileSystem') $true; Section 'DISK_DEVICE_STATUS_NOT_SMART' 'root\cimv2' 'SELECT Model,Size,InterfaceType,Status FROM Win32_DiskDrive' @('Model','Size','InterfaceType','Status') $true; Section 'GRAPHICS' 'root\cimv2' 'SELECT Name,DriverVersion,Status FROM Win32_VideoController' @('Name','DriverVersion','Status') $false; Section 'PHYSICAL_NETWORK_ADAPTER_STATUS_NO_ADDRESSES' 'root\cimv2' 'SELECT AdapterType,NetEnabled,NetConnectionStatus FROM Win32_NetworkAdapter WHERE PhysicalAdapter=True' @('AdapterType','NetEnabled','NetConnectionStatus') $false; Section 'BATTERY_OPTIONAL' 'root\cimv2' 'SELECT BatteryStatus,EstimatedChargeRemaining FROM Win32_Battery' @('BatteryStatus','EstimatedChargeRemaining') $false; Section 'CORE_SERVICES_READ_ONLY' 'root\cimv2' 'SELECT Name,State,StartMode FROM Win32_Service WHERE Name=''Winmgmt'' OR Name=''EventLog'' OR Name=''wuauserv'' OR Name=''BITS'' OR Name=''PlugPlay''' @('Name','State','StartMode') $false; Section 'BIOS_VERSION_NO_SERIAL' 'root\cimv2' 'SELECT Manufacturer,SMBIOSBIOSVersion,ReleaseDate FROM Win32_BIOS' @('Manufacturer','SMBIOSBIOSVersion','ReleaseDate') $false; Section 'MAINBOARD_NO_SERIAL' 'root\cimv2' 'SELECT Manufacturer,Product,Version FROM Win32_BaseBoard' @('Manufacturer','Product','Version') $false; Section 'PARTITIONS_READ_ONLY' 'root\cimv2' 'SELECT Type,Size,BootPartition,Bootable FROM Win32_DiskPartition' @('Type','Size','BootPartition','Bootable') $false; Section 'STORAGE_FAILURE_PREDICTION_IF_PROVIDER_EXISTS' 'root\wmi' 'SELECT PredictFailure,Reason FROM MSStorageDriver_FailurePredictStatus' @('PredictFailure','Reason') $false; Section 'DEVICE_ERRORS_CODES_ONLY' 'root\cimv2' 'SELECT ConfigManagerErrorCode FROM Win32_PnPEntity WHERE ConfigManagerErrorCode <> 0' @('ConfigManagerErrorCode') $false; Write-Output '=== SYSTEM_EVENTS_LAST_10_ERROR_CRITICAL_METADATA_ONLY ==='; try { $events=@(Get-WinEvent -FilterHashtable @{LogName='System';Level=1,2} -MaxEvents 10 -ErrorAction Stop); if($events.Count -eq 0){Write-Output 'SECTION_STATUS=NO_DATA'; $script:Empty++} else {$events | Select-Object TimeCreated,Id,LevelDisplayName,ProviderName | Format-List | Out-String -Width 160 | Write-Output; Write-Output 'SECTION_STATUS=OK'; $script:OK++} } catch { if($_.FullyQualifiedErrorId -like '*NoMatchingEventsFound*'){Write-Output 'SECTION_STATUS=NO_DATA'; $script:Empty++} else {Write-Output 'SECTION_STATUS=UNAVAILABLE'; $script:Unavailable++} }; Write-Output ('SUMMARY_OK='+$script:OK+' SUMMARY_NO_DATA='+$script:Empty+' SUMMARY_UNAVAILABLE='+$script:Unavailable+' SUMMARY_REQUIRED_FAILED='+$script:RequiredFailed); if($script:RequiredFailed -gt 0){Write-Output 'DIAGNOSTICS_STATUS=DEGRADED'; exit 2}; Write-Output 'DIAGNOSTICS_STATUS=PASS_CORE_READ_ONLY'; exit 0" >> "%REPORT%" 2>&1
set "PROBERC=%ERRORLEVEL%"
echo PROBE_EXIT=%PROBERC% >> "%REPORT%"
if not exist "%~dp0Smart\CheckSmart.cmd" goto SMART_MISSING
call "%~dp0Smart\CheckSmart.cmd"
set "SMARTRC=%ERRORLEVEL%"
if exist "%~dp0LatestSmart.txt" type "%~dp0LatestSmart.txt" >> "%REPORT%"
echo SMART_MODULE_EXIT=%SMARTRC% >> "%REPORT%"
goto DISPLAY_REPORT
:SMART_MISSING
echo SMART_STATUS=MODULE_MISSING >> "%REPORT%"
:DISPLAY_REPORT
type "%REPORT%"
echo Report: "%REPORT%"
exit /b %PROBERC%
:SELF_TEST
call "%~dp0CheckWindows.cmd" --self-test
exit /b %ERRORLEVEL%
