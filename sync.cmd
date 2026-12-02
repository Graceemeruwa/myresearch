@echo off
rem Run the GitHub to Earth Engine sync from Command Prompt or PowerShell.
rem   sync
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\sync.ps1" %*
