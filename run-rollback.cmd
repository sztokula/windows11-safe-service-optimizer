@echo off
title Rollback Safe Service Optimizer
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\rollback-safe-services.ps1"
pause
