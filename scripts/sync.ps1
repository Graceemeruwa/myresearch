# ===========================================================================
# Keep GitHub and the Earth Engine Code Editor in step.
#
#   .\scripts\sync.ps1
#
# Nothing to edit. Run it whenever either side has changed. It brings Code
# Editor edits down, brings GitHub commits down, and sends everything to both.
#
# The Code Editor reads the master branch, so main here maps to master there.
# ===========================================================================

$ErrorActionPreference = 'Continue'

$GEE_URL = 'https://earthengine.googlesource.com/users/forestwatchng/myresearch'
$BRANCH  = 'main'
$GEE_REF = 'master'

$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location $root

function Step($t) { Write-Host "`n$t" -ForegroundColor Cyan }
function Good($t) { Write-Host "  $t" -ForegroundColor Green }
function Note($t) { Write-Host "  $t" -ForegroundColor Gray }
function Halt($t) {
  Write-Host "`n  $t" -ForegroundColor Red
  Write-Host ''
  exit 1
}

if (-not (Test-Path (Join-Path $root '.git'))) {
  Halt 'Not a git repository. Run this from inside the myresearch clone.'
}

# --- remote ----------------------------------------------------------------
Step 'Earth Engine remote'
$remotes = git remote
if ($remotes -notcontains 'gee') {
  git remote add gee $GEE_URL
  Good "added: $GEE_URL"
}
else {
  $current = git remote get-url gee
  if ($current -ne $GEE_URL) {
    git remote set-url gee $GEE_URL
    Good "corrected: $GEE_URL"
  }
  else {
    Note $current
  }
}

# --- bring down Code Editor edits -----------------------------------------
Step 'Code Editor to local'
git fetch gee $GEE_REF 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) {
  Write-Host '  could not reach Earth Engine' -ForegroundColor Yellow
  Note 'If this is the first run, two things are needed:'
  Note '  1. accept the repository once, by opening the link you were given'
  Note '  2. generate a git password at:'
  Note '     https://earthengine.googlesource.com/new-password'
  Note '     sign in, copy the command it shows, run it'
  Halt 'Fix one of those and run this again.'
}

$behind = git rev-list --count "HEAD..FETCH_HEAD" 2>$null
if ($behind -and [int]$behind -gt 0) {
  Note "$behind commit(s) from the Code Editor"
  git merge --no-edit FETCH_HEAD
  if ($LASTEXITCODE -ne 0) {
    Halt ('The Code Editor and GitHub changed the same lines. Resolve the ' +
          'conflict, then: git add -A; git commit; .\scripts\sync.ps1')
  }
  Good 'merged'
}
else {
  Note 'nothing new in the Code Editor'
}

# --- bring down GitHub commits --------------------------------------------
Step 'GitHub to local'
git pull --no-edit origin $BRANCH
if ($LASTEXITCODE -ne 0) {
  Halt ('Pull from GitHub failed. If it is a conflict: resolve it, then ' +
        'git add -A; git commit; .\scripts\sync.ps1')
}
Good 'up to date with GitHub'

# --- send everywhere -------------------------------------------------------
Step 'Local to GitHub'
git push origin $BRANCH
if ($LASTEXITCODE -ne 0) { Halt 'Push to GitHub failed.' }
Good 'pushed'

Step 'Local to Earth Engine'
git push gee "${BRANCH}:${GEE_REF}"
if ($LASTEXITCODE -ne 0) {
  Note 'Push to Earth Engine failed. Usual causes:'
  Note '  no git password: https://earthengine.googlesource.com/new-password'
  Note '  repository not accepted yet: open the accept_repo link once'
  Halt 'Fix that and run this again.'
}
Good 'pushed'

Write-Host "`nIn step. Refresh the Code Editor." -ForegroundColor Green
Write-Host ''
git --no-pager log --oneline -5
Write-Host ''
