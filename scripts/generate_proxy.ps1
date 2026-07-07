# generate_proxy.ps1
# Generates proxy DLL files from msobj140.dll:
#   - generated/msobj140.lib        - import library (created from DLL)
#   - generated/msobj140_proxy.def  - forwarder exports for all 32 names
#
# Usage:
#   1. Place msobj140.dll in the repository root
#   2. Run: powershell -ExecutionPolicy Bypass -File scripts/generate_proxy.ps1
#   3. Copy generated files to src/

param(
    [string]$DllPath = ".\msobj140.dll",
    [string]$OutputDir = ".\generated"
)

# Check if DLL exists
if (-not (Test-Path $DllPath)) {
    Write-Host "ERROR: msobj140.dll not found at '$DllPath'" -ForegroundColor Red
    Write-Host "Place msobj140.dll in the repository root or specify -DllPath parameter." -ForegroundColor Yellow
    exit 1
}

$DllFullPath = Resolve-Path $DllPath

if (-not (Test-Path $OutputDir)) {
    New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
}

# ---- Find tools ----
function Find-Tool {
    param([string]$Name, [string[]]$SearchPatterns)
    $tool = Get-Command $Name -ErrorAction SilentlyContinue
    if ($tool) { return $tool.Source }
    $vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
    if (Test-Path $vswhere) {
        $vsPath = & $vswhere -latest -property installationPath
        if ($vsPath) {
            foreach ($pattern in $SearchPatterns) {
                $resolved = $pattern -replace '{VS}', $vsPath
                $found = Get-ChildItem $resolved -ErrorAction SilentlyContinue | Select-Object -First 1
                if ($found) { return $found.FullName }
            }
        }
    }
    $commonPaths = @(
        "C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Tools\MSVC\*\bin\Hostx64\x64\$Name",
        "C:\Program Files\Microsoft Visual Studio\2022\Professional\VC\Tools\MSVC\*\bin\Hostx64\x64\$Name",
        "C:\Program Files\Microsoft Visual Studio\2022\Enterprise\VC\Tools\MSVC\*\bin\Hostx64\x64\$Name",
        "C:\Program Files (x86)\Microsoft Visual Studio\2019\Community\VC\Tools\MSVC\*\bin\Hostx64\x64\$Name",
        "C:\Program Files (x86)\Microsoft Visual Studio\2019\Professional\VC\Tools\MSVC\*\bin\Hostx64\x64\$Name",
        "C:\Program Files (x86)\Microsoft Visual Studio\2019\Enterprise\VC\Tools\MSVC\*\bin\Hostx64\x64\$Name",
        "C:\Program Files (x86)\Microsoft Visual Studio\2017\Community\VC\Tools\MSVC\*\bin\Hostx64\x64\$Name",
        "C:\Program Files (x86)\Microsoft Visual Studio\2017\Professional\VC\Tools\MSVC\*\bin\Hostx64\x64\$Name",
        "C:\Program Files (x86)\Microsoft Visual Studio\2017\Enterprise\VC\Tools\MSVC\*\bin\Hostx64\x64\$Name"
    )
    foreach ($pattern in $commonPaths) {
        $found = Get-ChildItem $pattern -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($found) { return $found.FullName }
    }
    return $null
}

$dumpbinPath = Find-Tool "dumpbin.exe" @(
    "{VS}\VC\Tools\MSVC\*\bin\Hostx64\x64\dumpbin.exe",
    "{VS}\VC\Tools\MSVC\*\bin\Hostx86\x64\dumpbin.exe",
    "{VS}\VC\bin\dumpbin.exe",
    "{VS}\Common7\IDE\dumpbin.exe"
)

$libPath = Find-Tool "lib.exe" @(
    "{VS}\VC\Tools\MSVC\*\bin\Hostx64\x64\lib.exe",
    "{VS}\VC\Tools\MSVC\*\bin\Hostx86\x64\lib.exe",
    "{VS}\VC\bin\lib.exe"
)

if (-not $dumpbinPath) { Write-Host "ERROR: dumpbin.exe not found!" -ForegroundColor Red; exit 1 }
if (-not $libPath) { Write-Host "ERROR: lib.exe not found!" -ForegroundColor Red; exit 1 }

