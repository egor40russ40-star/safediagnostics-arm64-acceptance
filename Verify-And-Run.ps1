$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$kit = Join-Path $root 'Kit'
$expected = @{
 'Start_Diagnostic.cmd'='74CF0D0CB0437462B759D257D533838078E6789D6CE9EBF29DE7B4E9360F76F3'
 'CheckWindows.cmd'='07C0051C5E6130F2336921FE9CBD5CB31CA6DD9C300F2313DEC45447D89FE6FE'
 'Smart\CheckSmart.cmd'='0664DA0570ABA5F2E951CA62F21D868D6B6243869DAA43CC96CCCF5483EF145C'
}
foreach($n in $expected.Keys){
 if((Get-FileHash -LiteralPath (Join-Path $kit $n)).Hash -ne $expected[$n]){throw "Unexpected source hash: $n"}
}
Write-Host 'SOURCE_HASHES=PASS'
$os=Get-CimInstance Win32_OperatingSystem
$arch=[System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()
if($arch -ne 'Arm64' -or $os.ProductType -ne 1 -or [int]$os.BuildNumber -lt 22000 -or [int]$os.BuildNumber -gt 29999){throw 'Not a verified Windows 11 ARM64 client'}
Write-Host "HOST_ARCH=$arch"
Write-Host "BUILD=$($os.BuildNumber)"
$smartReady=$false
$work=Join-Path $env:RUNNER_TEMP 'SafeDiagnostics_dependency_7_5'
New-Item -ItemType Directory -Path $work -ErrorAction Stop | Out-Null
try {
$setup=Join-Path $work 'smartmontools-7.5.win32-setup.exe'
$download='https://github.com/smartmontools/smartmontools/releases/download/RELEASE_7_5/smartmontools-7.5.win32-setup.exe'
Invoke-WebRequest -Uri $download -OutFile $setup -TimeoutSec 90
$setupHash=(Get-FileHash $setup).Hash
Write-Host "DEPENDENCY_SHA256=$setupHash"
Write-Host "DEPENDENCY_BYTES=$((Get-Item $setup).Length)"
if($setupHash -ne '896337FCC253220614CF8CDBD5CF2321C5AA326A37A04160A672A281E6104C70'){throw 'Unexpected official release SHA256'}
Write-Host 'DEPENDENCY_INSTALLER_HASH=PASS'
$seven=(Get-Command 7z.exe -ErrorAction SilentlyContinue).Source
if(-not $seven){$seven=Join-Path $env:ProgramFiles '7-Zip\7z.exe'}
if(-not (Test-Path $seven)){throw 'Runner 7-Zip unavailable; do not install unverified software'}
$extract=Join-Path $work 'extract'
& $seven x $setup "-o$extract" -y | Out-Null
if($LASTEXITCODE -ne 0){throw 'Dependency archive extraction failed'}
$deps=@{
 'x86\smartctl.exe'=@('smartctl.exe','3084B7B54252CFAA9B1E50C3B4F555D84185BA12C82EBB0EBC0443102B573D12')
 'x64\smartctl.exe'=@('smartctl.exe','B5DB94E5082C042BE44994B7A4FA8F7B5C8E713B2AB1C9A560D8F7A7995EA27D')
 'drivedb.h'=@('drivedb.h','DD39C6A520D38895DA61923FE26FE7C9C5EB3F42325F2E4477A06ED7A61966D0')
 'COPYING.txt'=@('COPYING.txt','189B1AF95D661151E054CEA10C91B3D754E4DE4D3FECFB074C1FB29476F7167B')
}
foreach($n in $deps.Keys){
 $dep=$deps[$n]
 $matches=@(Get-ChildItem $extract -Recurse -File -Filter $dep[0] | Where-Object {(Get-FileHash $_.FullName).Hash -eq $dep[1]})
 if($matches.Count -ne 1){throw "Exact dependency unavailable: $n"}
 $dest=Join-Path "$kit\Smart" $n
 New-Item -ItemType Directory -Force -Path (Split-Path $dest) | Out-Null
 Copy-Item $matches[0].FullName $dest
}
$exe=Join-Path $kit 'Smart\x86\smartctl.exe'
$ver=(& $exe --version 2>&1 | Out-String)
$versionExit=$LASTEXITCODE
if($versionExit -ne 0 -or $ver -notmatch 'smartctl 7\.5' -or $ver -notmatch 'i686'){throw 'x86 smartctl emulation did not execute correctly'}
$smartReady=$true
Write-Host 'X86_SMARTCTL_EMULATION_EXIT=0'
} catch {
 Write-Host ('SMART_DEPENDENCY_GATE=FAILED: '+$_.Exception.Message)
 # Remove only verified test dependencies from this disposable checkout if incomplete.
 foreach($n in @('x86\smartctl.exe','x64\smartctl.exe','drivedb.h','COPYING.txt')){
  $f=Join-Path "$kit\Smart" $n
  if(Test-Path -LiteralPath $f){Remove-Item -LiteralPath $f -Force}
 }
}
Push-Location $kit
try {
 $out=Join-Path $work 'core_console.txt'
 & cmd.exe /d /c Start_Diagnostic.cmd *> $out
 $coreExit=$LASTEXITCODE
} finally {Pop-Location}
$core=Get-Content -Raw (Join-Path $kit 'LatestDiagnostics.txt')
$compat=Get-Content -Raw (Join-Path $kit 'LatestReport.txt')
$smart=Get-Content -Raw (Join-Path $kit 'LatestSmart.txt')
$info=@(
 'SCOPE=VIRTUAL_MACHINE_EXECUTION_ONLY'
 "HOST_ARCH=$arch"
 "BUILD=$($os.BuildNumber)"
 "CORE_EXIT=$coreExit"
 'PHYSICAL_ACCEPTANCE=NOT_TESTED'
)
$info += @($compat -split '\r?\n' | Where-Object {$_ -match '^(ARCH|OS|STATUS)='})
$info += @($core -split '\r?\n'|Where-Object {$_ -match '^(SUMMARY_OK|DIAGNOSTICS_STATUS|SMART_MODULE_EXIT)='})
$info += @($smart -split '\r?\n'|Where-Object {$_ -match '^(ARCH_ROUTE|SMART_SCAN_EXIT|SMART_SUMMARY_READ_OK|SMART_STATUS)='})
$info | ForEach-Object {Write-Host $_}
if($coreExit -ne 0 -or $compat -notmatch '(?m)^ARCH=ARM64\r?$' -or $compat -notmatch '(?m)^OS=WIN11\r?$' -or $core -notmatch 'SUMMARY_REQUIRED_FAILED=0' -or $core -notmatch 'DIAGNOSTICS_STATUS=PASS_CORE_READ_ONLY'){throw 'ARM64 actual core acceptance criteria not met'}
Write-Host 'ARM64_VM_CORE=PASS'
if(-not $smartReady -or $smart -notmatch 'ARCH_ROUTE=X86_EMULATION_UNVERIFIED'){throw 'ARM64 SMART route not verified; core evidence remains separate'}
Write-Host 'ARM64_SMART_ROUTE=PASS_X86_EMULATION_EXECUTED'
# Public job records contain only bounded status markers, not diagnostic report contents.
