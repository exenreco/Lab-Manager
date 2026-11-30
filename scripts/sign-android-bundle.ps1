param(
    [Parameter(Mandatory = $true)][string]$Bundle,
    [string]$Output = 'dist/mobile/Lab-Manager-play-upload.aab'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root
$source = (Resolve-Path -LiteralPath $Bundle).Path
if ([IO.Path]::GetExtension($source) -ne '.aab') { throw 'Expected an Android App Bundle.' }
$jdk = Get-ChildItem (Join-Path $root 'tools/java') -Directory |
    Where-Object { Test-Path (Join-Path $_.FullName 'bin/jarsigner.exe') } |
    Select-Object -First 1
if (!$jdk) { throw 'A JDK with keytool and jarsigner is required in tools/java.' }
$private = Join-Path $root 'release-private/android-upload'
New-Item -ItemType Directory -Force $private | Out-Null
$key = Join-Path $private 'upload.p12'
$passwordFile = Join-Path $private 'password.dpapi'
if (!(Test-Path $passwordFile)) {
    if (Test-Path $key) { throw 'Upload key exists but its protected password is missing.' }
    $bytes = [byte[]]::new(48)
    [Security.Cryptography.RandomNumberGenerator]::Fill($bytes)
    $secret = ConvertTo-SecureString ([Convert]::ToBase64String($bytes)) -AsPlainText -Force
    $secret | ConvertFrom-SecureString | Set-Content -LiteralPath $passwordFile
}
$secret = Get-Content -LiteralPath $passwordFile | ConvertTo-SecureString
$plain = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secret)
try {
    # Environment delivery avoids placing the password in process command lines.
    $env:LAB_MANAGER_UPLOAD_PASSWORD = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($plain)
    if (!(Test-Path $key)) {
        & (Join-Path $jdk.FullName 'bin/keytool.exe') -genkeypair -keystore $key `
            -storetype PKCS12 -storepass:env LAB_MANAGER_UPLOAD_PASSWORD `
            -alias lab-manager-upload -keyalg RSA -keysize 3072 -sigalg SHA256withRSA `
            -validity 10000 -dname 'CN=Lab Manager Upload, O=Exenreco Bell' -noprompt
        if ($LASTEXITCODE) { throw 'Could not create the persistent upload key.' }
    }
    $target = [IO.Path]::GetFullPath((Join-Path $root $Output))
    if (!$target.StartsWith((Join-Path $root 'dist') + [IO.Path]::DirectorySeparatorChar,
            [StringComparison]::OrdinalIgnoreCase)) { throw 'Output must stay inside dist.' }
    New-Item -ItemType Directory -Force (Split-Path $target -Parent) | Out-Null
    # Replace the CI preview signature without modifying app contents.
    $strip = @'
import sys, zipfile
with zipfile.ZipFile(sys.argv[1]) as source, zipfile.ZipFile(sys.argv[2], 'w') as target:
    for entry in source.infolist():
        name = entry.filename.upper()
        signature = name == 'META-INF/MANIFEST.MF' or (name.startswith('META-INF/') and name.endswith(('.SF', '.RSA', '.DSA', '.EC')))
        if not signature:
            target.writestr(entry, source.read(entry.filename))
'@
    $strip | python -X utf8 - $source $target
    if ($LASTEXITCODE) { throw 'Could not prepare the bundle signature.' }
    & (Join-Path $jdk.FullName 'bin/jarsigner.exe') -keystore $key `
        -storepass:env LAB_MANAGER_UPLOAD_PASSWORD -sigalg SHA256withRSA `
        -digestalg SHA-256 $target lab-manager-upload
    if ($LASTEXITCODE) { throw 'Bundle signing failed.' }
    & (Join-Path $jdk.FullName 'bin/jarsigner.exe') -verify $target
    if ($LASTEXITCODE) { throw 'Bundle verification failed.' }
    & (Join-Path $jdk.FullName 'bin/keytool.exe') -exportcert -rfc -keystore $key `
        -storepass:env LAB_MANAGER_UPLOAD_PASSWORD -alias lab-manager-upload `
        -file (Join-Path $private 'upload-certificate.pem')
    if ($LASTEXITCODE) { throw 'Could not export the public upload certificate.' }
    Write-Host "Signed upload bundle: $target"
    Write-Host 'Preserve release-private/android-upload. Its password is protected for this Windows user.'
} finally {
    Remove-Item Env:LAB_MANAGER_UPLOAD_PASSWORD -ErrorAction SilentlyContinue
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($plain)
}
