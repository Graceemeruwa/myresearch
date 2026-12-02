@echo off
rem ==========================================================================
rem Keep GitHub and the Earth Engine Code Editor in step.
rem
rem   sync          full run, prints what it did
rem   sync quiet    prints nothing at all unless there is something to move
rem
rem Nothing to edit. Works from Command Prompt. It brings Code Editor edits
rem down, brings GitHub commits down, then pushes to both.
rem
rem The Code Editor reads the master branch, so main here maps to master there.
rem ==========================================================================

setlocal enabledelayedexpansion

rem Was this double-clicked in File Explorer rather than run from a prompt?
rem If so, hold the window open at the end so the result can be read.
set "DBLCLICK="
echo %cmdcmdline% | findstr /i /c:"/c" >nul 2>&1 && set "DBLCLICK=1"

set "GEE_URL=https://earthengine.googlesource.com/users/forestwatchng/myresearch"
set "BRANCH=main"
set "GEE_REF=master"
set "ACCEPT=https://code.earthengine.google.com/?accept_repo=users/forestwatchng/myresearch"

set "QUIET="
if /i "%~1"=="quiet" set "QUIET=1"

cd /d "%~dp0"

if not exist ".git" (
  echo.
  echo   This folder is not a git repository. Run sync from inside the
  echo   myresearch clone, the folder that contains .git and sync.cmd.
  goto :fail
)

rem --- remote, silently ------------------------------------------------------
git remote get-url gee >nul 2>&1
if errorlevel 1 (
  git remote add gee "%GEE_URL%" >nul 2>&1
) else (
  git remote set-url gee "%GEE_URL%" >nul 2>&1
)

rem ==========================================================================
rem FAST PATH
rem
rem Two cheap network calls decide whether there is anything to do, so this
rem can safely run once a minute. If all three sides agree, it exits without
rem printing, which keeps the log quiet and the work to well under a second.
rem ==========================================================================
git fetch --quiet origin "%BRANCH%" 2>nul
set "INCOMING=0"
set "OUTGOING=0"
for /f "delims=" %%n in ('git rev-list --count HEAD..origin/%BRANCH% 2^>nul') do set "INCOMING=%%n"
for /f "delims=" %%n in ('git rev-list --count origin/%BRANCH%..HEAD 2^>nul') do set "OUTGOING=%%n"

set "LOCALSHA="
set "GEESHA="
for /f "delims=" %%s in ('git rev-parse HEAD 2^>nul') do set "LOCALSHA=%%s"
for /f "tokens=1" %%s in ('git ls-remote gee refs/heads/%GEE_REF% 2^>nul') do set "GEESHA=%%s"

if not "!INCOMING!"=="0" goto :work
if not "!OUTGOING!"=="0" goto :work
if not "!GEESHA!"=="!LOCALSHA!" goto :work

if defined QUIET (
  endlocal
  exit /b 0
)
echo.
echo   Everything already in step.
echo     local  !LOCALSHA!
echo     github same
echo     gee    !GEESHA!
echo.
git --no-pager log --oneline -3
goto :finish

rem ==========================================================================
rem FULL RUN
rem ==========================================================================
:work
echo.
echo ================ SYNC ================
echo   folder  : %CD%
for /f "delims=" %%b in ('git rev-parse --abbrev-ref HEAD 2^>nul') do set "CURRENT=%%b"
echo   branch  : !CURRENT!
echo   incoming from github : !INCOMING!
echo   waiting to push      : !OUTGOING!
if exist "%USERPROFILE%\.gitcookies" (
  echo   ee cookie: found
) else (
  echo   ee cookie: NOT FOUND, generate one at
  echo              https://earthengine.googlesource.com/new-password
)

rem --- code editor to local -------------------------------------------------
echo.
echo ---------------- code editor to local ----------------
git ls-remote --exit-code --heads gee "%GEE_REF%" >nul 2>&1
set "LS=!ERRORLEVEL!"

if "!LS!"=="0"  goto :ee_fetch
if "!LS!"=="2"  goto :ee_empty
goto :ee_unreachable

:ee_empty
echo   no %GEE_REF% branch there yet; the push below creates it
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
echo ---------------- github to local ----------------
git pull --no-edit origin "%BRANCH%"
if errorlevel 1 (
  echo.
  echo   Pull from GitHub failed. If it is a conflict, fix the marked
  echo   files, then: git add -A  then  git commit -m "resolve"  then  sync
  goto :fail
)

echo.
echo ---------------- local to github ----------------
git push origin "%BRANCH%"
if errorlevel 1 (
  echo   Push to GitHub failed.
  goto :fail
)

echo.
echo ---------------- local to earth engine ----------------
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
goto :finish

:fail
echo.
echo   SYNC DID NOT COMPLETE. Copy everything above and send it on.
if defined DBLCLICK (
  echo.
  pause
)
endlocal
exit /b 1

:finish
echo.
if defined DBLCLICK pause
endlocal
exit /b 0
