<#
.SYNOPSIS
  Prepares a Windows Server to receive IIS deploys from GitHub Actions:
  IIS + ASP.NET Core Hosting Bundle, the tools the deploy job uses (Git Bash, jq, yq),
  the site and app pool from the vars file, and a self-hosted runner registered as a service.

.DESCRIPTION
  Run it in the server as Administrator (Windows PowerShell 5.1 is fine). It is idempotent:
  what already exists is kept. The registration token is asked for interactively and never
  written to disk or printed; get it from the repo: Settings > Actions > Runners > New
  self-hosted runner (it is valid for 1 hour).

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\setup-iis-runner.ps1
#>
[CmdletBinding()]
param(
  [string]$RepoUrl = 'https://github.com/thesebaz007/14441-api-consumer-dotnet',
  [string]$Label = 'iis-dev',
  [string]$SiteName = 'SampleApi-Dev',
  [string]$AppPoolName = 'SampleApi-Dev',
  [string]$PhysicalPath = 'C:\Sites\Dev\SampleApi',
  [string]$BackupFolder = 'C:\Backup\Dev\SampleApi',
  [int]$Port = 8081,
  [string]$RunnerDir = 'C:\actions-runner',
  [string]$ToolsDir = 'C:\tools'
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'   # Invoke-WebRequest is very slow with the progress bar
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
  [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) { throw 'Run this script as Administrator.' }

function Step($text) { Write-Host "`n==> $text" -ForegroundColor Cyan }
function Get-Release($repo) {
  Invoke-RestMethod "https://api.github.com/repos/$repo/releases/latest" -Headers @{ 'User-Agent' = 'setup-iis-runner' }
}
function Get-File($url, $out) {
  Invoke-WebRequest -Uri $url -OutFile $out -UseBasicParsing -Headers @{ 'User-Agent' = 'setup-iis-runner' }
}
function Add-MachinePath([string[]]$dirs) {
  $current = [Environment]::GetEnvironmentVariable('Path', 'Machine') -split ';' | Where-Object { $_ }
  $missing = $dirs | Where-Object { $current -notcontains $_ }
  if ($missing) {
    # Prepend: Git's bash must win over C:\Windows\System32\bash.exe (WSL) if it exists.
    [Environment]::SetEnvironmentVariable('Path', (($missing + $current) -join ';'), 'Machine')
  }
  $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine')
}
$tmp = Join-Path $env:TEMP 'setup-iis-runner'
New-Item -ItemType Directory -Force $tmp, $ToolsDir | Out-Null

# --------------------------------------------------------------------------- 1. IIS
Step 'IIS (Web-Server + management tools)'
$features = 'Web-Server', 'Web-Mgmt-Console', 'Web-Scripting-Tools'
$r = Install-WindowsFeature -Name $features
if ($r.RestartNeeded -eq 'Yes') { Write-Warning 'Windows asks for a restart; run this script again afterwards.' }
Import-Module WebAdministration

# --------------------------------------------------------------------------- 2. Hosting Bundle
Step 'ASP.NET Core Hosting Bundle (.NET 10, latest patch)'
$meta = Invoke-RestMethod 'https://builds.dotnet.microsoft.com/dotnet/release-metadata/10.0/releases.json'
$latest = $meta.releases | Where-Object { $_.'release-version' -eq $meta.'latest-release' } | Select-Object -First 1
$hb = $latest.'aspnetcore-runtime'.files | Where-Object { $_.name -eq 'dotnet-hosting-win.exe' } | Select-Object -First 1
$aspnetDir = 'C:\Program Files\dotnet\shared\Microsoft.AspNetCore.App\' + $latest.'aspnetcore-runtime'.version
if (Test-Path $aspnetDir) {
  Write-Host "Already installed: $($latest.'aspnetcore-runtime'.version)"
} else {
  $exe = Join-Path $tmp 'dotnet-hosting-win.exe'
  Get-File $hb.url $exe
  $hash = (Get-FileHash $exe -Algorithm SHA512).Hash
  if ($hash -ne $hb.hash.ToUpper()) { throw 'Hosting Bundle: SHA512 mismatch' }
  $p = Start-Process $exe -ArgumentList '/install', '/quiet', '/norestart' -Wait -PassThru
  if ($p.ExitCode -notin 0, 3010) { throw "Hosting Bundle installer exit code $($p.ExitCode)" }
  & net stop was /y | Out-Null; & net start w3svc | Out-Null   # IIS picks up the ASP.NET Core module
  Write-Host "Installed $($latest.'aspnetcore-runtime'.version)"
}

# --------------------------------------------------------------------------- 3. Tools for the deploy job
Step 'Git for Windows (bash, find, sha256sum), jq, yq'
$gitBash = 'C:\Program Files\Git\bin\bash.exe'
if (-not (Test-Path $gitBash)) {
  $rel = Get-Release 'git-for-windows/git'
  $asset = $rel.assets | Where-Object { $_.name -match '^Git-[\d.]+-64-bit\.exe$' } | Select-Object -First 1
  $exe = Join-Path $tmp $asset.name
  Get-File $asset.browser_download_url $exe
  $p = Start-Process $exe -ArgumentList '/VERYSILENT', '/NORESTART', '/NOCANCEL', '/SP-', '/SUPPRESSMSGBOXES' -Wait -PassThru
  if ($p.ExitCode -ne 0) { throw "Git installer exit code $($p.ExitCode)" }
}
$jq = Join-Path $ToolsDir 'jq.exe'
if (-not (Test-Path $jq)) {
  $asset = (Get-Release 'jqlang/jq').assets | Where-Object { $_.name -eq 'jq-windows-amd64.exe' }
  Get-File $asset.browser_download_url $jq
}
$yq = Join-Path $ToolsDir 'yq.exe'
if (-not (Test-Path $yq)) {
  $asset = (Get-Release 'mikefarah/yq').assets | Where-Object { $_.name -eq 'yq_windows_amd64.exe' }
  Get-File $asset.browser_download_url $yq
}
Add-MachinePath @('C:\Program Files\Git\bin', 'C:\Program Files\Git\usr\bin', $ToolsDir)
if (Test-Path "$env:WINDIR\System32\bash.exe") {
  Write-Warning 'System32\bash.exe (WSL) exists; Git bash was put first in PATH so the runner uses it.'
}
& $gitBash -lc 'echo "bash $BASH_VERSION"; command -v find sha256sum >/dev/null && echo "find/sha256sum OK"'
& $jq --version; & $yq --version

# --------------------------------------------------------------------------- 4. Site and app pool
Step "IIS site '$SiteName' (port $Port) and app pool '$AppPoolName'"
New-Item -ItemType Directory -Force $PhysicalPath, $BackupFolder | Out-Null
if (-not (Test-Path "IIS:\AppPools\$AppPoolName")) {
  New-WebAppPool -Name $AppPoolName | Out-Null
}
Set-ItemProperty "IIS:\AppPools\$AppPoolName" -Name managedRuntimeVersion -Value ''   # No Managed Code
if (-not (Test-Path "IIS:\Sites\$SiteName")) {
  New-Website -Name $SiteName -PhysicalPath $PhysicalPath -ApplicationPool $AppPoolName -Port $Port | Out-Null
}
Get-Website -Name $SiteName | Format-Table Name, State, PhysicalPath, @{ n = 'Bindings'; e = { $_.bindings.Collection.bindingInformation } }

# --------------------------------------------------------------------------- 5. Runner
Step "GitHub Actions runner -> $RepoUrl (label $Label)"
if (Test-Path (Join-Path $RunnerDir '.runner')) {
  Write-Host "A runner is already configured in $RunnerDir; nothing to do. To re-register: .\config.cmd remove, then run this script again."
} else {
  $rel = Get-Release 'actions/runner'
  $ver = $rel.tag_name.TrimStart('v')
  $zipName = "actions-runner-win-x64-$ver.zip"
  $asset = $rel.assets | Where-Object { $_.name -eq $zipName }
  $zip = Join-Path $tmp $zipName
  Get-File $asset.browser_download_url $zip
  if ($rel.body -match '<!-- BEGIN SHA win-x64 -->([0-9a-f]{64})<!-- END SHA win-x64 -->') {
    if ((Get-FileHash $zip -Algorithm SHA256).Hash -ne $Matches[1].ToUpper()) { throw 'runner zip: SHA256 mismatch' }
    Write-Host "runner ${ver}: SHA256 verified"
  } else {
    Write-Warning 'Could not read the expected SHA256 from the release notes; continuing.'
  }
  New-Item -ItemType Directory -Force $RunnerDir | Out-Null
  Expand-Archive -LiteralPath $zip -DestinationPath $RunnerDir -Force

  $secure = Read-Host -AsSecureString "Registration token (repo > Settings > Actions > Runners > New self-hosted runner)"
  $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
  try {
    $token = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
    Push-Location $RunnerDir
    # LocalSystem: the deploy job stops/starts app pools and writes under C:\Sites.
    & .\config.cmd --unattended --url $RepoUrl --token $token --name $env:COMPUTERNAME `
      --labels $Label --work _work --runasservice --windowslogonaccount 'NT AUTHORITY\SYSTEM' --replace
    if ($LASTEXITCODE -ne 0) { throw "config.cmd exit code $LASTEXITCODE" }
  } finally {
    Pop-Location
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
    Remove-Variable token -ErrorAction SilentlyContinue
  }
}
Get-Service 'actions.runner.*' | Format-Table Name, Status, StartType

Step 'Done'
Write-Host "The runner should show as Idle in $RepoUrl/settings/actions/runners with label '$Label'."
Write-Host "Site: http://localhost:$Port  (empty until the first deploy)."
