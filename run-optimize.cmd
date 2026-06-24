@echo off
title Windows 11 Safe Service Optimizer
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\disable-safe-services.ps1"
pause
