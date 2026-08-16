$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$androidRoot = Join-Path $projectRoot 'android'
$keystorePath = Join-Path $androidRoot 'app\zhiyi-release.keystore'
$propertiesPath = Join-Path $androidRoot 'key.properties'

if ((Test-Path -LiteralPath $keystorePath) -or (Test-Path -LiteralPath $propertiesPath)) {
    throw 'Release signing files already exist. They were not overwritten.'
}

$keytoolCommand = Get-Command keytool.exe -ErrorAction SilentlyContinue
$keytoolPath = if ($null -ne $keytoolCommand) { $keytoolCommand.Source } else { $null }
if ([string]::IsNullOrWhiteSpace($keytoolPath)) {
    $keytoolCandidates = @()
    if (-not [string]::IsNullOrWhiteSpace($env:JAVA_HOME)) {
        $keytoolCandidates += (Join-Path $env:JAVA_HOME 'bin\keytool.exe')
    }
    $keytoolCandidates += @(
        'C:\Program Files\Java\jdk-17\bin\keytool.exe'
        'C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe'
    )
    $keytoolPath = $keytoolCandidates |
        Where-Object { Test-Path -LiteralPath $_ } |
        Select-Object -First 1
}
if ([string]::IsNullOrWhiteSpace($keytoolPath)) {
    throw 'keytool.exe was not found. Install a JDK or configure JAVA_HOME first.'
}

Write-Host 'This creates the permanent Android release key.' -ForegroundColor Cyan
Write-Host 'Back up the keystore and password securely. Losing them may prevent future updates.' -ForegroundColor Yellow
$alias = Read-Host 'Key alias (press Enter for zhiyi)'
if ([string]::IsNullOrWhiteSpace($alias)) { $alias = 'zhiyi' }
$securePassword = Read-Host 'Create a strong release password (at least 8 characters)' -AsSecureString
$confirmPassword = Read-Host 'Enter the same password again' -AsSecureString

$passwordPtr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($securePassword)
$confirmPtr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($confirmPassword)
try {
    $password = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($passwordPtr)
    $confirmation = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($confirmPtr)
    if ($password.Length -lt 8) { throw 'The password must contain at least 8 characters.' }
    if ($password -ne $confirmation) { throw 'The two passwords do not match.' }

    & $keytoolPath -genkeypair -v `
        -keystore $keystorePath `
        -storepass $password `
        -keypass $password `
        -alias $alias `
        -keyalg RSA `
        -keysize 2048 `
        -validity 10000 `
        -dname 'CN=Zhiyi App, OU=Development, O=Zhiyi, L=Yanji, ST=Jilin, C=CN'
    if ($LASTEXITCODE -ne 0) { throw "keytool failed with exit code $LASTEXITCODE." }

    $properties = @(
        "storePassword=$password"
        "keyPassword=$password"
        "keyAlias=$alias"
        'storeFile=app/zhiyi-release.keystore'
    )
    [IO.File]::WriteAllLines($propertiesPath, $properties, [Text.UTF8Encoding]::new($false))
} finally {
    if ($passwordPtr -ne [IntPtr]::Zero) {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($passwordPtr)
    }
    if ($confirmPtr -ne [IntPtr]::Zero) {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($confirmPtr)
    }
    $password = $null
    $confirmation = $null
}

Write-Host ''
Write-Host 'Release signing is configured.' -ForegroundColor Green
Write-Host "Keystore: $keystorePath"
Write-Host "Properties: $propertiesPath"
Write-Host 'Do not send these files to anyone or commit them to Git.' -ForegroundColor Yellow
