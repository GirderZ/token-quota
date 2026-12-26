$ErrorActionPreference = 'Stop'
Set-Location "$PSScriptRoot\.."
$version = (Get-Content VERSION -Raw).Trim()
dotnet build Windows/TokenQuota.csproj -c Release
if ($LASTEXITCODE) { throw 'Build failed' }

$bin = 'Windows/bin/Release/net48'
$package = 'dist/TokenQuota'
New-Item -ItemType Directory -Force $package | Out-Null
Copy-Item "$bin/TokenQuota.exe", "$bin/TokenQuota.exe.config", LICENSE, THIRD_PARTY_LICENSE.txt $package
$exe = "$package/TokenQuota.exe"
if ((Get-Item $exe).VersionInfo.ProductVersion -ne $version) { throw 'Version mismatch' }
$test = Start-Process $exe -ArgumentList '--self-test', 'dist/preview' -PassThru -Wait -NoNewWindow
if ($test.ExitCode) { throw "Self-test failed ($($test.ExitCode))" }
Compress-Archive -Path $package -DestinationPath "dist/TokenQuotaWindows-v$version.zip" -Force
