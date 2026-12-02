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

setlocal enabledelayedexpansion

set "GEE_URL=https://earthengine.googlesource.com/users/forestwatchng/myresearch"
set "BRANCH=main"
set "GEE_REF=master"
set "ACCEPT=https://code.earthengine.google.com/?accept_repo=users/forestwatchng/myresearch"

cd /d "%~dp0"

echo.
echo ================ WHERE WE ARE ================
echo   folder : %CD%
git --version
if errorlevel 1 (
  echo.
  echo   git is not on PATH. Install Git for Windows, or use the
  echo   "Git CMD" shortcut it provides.
  goto :fail
)

if not exist ".git" (
  echo.
  echo   This folder is not a git repository. Run sync from inside the
  echo   myresearch clone, the folder that contains .git and sync.cmd.
  goto :fail
)

for /f "delims=" %%b in ('git rev-parse --abbrev-ref HEAD 2^>nul') do set "CURRENT=%%b"
echo   branch : !CURRENT!

if exist "%USERPROFILE%\.gitcookies" (
  echo   ee cookie: found
) else (
  echo   ee cookie: NOT FOUND, generate one at
  echo              https://earthengine.googlesource.com/new-password
)

rem --- remote ---------------------------------------------------------------
git remote get-url gee >nul 2>&1
if errorlevel 1 (
  git remote add gee "%GEE_URL%"
  echo   gee remote: added
) else (
  git remote set-url gee "%GEE_URL%"
  echo   gee remote: %GEE_URL%
)

rem --- code editor to local -------------------------------------------------
echo.
echo ================ CODE EDITOR TO LOCAL ================
git ls-remote --exit-code --heads gee "%GEE_REF%" >nul 2>&1
set "LS=!ERRORLEVEL!"

if "!LS!"=="0"  goto :ee_fetch
if "!LS!"=="2"  goto :ee_empty
goto :ee_unreachable

:ee_empty
echo   the Earth Engine repository has no %GEE_REF% branch yet
echo   the push at the end of this run will create it
goto :from_github

:ee_unreachable
echo   could not reach Earth Engine ^(exit !LS!^). Two usual causes:
echo     1. no git password: https://earthengine.googlesource.com/new-password
echo     2. repository not accepted, open once:
echo        %ACCEPT%
echo   carrying on, so the GitHub side still completes
goto :from_github

:ee_fetch
git fetch gee "%GEE_REF%"
if errorlevel 1 (
  echo   fetch failed, carrying on with the GitHub side
  goto :from_github
)
set "BEHIND=0"
for /f "delims=" %%n in ('git rev-list --count HEAD..FETCH_HEAD 2^>nul') do set "BEHIND=%%n"
if "!BEHIND!"=="0" (
  echo   nothing new in the Code Editor
  goto :from_github
)
echo   !BEHIND! commit^(s^) from the Code Editor, merging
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
echo   merged

rem --- github to local ------------------------------------------------------
:from_github
echo.
echo ================ GITHUB TO LOCAL ================
git pull --no-edit origin "%BRANCH%"
if errorlevel 1 (
  echo.
  echo   Pull from GitHub failed. If it is a conflict, fix the marked
  echo   files, then: git add -A  then  git commit -m "resolve"  then  sync
  goto :fail
)

echo.
echo ================ LOCAL TO GITHUB ================
git push origin "%BRANCH%"
if errorlevel 1 (
  echo   Push to GitHub failed.
  goto :fail
)

echo.
echo ================ LOCAL TO EARTH ENGINE ================
git push gee "%BRANCH%:%GEE_REF%"
if errorlevel 1 (
  echo.
  echo   Push to Earth Engine failed. Check:
  echo     git password: https://earthengine.googlesource.com/new-password
  echo     repository accepted: %ACCEPT%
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