Write-Host "Using dumpbin: $dumpbinPath" -ForegroundColor Gray
Write-Host "Using lib:     $libPath" -ForegroundColor Gray
Write-Host "Extracting exports from $DllFullPath ..." -ForegroundColor Cyan

$tempOutFile = [System.IO.Path]::GetTempFileName() + ".txt"

try {
    $cmdLine = "`"$dumpbinPath`" /exports `"$DllFullPath`" > `"$tempOutFile`" 2>&1"
    cmd /c $cmdLine

    $exports = @()
    $inExports = $false
    $lines = Get-Content $tempOutFile

    foreach ($line in $lines) {
        if ($line -match "ordinal\s+hint\s+RVA\s+name") {
            $inExports = $true
            continue
        }
        if ($inExports) {
            if ($line -match "^\s*Summary") { break }
            if ([string]::IsNullOrWhiteSpace($line)) { continue }
            $parts = $line.Trim() -split '\s+'
            if ($parts.Count -ge 4 -and $parts[0] -match '^\d+$') {
                $exports += $parts[3]
            }
        }
    }

    if ($exports.Count -eq 0) {
        Write-Host "ERROR: No exports found." -ForegroundColor Red
        Get-Content $tempOutFile | ForEach-Object { Write-Host "  $_" -ForegroundColor Gray }
        exit 1
    }

    Write-Host "Found $($exports.Count) exports." -ForegroundColor Green

    # ---- Step 1: Generate .def with forwarder exports for ALL names ----
    $defContent = @"
; msobj140_proxy.def - Forwarder exports for msobj140.dll
; Generated on $(Get-Date -Format "yyyy-MM-dd HH:mm:ss")
; Source: $DllPath
;
; All 32 exports (16 C++ decorated + 16 plain) are forwarded
; to the original msobj140.dll.

EXPORTS
"@
    foreach ($export in $exports) {
        $defContent += "`n    $export = msobj140.$export"
    }

    $defPath = Join-Path $OutputDir "msobj140_proxy.def"
    $defContent | Out-File -FilePath $defPath -Encoding UTF8 -Force
    Write-Host "Generated: $defPath" -ForegroundColor Green

    # ---- Step 2: Generate import library (.lib) from DLL ----
    Write-Host "Generating import library from msobj140.dll ..." -ForegroundColor Cyan
    $libOutPath = Join-Path $OutputDir "msobj140.lib"
    $defForLib = Join-Path $OutputDir "_msobj140_for_lib.def"

    $origDef = "EXPORTS`n"
    foreach ($export in $exports) {
        $origDef += "`n    $export"
    }
    $origDef | Out-File -FilePath $defForLib -Encoding UTF8 -Force

    $libCmdLine = "`"$libPath`" /def:`"$defForLib`" /machine:x64 /out:`"$libOutPath`" 2>&1"
    cmd /c $libCmdLine | Out-Null

    if (Test-Path $libOutPath) {
        Write-Host "Generated: $libOutPath" -ForegroundColor Green
    } else {
        Write-Host "ERROR: Failed to generate .lib file." -ForegroundColor Red
        exit 1
    }

    if (Test-Path $defForLib) { Remove-Item $defForLib -Force }

    Write-Host ""
    Write-Host "============================================" -ForegroundColor Cyan
    Write-Host "  Generation complete!" -ForegroundColor Green
    Write-Host "============================================" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "Copy files to src/:" -ForegroundColor White
    Write-Host "  copy generated\msobj140_proxy.def src\" -ForegroundColor Gray
    Write-Host "  copy generated\msobj140.lib src\" -ForegroundColor Gray
    Write-Host ""
    Write-Host "Then build:" -ForegroundColor White
    Write-Host "  cmake -B build -G `"Visual Studio 15 2017`" -A x64" -ForegroundColor Gray
    Write-Host "  cmake --build build --config Release" -ForegroundColor Gray
}
finally {
    if (Test-Path $tempOutFile) { Remove-Item $tempOutFile -Force }
}