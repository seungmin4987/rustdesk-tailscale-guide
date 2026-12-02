@echo off
rem Double-click to set up this Windows PC as a RustDesk + Tailscale host.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0setup-windows-host.ps1"
