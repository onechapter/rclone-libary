param(
    [Parameter(Mandatory = $true)]
    [string]$AndroidHome,

    [Parameter(Mandatory = $true)]
    [string]$NdkRoot,

    [int]$AndroidApi = 28,
    [string]$GomobilePath = "gomobile",
    [string]$OutputDir = "dist",
    [string]$OutputBaseName = "rclone-android",
    [string]$BuildVersion = "",
    [string]$JavaPackage = "org.rclone",
    [string]$TargetArchitectures = "android/386,android/amd64,android/arm,android/arm64"
)

# CI-friendly script: build Android AAR without any machine-specific paths.
# Intended for GitHub Actions/Azure DevOps/Jenkins runners.

$ErrorActionPreference = "Stop"

function Get-BuildVersion {
    param([string]$ExplicitVersion)

    if ($ExplicitVersion) {
        return $ExplicitVersion
    }

    try {
        $gitVersion = git describe --tags --always --dirty 2>$null
        if ($LASTEXITCODE -eq 0 -and $gitVersion) {
            return $gitVersion.Trim()
        }
    }
    catch {
        # ignore and fallback
    }

    return (Get-Date -Format "yyyyMMdd-HHmmss")
}

function Normalize-VersionForFileName {
    param([string]$Version)
    return ($Version -replace "[^a-zA-Z0-9._-]", "-")
}

$resolvedVersion = Get-BuildVersion -ExplicitVersion $BuildVersion
$safeVersion = Normalize-VersionForFileName -Version $resolvedVersion

if (-not (Get-Command $GomobilePath -ErrorAction SilentlyContinue)) {
    Write-Host "Error: gomobile command not found: $GomobilePath" -ForegroundColor Red
    exit 1
}

if (-not (Test-Path $AndroidHome)) {
    Write-Host "Error: AndroidHome path not found: $AndroidHome" -ForegroundColor Red
    exit 1
}

if (-not (Test-Path $NdkRoot)) {
    Write-Host "Error: NdkRoot path not found: $NdkRoot" -ForegroundColor Red
    exit 1
}

if (-not (Test-Path $OutputDir)) {
    New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
}

$outputFileName = "$OutputBaseName-$safeVersion.aar"
$outputFilePath = Join-Path $OutputDir $outputFileName
$latestPath = Join-Path $OutputDir "$OutputBaseName-latest.aar"

$env:ANDROID_HOME = $AndroidHome
$env:ANDROID_NDK_ROOT = $NdkRoot
Remove-Item Env:\ANDROID_NDK_HOME -ErrorAction SilentlyContinue
$env:ANDROID_API = "$AndroidApi"

Write-Host "=== CI Build rclone Android AAR ===" -ForegroundColor Green
Write-Host "ANDROID_HOME: $env:ANDROID_HOME" -ForegroundColor Yellow
Write-Host "ANDROID_NDK_ROOT: $env:ANDROID_NDK_ROOT" -ForegroundColor Yellow
Write-Host "ANDROID_API: $env:ANDROID_API" -ForegroundColor Yellow
Write-Host "Version: $resolvedVersion" -ForegroundColor Yellow
Write-Host "Output: $outputFilePath" -ForegroundColor Yellow

$buildArgs = @(
    "bind",
    "-v",
    "-target=$TargetArchitectures",
    "-androidapi=$AndroidApi",
    "-javapkg=$JavaPackage",
    "-o", $outputFilePath,
    "github.com/rclone/rclone/librclone/gomobile"
)

& $GomobilePath $buildArgs
if ($LASTEXITCODE -ne 0) {
    Write-Host "Build failed." -ForegroundColor Red
    exit 1
}

if (-not (Test-Path $outputFilePath)) {
    Write-Host "Error: output file missing: $outputFilePath" -ForegroundColor Red
    exit 1
}

Copy-Item $outputFilePath $latestPath -Force

Write-Host "Build successful." -ForegroundColor Green
Write-Host "Versioned artifact: $outputFilePath" -ForegroundColor Green
Write-Host "Latest artifact: $latestPath" -ForegroundColor Green
