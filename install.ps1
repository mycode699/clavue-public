<#
.SYNOPSIS
  clavue-v1 zero-Node native Go installer for Windows (amd64 / arm64).

.DESCRIPTION
  Installs native clavue-go.exe from mycode699/clavue-public (with feed.json
  fallback), verifies PE header + SHA-256 checksum (fail-closed), creates all
  8 CLI shims (.cmd, .ps1, POSIX sh), and prepends %USERPROFILE%\.clavue\bin
  to the User PATH before any legacy npm shim directory.

.EXAMPLE
  irm https://www.clavue.com/tui/install.ps1 | iex
#>
[CmdletBinding()]
param(
  [string]$Version = $env:CLAVUE_VERSION,
  [string]$InstallDir = $env:CLAVUE_BIN_DIR
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

# Enforce TLS 1.2 on Windows PowerShell 5.1
try {
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {
  # Ignore on PowerShell Core where TLS 1.2+ is default
}

$PublicRepo = if ($env:CLAVUE_PUBLIC_REPO) { $env:CLAVUE_PUBLIC_REPO } else { 'mycode699/clavue-public' }
$FeedUrl = 'https://www.clavue.com/tui/feed.json'
$OfficialDownloadBase = 'https://www.clavue.com/tui/download'
$DownloadBase = "https://github.com/$PublicRepo/releases/download"
$ReleasesApi = "https://api.github.com/repos/$PublicRepo/releases?per_page=20"

function Write-Step([string]$Msg) { Write-Host "▸ $Msg" -ForegroundColor Cyan }
function Write-Ok([string]$Msg)   { Write-Host "● $Msg" -ForegroundColor Green }
function Write-Warn([string]$Msg) { Write-Host "▲ $Msg" -ForegroundColor Yellow }

function Get-ClavueGoArch {
  try {
    $osArch = [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString().ToLowerInvariant()
    if ($osArch -eq 'arm64') { return 'arm64' }
    if ($osArch -eq 'x64' -or $osArch -eq 'amd64') { return 'amd64' }
  } catch {
    # Fallback for older .NET / PowerShell 5.1
  }
  $raw = if ($env:PROCESSOR_ARCHITEW6432) { $env:PROCESSOR_ARCHITEW6432 } else { $env:PROCESSOR_ARCHITECTURE }
  switch ($raw.ToUpperInvariant()) {
    'ARM64' { return 'arm64' }
    'AMD64' { return 'amd64' }
    'X86_64' { return 'amd64' }
    default { throw "Unsupported Windows architecture: $raw" }
  }
}

function Invoke-FetchText([string]$Url, [int]$TimeoutSec = 15) {
  try {
    $resp = Invoke-WebRequest -UseBasicParsing -TimeoutSec $TimeoutSec -Uri $Url
    if ($resp -and $resp.Content) {
      if ($resp.Content -is [byte[]]) {
        return [System.Text.Encoding]::UTF8.GetString($resp.Content)
      }
      return [string]$resp.Content
    }
  } catch {
    # Fall through to curl.exe
  }
  $curl = Get-Command curl.exe -ErrorAction SilentlyContinue
  if ($curl) {
    try {
      $out = & $curl.Source -fsSL --connect-timeout 10 --max-time $TimeoutSec --ssl-no-revoke $Url 2>$null
      if ($LASTEXITCODE -eq 0 -and $out) {
        return ($out -join "`n")
      }
    } catch {
      # Ignore native curl errors under ErrorActionPreference=Stop
    }
  }
  return $null
}

function Invoke-DownloadFile([string]$Url, [string]$OutFile, [int]$TimeoutSec = 90) {
  try {
    Invoke-WebRequest -UseBasicParsing -TimeoutSec $TimeoutSec -Uri $Url -OutFile $OutFile
    if (Test-Path -LiteralPath $OutFile) { return $true }
  } catch {
    if (Test-Path -LiteralPath $OutFile) { Remove-Item -LiteralPath $OutFile -Force -ErrorAction SilentlyContinue }
  }
  $curl = Get-Command curl.exe -ErrorAction SilentlyContinue
  if ($curl) {
    try {
      & $curl.Source -fsSL --connect-timeout 10 --max-time $TimeoutSec --ssl-no-revoke -o $OutFile $Url 2>$null
      if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $OutFile)) {
        return $true
      }
    } catch {
      if (Test-Path -LiteralPath $OutFile) { Remove-Item -LiteralPath $OutFile -Force -ErrorAction SilentlyContinue }
    }
  }
  return $false
}

function Parse-ChecksumForAsset([string]$Body, [string]$AssetName) {
  if (-not $Body) { return '' }
  foreach ($line in ($Body -split "\r?\n")) {
    $t = $line.Trim()
    if (-not $t) { continue }
    $parts = $t -split '\s+'
    if ($parts.Length -lt 2) { continue }
    $hash = $parts[0].Trim().ToLowerInvariant()
    $file = $parts[1].Trim().TrimStart('*')
    if ($hash -match '^[a-f0-9]{64}$' -and ($file -eq $AssetName -or $file.EndsWith("/$AssetName"))) {
      return $hash
    }
  }
  return ''
}

function Test-ValidPEBinary([string]$FilePath) {
  if (-not (Test-Path -LiteralPath $FilePath)) { return $false }
  $fi = Get-Item -LiteralPath $FilePath
  if ($fi.Length -lt 1024) { return $false }
  $fs = [System.IO.File]::OpenRead($FilePath)
  try {
    $b0 = $fs.ReadByte()
    $b1 = $fs.ReadByte()
    return ($b0 -eq 0x4D -and $b1 -eq 0x5A) # 'MZ'
  } finally {
    $fs.Dispose()
  }
}

function Move-WithRetry([string]$Src, [string]$Dst) {
  $delays = @(100, 200, 400, 800, 1200)
  for ($i = 0; $i -le $delays.Length; $i++) {
    try {
      Move-Item -LiteralPath $Src -Destination $Dst -Force
      return
    } catch {
      if ($i -eq $delays.Length) { throw }
      Start-Sleep -Milliseconds $delays[$i]
    }
  }
}

$arch = Get-ClavueGoArch
$assetName = "clavue-go-windows-$arch.exe"

Write-Step "Resolving clavue-go (windows/$arch)..."
$feedData = $null
$feedText = Invoke-FetchText -Url $FeedUrl -TimeoutSec 10
if ($feedText) {
  try { $feedData = $feedText | ConvertFrom-Json } catch { $feedData = $null }
}

$targetVersion = if ($Version) { $Version.Trim().TrimStart('v', 'V') } else { '' }
if (-not $targetVersion -or $targetVersion -eq 'latest') {
  if ($feedData -and $feedData.latest -and $feedData.latest.version) {
    $targetVersion = ([string]$feedData.latest.version).Trim().TrimStart('v', 'V')
  }
}
if (-not $targetVersion -or $targetVersion -eq 'latest') {
  $relText = Invoke-FetchText -Url $ReleasesApi -TimeoutSec 15
  if ($relText) {
    try {
      $rels = $relText | ConvertFrom-Json
      $bestVer = $null
      foreach ($r in $rels) {
        if ($r.draft -or $r.prerelease) { continue }
        $tag = [string]$r.tag_name
        if ($tag -match '^v((?:[1-7]|[1-9]\d+)\.\d+\.\d+)$') {
          $cand = $Matches[1]
          if (-not $bestVer -or ([version]$cand -gt [version]$bestVer)) {
            $bestVer = $cand
          }
        }
      }
      if ($bestVer) { $targetVersion = $bestVer }
    } catch {
      # Ignore API parse failure
    }
  }
}
if (-not $targetVersion) {
  throw "Unable to resolve latest clavue-go version from feed.json or GitHub Releases."
}

$tag = "v$targetVersion"
$customReleaseBase = if ($env:CLAVUE_GO_RELEASE_BASE) { $env:CLAVUE_GO_RELEASE_BASE.TrimEnd('/') } else { '' }
$officialUrl = "$OfficialDownloadBase/$tag/$assetName"
$githubUrl = "$DownloadBase/$tag/$assetName"
$officialSumsUrl = "$OfficialDownloadBase/$tag/SHA256SUMS.txt"
$githubSumsUrl = "$DownloadBase/$tag/SHA256SUMS.txt"

$feedSha = ''
$feedUrlMatch = ''
if ($feedData -and $feedData.latest -and ([string]$feedData.latest.version).Trim().TrimStart('v', 'V') -eq $targetVersion) {
  foreach ($t in @($feedData.targets)) {
    if ($t.os -eq 'windows' -and $t.arch -eq $arch) {
      if ($t.sha256) { $feedSha = ([string]$t.sha256).Trim().ToLowerInvariant() }
      if ($t.url)    { $feedUrlMatch = ([string]$t.url).Trim() }
      break
    }
  }
}

$candidateUrls = New-Object System.Collections.Generic.List[string]
if ($customReleaseBase) {
  $candidateUrls.Add("$customReleaseBase/$assetName")
} else {
  foreach ($u in @($feedUrlMatch, $officialUrl, $githubUrl)) {
    if ($u -and -not $candidateUrls.Contains($u)) {
      $candidateUrls.Add($u)
    }
  }
}

$tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("clavue-install-" + [System.Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
try {
  $staged = Join-Path $tmpDir $assetName
  Write-Step "Downloading $assetName ($targetVersion)..."
  $downloaded = $false
  $lastDlError = ''
  foreach ($url in $candidateUrls) {
    if (Test-Path -LiteralPath $staged) { Remove-Item -LiteralPath $staged -Force -ErrorAction SilentlyContinue }
    if (Invoke-DownloadFile -Url $url -OutFile $staged -TimeoutSec 90) {
      if (Test-ValidPEBinary $staged) {
        $downloaded = $true
        break
      }
      Remove-Item -LiteralPath $staged -Force -ErrorAction SilentlyContinue
      $lastDlError = "Downloaded payload from $url is not a valid Windows PE executable (proxy/HTML response rejected)."
    } else {
      $lastDlError = "Failed to download $assetName from $url"
    }
  }
  if (-not $downloaded) {
    throw ($lastDlError ? $lastDlError : "Failed to download $assetName")
  }

  $expectedSha = ''
  if (-not $customReleaseBase -and $feedSha) {
    $expectedSha = $feedSha
  }
  $sumsCandidates = New-Object System.Collections.Generic.List[string]
  if ($customReleaseBase) {
    $sumsCandidates.Add("$customReleaseBase/SHA256SUMS.txt")
  } else {
    $sumsCandidates.Add($officialSumsUrl)
    $sumsCandidates.Add($githubSumsUrl)
  }
  if (-not $expectedSha) {
    foreach ($sUrl in $sumsCandidates) {
      $sumsText = Invoke-FetchText -Url $sUrl -TimeoutSec 20
      if ($sumsText) {
        $expectedSha = Parse-ChecksumForAsset -Body $sumsText -AssetName $assetName
        if ($expectedSha) { break }
      }
    }
  }
  if (-not $expectedSha -and $env:CLAVUE_INSTALL_REQUIRE_CHECKSUM -ne '0') {
    throw "Checksum verification required for $assetName (SHA256SUMS.txt unavailable; set CLAVUE_INSTALL_REQUIRE_CHECKSUM=0 to bypass)."
  }
  if ($expectedSha) {
    $actualSha = (Get-FileHash -LiteralPath $staged -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actualSha -ne $expectedSha) {
      throw "SHA-256 mismatch for $assetName (expected $expectedSha, got $actualSha)"
    }
    Write-Ok "Verified SHA-256 checksum ($actualSha)"
  }

  $clavueHome = if ($env:CLAVUE_HOME) { $env:CLAVUE_HOME } else { Join-Path $env:USERPROFILE '.clavue' }
  $binDir = if ($InstallDir) { $InstallDir } else { Join-Path $clavueHome 'bin' }
  New-Item -ItemType Directory -Path $binDir -Force | Out-Null
  $targetBin = Join-Path $binDir 'clavue-go.exe'

  # Sweep leftover .old-* displaced binaries
  Get-ChildItem -LiteralPath $binDir -Filter 'clavue-go.exe.old-*' -ErrorAction SilentlyContinue | ForEach-Object {
    Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue
  }

  # Backup existing binary (keep newest 3)
  if (Test-Path -LiteralPath $targetBin) {
    $backupDir = Join-Path $clavueHome 'backups'
    New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
    $oldVer = 'prev'
    try {
      $verOut = & $targetBin --version 2>$null
      if ($verOut -match '\b(\d+\.\d+\.\d+)\b') { $oldVer = $Matches[1] }
    } catch {}
    $epoch = [int64]((Get-Date).ToUniversalTime() - [datetime]'1970-01-01T00:00:00Z').TotalSeconds
    $backupPath = Join-Path $backupDir "clavue-go-$oldVer-go-$epoch.exe"
    Copy-Item -LiteralPath $targetBin -Destination $backupPath -Force -ErrorAction SilentlyContinue
    Get-ChildItem -LiteralPath $backupDir -Filter 'clavue-go-*' -ErrorAction SilentlyContinue |
      Sort-Object LastWriteTime -Descending |
      Select-Object -Skip 3 |
      Remove-Item -Force -ErrorAction SilentlyContinue
  }

  $tmpTarget = Join-Path $binDir ("clavue-go.exe.tmp-" + $PID)
  Copy-Item -LiteralPath $staged -Destination $tmpTarget -Force
  try {
    Move-WithRetry -Src $tmpTarget -Dst $targetBin
  } catch {
    if (Test-Path -LiteralPath $targetBin) {
      $displaced = "$targetBin.old-$PID"
      Move-WithRetry -Src $targetBin -Dst $displaced
      Move-WithRetry -Src $tmpTarget -Dst $targetBin
      Remove-Item -LiteralPath $displaced -Force -ErrorAction SilentlyContinue
    } else {
      throw
    }
  }

  $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
  [System.IO.File]::WriteAllText((Join-Path $binDir '.clavue-go-version'), "$targetVersion`n", $utf8NoBom)
  $pinFile = Join-Path $binDir '.clavue-go-pinned'
  if (Test-Path -LiteralPath $pinFile) { Remove-Item -LiteralPath $pinFile -Force -ErrorAction SilentlyContinue }

  & $targetBin install-links --dir $binDir --target $targetBin | Out-Null

  # Prepend $binDir to User PATH so it takes precedence over %APPDATA%\npm
  $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
  $normBin = $binDir.TrimEnd('\')
  $parts = @()
  if ($userPath) {
    $parts = @($userPath -split ';' | Where-Object { $_ -and ($_.Trim().TrimEnd('\') -ine $normBin) })
  }
  $newUserPath = (@($binDir) + $parts) -join ';'
  [Environment]::SetEnvironmentVariable('Path', $newUserPath, 'User')

  $procParts = @($env:PATH -split ';' | Where-Object { $_ -and ($_.Trim().TrimEnd('\') -ine $normBin) })
  $env:PATH = (@($binDir) + $procParts) -join ';'

  Write-Ok "Installed native clavue-go $targetVersion -> $targetBin"
  Write-Ok "Aliases ready (.cmd + .ps1): cla, clavue, clavue-v1, clavue-go, agent, bot, si, ai"
  & $targetBin --version

  $npmDir = Join-Path $env:APPDATA 'npm'
  $shadowPaths = New-Object System.Collections.Generic.List[string]
  if ((Test-Path -LiteralPath (Join-Path $npmDir 'clavue.cmd')) -or (Test-Path -LiteralPath (Join-Path $npmDir 'clavue.ps1'))) {
    $shadowPaths.Add($npmDir)
  }
  $allCmds = Get-Command clavue, clavue-v1 -All -ErrorAction SilentlyContinue
  foreach ($cmdInfo in $allCmds) {
    $src = $cmdInfo.Source
    if ($src) {
      $cmdDir = (Split-Path -Parent $src).TrimEnd('\')
      if ($cmdDir -ine $normBin -and -not $shadowPaths.Contains($src)) {
        $shadowPaths.Add($src)
      }
    }
  }
  if ($shadowPaths.Count -gt 0) {
    $shadowList = $shadowPaths -join ', '
    Write-Warn "Legacy npm shim detected ($shadowList). $binDir is now prepended ahead of it in User PATH (open a new terminal, or run: npm uninstall -g clavue-v1)."
  }
} finally {
  if (Test-Path -LiteralPath $tmpDir) {
    Remove-Item -LiteralPath $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
  }
}
