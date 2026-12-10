@echo off
setlocal
set "output=%~f1"
cd /d "%~dp0" || exit /b 1
if not defined output set "output=%CD%\build\sapi32"
if not exist "%output%\units-x86" mkdir "%output%\units-x86" || exit /b 1

fpc -Pi386 -Twin32 -dRELEASE -Mdelphi -Fusrc/lianetts -Fusrc/tradutor "-FU%output%\units-x86" "-FE%output%" src/dvsapi32/dvsapi32.dpr || exit /b 1
