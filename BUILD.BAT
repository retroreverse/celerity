@echo off
rem Build Celerity BBS v2.04r (CELERITY.EXE + CELERITY.OVR)
rem Requires: Borland Turbo Pascal 7.0 (TPC.EXE + TURBO.TPL + OBJECTS.TPU) on PATH (or set TPC=path\to\TPC.EXE and TPUNITS=path\to\UNITS)
set OUTDIR=%1
if .%OUTDIR%==. set OUTDIR=BUILD
set COMP=%TPC%
if .%COMP%==. set COMP=TPC
set UDIR=%TPUNITS%
if .%UDIR%==. set UDIR=SRC
if not exist %OUTDIR%\NUL mkdir %OUTDIR%
%COMP% /B /L /E%OUTDIR% /U%OUTDIR%;SRC;%UDIR% /ISRC /OSRC SRC\CELERITY.PAS
if errorlevel 1 goto fail
echo.
echo Build succeeded: %OUTDIR%\CELERITY.EXE and %OUTDIR%\CELERITY.OVR
goto done
:fail
echo.
echo Build FAILED. Ensure Borland Turbo Pascal 7.0 TPC.EXE and OBJECTS.TPU are available.
:done
set OUTDIR=
set COMP=
set UDIR=
