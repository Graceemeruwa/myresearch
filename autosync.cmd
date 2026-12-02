@echo off
rem Install or remove the ten-minute automatic sync.
rem   autosync            install
rem   autosync -Remove    remove
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\install-autosync.ps1" %*
