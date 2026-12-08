param(
    [string]$FlutterPath = 'flutter',
    [string]$GenerationEndpoint = '',
    [switch]$Launch
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') {
    throw 'Run this script inside Windows 10 or Windows 11.'
}
if (-not (Get-Command $FlutterPath -ErrorAction SilentlyContinue)) {
    throw 'Install Flutter and add its bin folder to PATH, or supply -FlutterPath.'
}
if ($GenerationEndpoint) {
    $endpoint = $null
    if ($GenerationEndpoint -ne $GenerationEndpoint.Trim() -or
        -not [Uri]::TryCreate($GenerationEndpoint, [UriKind]::Absolute, [ref]$endpoint) -or
        $endpoint.Scheme -ne 'https' -or -not $endpoint.Host -or
        $endpoint.UserInfo -or $GenerationEndpoint.Contains('?') -or
        $GenerationEndpoint.Contains('#') -or
        ([Uri]::UnescapeDataString($endpoint.AbsolutePath)).EndsWith('/')) {
        throw 'Use an HTTPS model endpoint with a path, no trailing slash, and no credentials, query parameters, or fragment.'
    }
}

function Invoke-Flutter {
    & $FlutterPath @args
    if ($LASTEXITCODE -ne 0) {
        throw "Flutter command failed with exit code $LASTEXITCODE."
    }
}

$project = Split-Path -Parent $PSScriptRoot
Push-Location $project
try {
    Invoke-Flutter --version
    Invoke-Flutter pub get
    $deviceOutput = Invoke-Flutter devices --machine
    $devices = ($deviceOutput -join [Environment]::NewLine) | ConvertFrom-Json
    $desktop = $devices | Where-Object { $_.id -eq 'windows' } | Select-Object -First 1
    if (-not $desktop) {
        throw 'Flutter cannot find the Windows desktop target. Run flutter doctor -v and enable Windows desktop support.'
    }
    $architecture = switch ($desktop.targetPlatform) {
        'windows-x64' { 'x64' }
        'windows-arm64' { 'arm64' }
        default { throw "Unsupported Windows target: $($desktop.targetPlatform)" }
    }
    Invoke-Flutter analyze
    Invoke-Flutter test
    $buildArguments = @('build', 'windows', '--release')
    if ($GenerationEndpoint) {
        $buildArguments += "--dart-define=DIA_GENERATION_ENDPOINT=$GenerationEndpoint"
    }
    Invoke-Flutter @buildArguments

    $release = Join-Path $project "build/windows/$architecture/runner/Release"
    $requiredFiles = @(
        'dietograms.exe',
        'flutter_windows.dll',
        'msvcp140.dll',
        'vcruntime140.dll',
        'data/app.so',
        'data/icudtl.dat',
        'data/flutter_assets/AssetManifest.bin',
        'data/flutter_assets/assets/dietograms-logo.png',
        'data/flutter_assets/assets/lato-400.ttf',
        'data/flutter_assets/assets/lato-700.ttf',
        'data/flutter_assets/assets/manrope-400.ttf',
        'data/flutter_assets/assets/manrope-600.ttf',
        'data/flutter_assets/assets/manrope-700.ttf'
    )
    foreach ($file in $requiredFiles) {
        if (-not (Test-Path -LiteralPath (Join-Path $release $file) -PathType Leaf)) {
            throw "The Windows bundle is incomplete. Missing $file."
        }
    }
    New-Item -ItemType Directory -Force -Path 'dist' | Out-Null
    $archive = Join-Path $project 'dist/Dietograms-Windows.zip'
    Compress-Archive -Path (Join-Path $release '*') -DestinationPath $archive -Force
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $package = [System.IO.Compression.ZipFile]::OpenRead($archive)
    try {
        $entries = @($package.Entries | ForEach-Object { $_.FullName.Replace('\', '/') })
        foreach ($file in $requiredFiles) {
            if ($entries -notcontains $file) {
                throw "The Windows ZIP is incomplete. Missing $file."
            }
        }
    }
    finally {
        $package.Dispose()
    }
    Write-Host "Windows app saved to $archive"
    Write-Host 'Extract the complete ZIP before opening dietograms.exe.'
    if ($Launch) {
        Start-Process -FilePath (Join-Path $release 'dietograms.exe') -WorkingDirectory $release
    }
}
finally {
    Pop-Location
}
