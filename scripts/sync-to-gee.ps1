<#
.SYNOPSIS
  Mirror this repository into the Earth Engine Code Editor.

.DESCRIPTION
  Run it once with -GeeUser and -GeeRepo to set the remote up, then with no
  arguments every time afterwards. It pulls from GitHub and pushes to Earth
  Engine, so scripts appear in the Code Editor's Scripts panel without any
  copying and pasting.

  Earth Engine's Code Editor reads the master branch, so main is pushed to
  master there. Override with -GeeBranch if yours differs.

.EXAMPLE
  .\scripts\sync-to-gee.ps1 -GeeUser grace.emeruwa -GeeRepo forest-carbon
  .\scripts\sync-to-gee.ps1
#>

[CmdletBinding()]
param(
  [string]$GeeUser,
  [string]$GeeRepo,
  [string]$GeeBranch = 'master',
  [string]$LocalBranch = 'main',
  [switch]$SkipPull
)

$ErrorActionPreference = 'Stop'

function Fail($msg) { Write-Host "  $msg" -ForegroundColor Red; exit 1 }
function Ok($msg)   { Write-Host "  $msg" -ForegroundColor Green }
function Info($msg) { Write-Host "  $msg" -ForegroundColor Gray }

Push-Location (Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path))
try {
  if (-not (Test-Path .git)) { Fail 'Not a git repository. Run this from inside the clone.' }

  Write-Host ''
  Write-Host 'Earth Engine sync' -ForegroundColor Cyan
  Write-Host ''

  # --- remote ------------------------------------------------------------
  $hasGee = (git remote) -contains 'gee'

  if (-not $hasGee) {
    if (-not $GeeUser -or -not $GeeRepo) {
      Write-Host '  First run. Two things are needed.' -ForegroundColor Yellow
      Write-Host ''
      Write-Host '  1. Create the repository in the Code Editor if it does not exist:'
      Write-Host '     Scripts panel, the + button, then Repository.'
      Write-Host ''
      Write-Host '  2. Generate a git password once, which writes a cookie file:'
      Write-Host '     https://earthengine.googlesource.com/new-password'
      Write-Host '     Sign in, copy the script it shows, run it.'
      Write-Host ''
      if (-not $GeeUser) { $GeeUser = Read-Host '  Earth Engine user (as it appears in the repo path)' }
      if (-not $GeeRepo) { $GeeRepo = Read-Host '  Earth Engine repository name' }
    }
    $url = "https://earthengine.googlesource.com/users/$GeeUser/$GeeRepo"
    git remote add gee $url
    Ok "remote 'gee' added: $url"
  } else {
    Info "remote 'gee': $(git remote get-url gee)"
  }

  # --- pull from github --------------------------------------------------
  if (-not $SkipPull) {
    Info "pulling origin/$LocalBranch"
    git pull --ff-only origin $LocalBranch
    if ($LASTEXITCODE -ne 0) {
      Fail "pull failed. Local commits may have diverged; resolve, then rerun with -SkipPull."
    }
    Ok 'up to date with GitHub'
  }

  # --- push to earth engine ---------------------------------------------
  Info "pushing $LocalBranch to gee/$GeeBranch"
  git push gee "${LocalBranch}:${GeeBranch}"
  if ($LASTEXITCODE -ne 0) {
    Write-Host ''
    Write-Host '  Push to Earth Engine failed. The usual causes:' -ForegroundColor Yellow
    Write-Host '   - no git password yet: https://earthengine.googlesource.com/new-password'
    Write-Host '   - the repository does not exist in the Code Editor yet'
    Write-Host '   - the user or repository name in the remote is wrong:'
    Write-Host "     git remote set-url gee https://earthengine.googlesource.com/users/USER/REPO"
    exit 1
  }

  Write-Host ''
  Ok 'Done. Refresh the Code Editor; the scripts are under that repository.'
  Write-Host ''
  git --no-pager log --oneline -3
  Write-Host ''
}
finally { Pop-Location }
