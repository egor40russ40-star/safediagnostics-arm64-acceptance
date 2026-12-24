@echo off
setlocal EnableExtensions EnableDelayedExpansion
rem Standalone read-only Windows compatibility probe. No elevation or network.
if /I "%~1"=="--self-test" goto SELF_TEST
if not "%~1"=="" (
  echo Usage: %~nx0 [--self-test]
  exit /b 64
)
set "BUILD="
set "PRODUCTTYPE="
set "ARCH=!PROCESSOR_ARCHITEW6432!"
if not defined ARCH set "ARCH=!PROCESSOR_ARCHITECTURE!"
if /I "!ARCH!"=="AMD64" set "ARCH=x64"
if /I "!ARCH!"=="x86" set "ARCH=x86"
if /I "!ARCH!"=="ARM64" set "ARCH=ARM64"
for /f "tokens=1,2,*" %%A in ('reg.exe query "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" /v CurrentBuildNumber 2^>nul') do if /I "%%A"=="CurrentBuildNumber" set "BUILD=%%C"
for /f "tokens=1,2,*" %%A in ('reg.exe query "HKLM\SYSTEM\CurrentControlSet\Control\ProductOptions" /v ProductType 2^>nul') do if /I "%%A"=="ProductType" set "PRODUCTTYPE=%%C"
call :CLASSIFY
call :REPORT
(
  call :REPORT
) > "%~dp0LatestReport.txt"
if errorlevel 1 (
  echo REPORT_FILE=NOT_WRITTEN
  exit /b 2
)
echo REPORT_FILE=LatestReport.txt
if /I "!STATUS!"=="TARGET_RECOGNIZED" exit /b 0
exit /b 1

:REPORT
echo Windows compatibility module 1.0
echo BUILD=!BUILD!
echo ARCH=!ARCH!
echo PRODUCT_TYPE=!PRODUCTTYPE!
echo OS=!OSCODE!
echo STATUS=!STATUS!
echo SCOPE=OS_AND_ARCH_DETECTION_ONLY
exit /b 0

:CLASSIFY
set "OSCODE=UNKNOWN"
set "STATUS=UNKNOWN"
if not defined PRODUCTTYPE exit /b 0
if /I not "!PRODUCTTYPE!"=="WinNT" (
  set "OSCODE=NON_CLIENT_WINDOWS"
  set "STATUS=OUT_OF_SCOPE"
  exit /b 0
)
if not defined BUILD exit /b 0
set "BAD="
for /f "delims=0123456789" %%N in ("!BUILD!") do set "BAD=1"
if defined BAD exit /b 0
if "!BUILD!"=="7600" (
  set "OSCODE=WIN7_PRE_SP1"
  set "STATUS=OUT_OF_SCOPE"
  exit /b 0
)
if "!BUILD!"=="7601" (
  set "OSCODE=WIN7_SP1"
  goto LEGACY_ARCH
)
if "!BUILD!"=="9200" (
  set "OSCODE=WIN8"
  goto LEGACY_ARCH
)
if "!BUILD!"=="9600" (
  set "OSCODE=WIN8_1"
  goto LEGACY_ARCH
)
if !BUILD! GEQ 10240 if !BUILD! LEQ 19045 (
  set "OSCODE=WIN10"
  if /I "!ARCH!"=="ARM64" (
    if !BUILD! GEQ 16299 set "STATUS=TARGET_RECOGNIZED"
    if !BUILD! LSS 16299 set "STATUS=OUT_OF_SCOPE"
    exit /b 0
  )
  goto LEGACY_ARCH
)
if !BUILD! GEQ 22000 if !BUILD! LEQ 29999 (
  set "OSCODE=WIN11"
  set "STATUS=OUT_OF_SCOPE"
  if /I "!ARCH!"=="x64" set "STATUS=TARGET_RECOGNIZED"
  if /I "!ARCH!"=="ARM64" set "STATUS=TARGET_RECOGNIZED"
  if not defined ARCH set "STATUS=UNKNOWN"
  exit /b 0
)
set "STATUS=OUT_OF_SCOPE"
exit /b 0

:LEGACY_ARCH
set "STATUS=OUT_OF_SCOPE"
if /I "!ARCH!"=="x86" set "STATUS=TARGET_RECOGNIZED"
if /I "!ARCH!"=="x64" set "STATUS=TARGET_RECOGNIZED"
if not defined ARCH set "STATUS=UNKNOWN"
exit /b 0

:SELF_TEST
set /a PASS=0,FAIL=0
call :CASE 7601 x86 WinNT WIN7_SP1 TARGET_RECOGNIZED
call :CASE 7601 x64 WinNT WIN7_SP1 TARGET_RECOGNIZED
call :CASE 9200 x86 WinNT WIN8 TARGET_RECOGNIZED
call :CASE 9200 x64 WinNT WIN8 TARGET_RECOGNIZED
call :CASE 9600 x86 WinNT WIN8_1 TARGET_RECOGNIZED
call :CASE 9600 x64 WinNT WIN8_1 TARGET_RECOGNIZED
call :CASE 19045 x86 WinNT WIN10 TARGET_RECOGNIZED
call :CASE 19045 x64 WinNT WIN10 TARGET_RECOGNIZED
call :CASE 19045 ARM64 WinNT WIN10 TARGET_RECOGNIZED
call :CASE 22000 x64 WinNT WIN11 TARGET_RECOGNIZED
call :CASE 26200 ARM64 WinNT WIN11 TARGET_RECOGNIZED
call :CASE 7600 x64 WinNT WIN7_PRE_SP1 OUT_OF_SCOPE
call :CASE 9600 ARM64 WinNT WIN8_1 OUT_OF_SCOPE
call :CASE 15063 ARM64 WinNT WIN10 OUT_OF_SCOPE
call :CASE 26200 x86 WinNT WIN11 OUT_OF_SCOPE
call :CASE 20348 x64 ServerNT NON_CLIENT_WINDOWS OUT_OF_SCOPE
call :CASE invalid x64 WinNT UNKNOWN UNKNOWN
call :CASE 99999 x64 WinNT UNKNOWN OUT_OF_SCOPE
echo SELF_TEST PASS=!PASS! FAIL=!FAIL!
if !FAIL! EQU 0 exit /b 0
exit /b 1

:CASE
set "BUILD=%~1"
set "ARCH=%~2"
set "PRODUCTTYPE=%~3"
call :CLASSIFY
if /I "!OSCODE!:!STATUS!"=="%~4:%~5" (
  set /a PASS+=1
  echo PASS %~1 %~2 %~3 !OSCODE! !STATUS!
) else (
  set /a FAIL+=1
  echo FAIL %~1 %~2 %~3 expected=%~4:%~5 actual=!OSCODE!:!STATUS!
)
exit /b 0
