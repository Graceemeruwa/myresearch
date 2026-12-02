@echo off
rem ==========================================================================
rem Install or remove a scheduled task that runs sync every ten minutes while
rem you are logged in, so a script pushed to GitHub reaches the Code Editor on
rem its own.
rem
rem   autosync            install, every 10 minutes
rem   autosync 5          install, every 5 minutes
rem   autosync remove     remove it
rem   autosync status     show it and the recent log
rem
rem No administrator rights needed. The task runs as you and only while you
rem are logged on. Output goes to logs\autosync.log.
rem ==========================================================================

setlocal

set "TASK=myresearch GEE sync"
set "RUNNER=%~dp0autosync-run.cmd"
set "LOGDIR=%~dp0logs"

cd /d "%~dp0"

if /i "%~1"=="remove" goto :remove
if /i "%~1"=="status" goto :status

set "EVERY=%~1"
if "%EVERY%"=="" set "EVERY=10"

echo.
echo Installing "%TASK%", every %EVERY% minutes.
echo.

if not exist "%LOGDIR%" mkdir "%LOGDIR%"

rem The runner exists so the scheduled task has somewhere to redirect output.
> "%RUNNER%" echo @echo off
>>"%RUNNER%" echo rem Written by autosync.cmd. Runs sync and appends to the log.
>>"%RUNNER%" echo cd /d "%%~dp0"
>>"%RUNNER%" echo if not exist logs mkdir logs
>>"%RUNNER%" echo echo ---------- %%DATE%% %%TIME%% ---------- ^>^> logs\autosync.log
>>"%RUNNER%" echo call "%%~dp0sync.cmd" ^>^> logs\autosync.log 2^>^&1

schtasks /query /tn "%TASK%" >nul 2>&1
if not errorlevel 1 schtasks /delete /tn "%TASK%" /f >nul 2>&1

schtasks /create /tn "%TASK%" /tr "\"%RUNNER%\"" /sc minute /mo %EVERY% /it /f
if errorlevel 1 (
  echo.
  echo   Could not register the task. You can still run sync by hand.
  goto :done
)

echo.
echo   Registered. Running it once now to check it works.
echo.
schtasks /run /tn "%TASK%" >nul 2>&1
timeout /t 25 /nobreak >nul
if exist "%LOGDIR%\autosync.log" (
  echo ---------- last 30 lines of the log ----------
  powershell -NoProfile -Command "Get-Content '%LOGDIR%\autosync.log' -Tail 30" 2>nul || type "%LOGDIR%\autosync.log"
) else (
  echo   No log yet. Check again in a minute with:  autosync status
)

echo.
echo   every %EVERY% minutes while you are logged in
echo   log      : %LOGDIR%\autosync.log
echo   check    : autosync status
echo   stop     : autosync remove
echo.
goto :done

:status
echo.
schtasks /query /tn "%TASK%" /v /fo list 2>nul | findstr /i "TaskName Status Next Last Result"
if errorlevel 1 echo   "%TASK%" is not registered.
echo.
if exist "%LOGDIR%\autosync.log" (
  echo ---------- last 40 lines of the log ----------
  powershell -NoProfile -Command "Get-Content '%LOGDIR%\autosync.log' -Tail 40" 2>nul || type "%LOGDIR%\autosync.log"
) else (
  echo   no log yet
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
endlocal
exit /b 0
