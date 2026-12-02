@echo off
rem ==========================================================================
rem Keep GitHub and the Earth Engine Code Editor in step.
rem
rem   sync
rem
rem Nothing to edit, no arguments. Works from Command Prompt. It brings Code
rem Editor edits down, brings GitHub commits down, then pushes to both.
rem
rem The Code Editor reads the master branch, so main here maps to master there.
rem ==========================================================================

setlocal

set "GEE_URL=https://earthengine.googlesource.com/users/forestwatchng/myresearch"
set "BRANCH=main"
set "GEE_REF=master"

cd /d "%~dp0"

echo.
echo ================ WHERE WE ARE ================
echo   folder : %CD%
git --version
if errorlevel 1 (
  echo.
  echo   git is not on PATH. Install Git for Windows, or open the
  echo   "Git Bash" or "Git CMD" shortcut it provides.
  goto :fail
)

if not exist ".git" (
  echo.
  echo   This folder is not a git repository.
  echo   Run sync from inside the myresearch clone, the folder that
  echo   contains the .git folder.
  goto :fail
)

for /f "delims=" %%b in ('git rev-parse --abbrev-ref HEAD 2^>nul') do set "CURRENT=%%b"
echo   branch : %CURRENT%
echo   remotes:
git remote -v

if exist "%USERPROFILE%\.gitcookies" (
  echo   earth engine cookie: found
) else (
  echo   earth engine cookie: NOT FOUND
  echo.
  echo   Earth Engine needs a one-time git password. Open:
  echo     https://earthengine.googlesource.com/new-password
  echo   Sign in, copy the command it shows, paste it into this window
  echo   and run it. Then run sync again.
)

echo.
echo ================ EARTH ENGINE REMOTE ================
git remote | findstr /x "gee" >nul
if errorlevel 1 (
  git remote add gee "%GEE_URL%"
  echo   added %GEE_URL%
) else (
  git remote set-url gee "%GEE_URL%"
  echo   set to %GEE_URL%
)

echo.
echo ================ CODE EDITOR TO LOCAL ================
git fetch gee %GEE_REF%
if errorlevel 1 (
  echo.
  echo   Could not fetch from Earth Engine. Two usual causes:
  echo     1. no git password yet, see the link above
  echo     2. the repository has not been accepted. Open once:
  echo        https://code.earthengine.google.com/?accept_repo=users/forestwatchng/myresearch
  echo.
  echo   Carrying on without it, so the GitHub side still works.
) else (
  set "BEHIND=0"
  for /f "delims=" %%n in ('git rev-list --count HEAD..FETCH_HEAD 2^>nul') do set "BEHIND=%%n"
  if "%BEHIND%"=="0" (
    echo   nothing new in the Code Editor
  ) else (
    echo   %BEHIND% commit^(s^) from the Code Editor, merging
    git merge --no-edit FETCH_HEAD
    if errorlevel 1 (
      echo.
      echo   The Code Editor and GitHub changed the same lines.
      echo   Fix the marked files, then:
      echo     git add -A
      echo     git commit -m "resolve"
      echo     sync
      goto :fail
    )
  )
)

echo.
echo ================ GITHUB TO LOCAL ================
git pull --no-edit origin %BRANCH%
if errorlevel 1 (
  echo.
  echo   Pull from GitHub failed. If it is a conflict, fix the marked
  echo   files then: git add -A ^&^& git commit -m "resolve" ^&^& sync
  goto :fail
)

echo.
echo ================ LOCAL TO GITHUB ================
git push origin %BRANCH%
if errorlevel 1 (
  echo   Push to GitHub failed.
  goto :fail
)

echo.
echo ================ LOCAL TO EARTH ENGINE ================
git push gee %BRANCH%:%GEE_REF%
if errorlevel 1 (
  echo.
  echo   Push to Earth Engine failed. Check:
  echo     git password: https://earthengine.googlesource.com/new-password
  echo     repository accepted: open the accept_repo link above once
  goto :fail
)

echo.
echo ================ IN STEP ================
echo   Refresh the Code Editor. Click the file in the Scripts panel
echo   rather than reloading the page, or you will see the old version.
echo.
git --no-pager log --oneline -5
echo.
endlocal
exit /b 0

:fail
echo.
echo   SYNC DID NOT COMPLETE. Copy everything above and send it on.
echo.
endlocal
exit /b 1
