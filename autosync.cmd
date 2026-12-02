@echo off
rem ==========================================================================
rem Install or remove a scheduled task that keeps the Code Editor in step
rem without you doing anything.
rem
rem   autosync            install, checks every minute
rem   autosync 5          install, checks every 5 minutes
rem   autosync status     show the task and the recent log
rem   autosync now        force a check immediately
rem   autosync remove     remove it
rem
rem Every minute is the default because a check with nothing to do costs two
rem small network calls and prints nothing. Only real changes reach the log.
rem
rem No administrator rights needed. The task runs as you and only while you
rem are logged on.
rem ==========================================================================

setlocal

rem Double-clicked rather than run from a prompt? Hold the window open.
set "DBLCLICK="
echo %cmdcmdline% | findstr /i /c:"/c" >nul 2>&1 && set "DBLCLICK=1"

set "TASK=myresearch GEE sync"
set "RUNNER=%~dp0autosync-run.cmd"
set "LOGDIR=%~dp0logs"
set "LOG=%LOGDIR%\autosync.log"

cd /d "%~dp0"

if /i "%~1"=="remove" goto :remove
if /i "%~1"=="status" goto :status
if /i "%~1"=="now"    goto :now

set "EVERY=%~1"
if "%EVERY%"=="" set "EVERY=1"

echo.
echo Installing "%TASK%", checking every %EVERY% minute^(s^).
echo.

if not exist "%LOGDIR%" mkdir "%LOGDIR%"

rem The runner redirects output and writes to the log only when the sync had
rem something to do, so a per-minute schedule leaves no trail of noise.
> "%RUNNER%" echo @echo off
>>"%RUNNER%" echo rem Written by autosync.cmd. Do not edit; it is regenerated.
>>"%RUNNER%" echo setlocal
>>"%RUNNER%" echo cd /d "%%~dp0"
>>"%RUNNER%" echo if not exist logs mkdir logs
>>"%RUNNER%" echo set "OUT=%%TEMP%%\myresearch-sync-%%RANDOM%%.out"
>>"%RUNNER%" echo call "%%~dp0sync.cmd" quiet ^> "%%OUT%%" 2^>^&1
>>"%RUNNER%" echo for %%%%A in ("%%OUT%%") do if %%%%~zA GTR 0 (
>>"%RUNNER%" echo   echo ---------- %%DATE%% %%TIME%% ---------- ^>^> logs\autosync.log
>>"%RUNNER%" echo   type "%%OUT%%" ^>^> logs\autosync.log
>>"%RUNNER%" echo )
>>"%RUNNER%" echo del "%%OUT%%" 2^>nul
>>"%RUNNER%" echo endlocal

schtasks /query /tn "%TASK%" >nul 2>&1
if not errorlevel 1 schtasks /delete /tn "%TASK%" /f >nul 2>&1

schtasks /create /tn "%TASK%" /tr "\"%RUNNER%\"" /sc minute /mo %EVERY% /it /f
if errorlevel 1 (
  echo.
  echo   Could not register the task. You can still run sync by hand.
  goto :done
)

echo.
echo   Registered. Testing it once now.
schtasks /run /tn "%TASK%" >nul 2>&1
timeout /t 20 /nobreak >nul

echo.
echo   checking every %EVERY% minute^(s^) while you are logged in
echo   log    : %LOG%
echo   check  : autosync status
echo   now    : autosync now
echo   stop   : autosync remove
echo.
goto :done

:now
schtasks /query /tn "%TASK%" >nul 2>&1
if errorlevel 1 (
  echo   "%TASK%" is not registered. Run: autosync
  goto :done
)
schtasks /run /tn "%TASK%" >nul 2>&1
echo   triggered. Give it a few seconds, then: autosync status
goto :done

:status
echo.
schtasks /query /tn "%TASK%" /v /fo list 2>nul | findstr /i "TaskName Status Next Last"
if errorlevel 1 echo   "%TASK%" is not registered.
echo.
if exist "%LOG%" (
  echo ---------- recent log ----------
  type "%LOG%"
) else (
  echo   Log is empty, which means every check found nothing to move.
  echo   That is the normal state.
)
echo.
goto :done

:remove
schtasks /query /tn "%TASK%" >nul 2>&1
if errorlevel 1 (
  echo   "%TASK%" is not registered.
) else (
  schtasks /delete /tn "%TASK%" /f
  echo   removed.
)
if exist "%RUNNER%" del "%RUNNER%"
goto :done

:done
if defined DBLCLICK (
  echo.
  pause
)
endlocal
exit /b 0
