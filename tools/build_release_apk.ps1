<#
.SYNOPSIS
    Safely builds, signs, and verifies a Release APK for PROJECT ECLIPSE: SOUL AWAKENING.
    Never writes keystore paths or passwords into export_presets.cfg or Git.

.EXAMPLE
    $env:ECLIPSE_KEYSTORE_PATH = "C:\Users\kiend\eclipse-secrets\eclipse-release.keystore"
    $env:ECLIPSE_KEYSTORE_ALIAS = "eclipse_release"
    .\tools\build_release_apk.ps1
#>

[CmdletBinding()]
param(
	[string]$GodotExe = "E:\Godot_v4.8-stable_win64_console.exe",
	[string]$JavaHome = "C:\Program Files\Eclipse Adoptium\jdk-25.0.5.10002-hotspot",
	[string]$AndroidSdk = "$env:LOCALAPPDATA\Android\Sdk",
	[string]$VersionTag = "v1.0.0"
)

$ErrorActionPreference = "Stop"
$ProjectDir = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$BuildsDir = Join-Path $ProjectDir "builds"
New-Item -ItemType Directory -Path $BuildsDir -Force | Out-Null

$KeystorePath = $env:ECLIPSE_KEYSTORE_PATH
if (-not $KeystorePath) {
	$KeystorePath = Read-Host "Nhap duong dan toi file Release Keystore (vd: C:\Users\kiend\eclipse-secrets\eclipse-release.keystore)"
}
if (-not (Test-Path $KeystorePath)) {
	throw "Khong tim thay keystore tai: $KeystorePath"
}

$KeyAlias = $env:ECLIPSE_KEYSTORE_ALIAS
if (-not $KeyAlias) {
	$KeyAlias = Read-Host "Nhap Key Alias (mac dinh: eclipse_release)"
	if (-not $KeyAlias) { $KeyAlias = "eclipse_release" }
}

$KeyPass = $env:ECLIPSE_KEYSTORE_PASS
if (-not $KeyPass) {
	$sec = Read-Host "Nhap mat khau Keystore (an khi go)" -AsSecureString
	$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec)
	try { $KeyPass = [Runtime.InteropServices.Marshal]::PtrToStringAuto($bstr) }
	finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
}

$env:JAVA_HOME = $JavaHome
$env:ANDROID_HOME = $AndroidSdk
$env:ANDROID_SDK_ROOT = $AndroidSdk

# Export unsigned release APK via temporary env override (never modifies export_presets.cfg on disk)
$UnsignedApk = Join-Path $BuildsDir "PROJECT_ECLIPSE_SOUL_AWAKENING_${VersionTag}_unsigned.apk"
$SignedApk = Join-Path $BuildsDir "PROJECT_ECLIPSE_SOUL_AWAKENING_${VersionTag}_arm64.apk"

$env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH = $KeystorePath
$env:GODOT_ANDROID_KEYSTORE_RELEASE_USER = $KeyAlias
$env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = $KeyPass

try {
	Write-Host "=== 1. Exporting Release APK (arm64-v8a) ===" -ForegroundColor Cyan
	& $GodotExe --headless --path $ProjectDir --export-release "Android" $SignedApk
	if ($LASTEXITCODE -ne 0 -or -not (Test-Path $SignedApk)) {
		throw "Godot release export failed with exit code $LASTEXITCODE"
	}

	Write-Host "=== 2. Verifying APK Signature ===" -ForegroundColor Cyan
	$Apksigner = Join-Path $AndroidSdk "build-tools\36.1.0\apksigner.bat"
	& $Apksigner verify --verbose $SignedApk
	if ($LASTEXITCODE -ne 0) {
		throw "APK signature verification failed!"
	}

	Write-Host "=== 3. Verifying Permissions ===" -ForegroundColor Cyan
	$Aapt2 = Join-Path $AndroidSdk "build-tools\36.1.0\aapt2.exe"
	& $Aapt2 dump permissions $SignedApk

	$item = Get-Item $SignedApk
	$hash = (Get-FileHash -Path $SignedApk -Algorithm SHA256).Hash
	Write-Host ""
	Write-Host "RELEASE APK READY!" -ForegroundColor Green
	Write-Host ("  File   : {0}" -f $item.FullName)
	Write-Host ("  Size   : {0:N2} MB" -f ($item.Length / 1MB))
	Write-Host ("  SHA256 : {0}" -f $hash)
}
finally {
	Remove-Item Env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH -ErrorAction SilentlyContinue
	Remove-Item Env:GODOT_ANDROID_KEYSTORE_RELEASE_USER -ErrorAction SilentlyContinue
	Remove-Item Env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD -ErrorAction SilentlyContinue
	if (Test-Path $UnsignedApk) { Remove-Item $UnsignedApk -Force -ErrorAction SilentlyContinue }
}
