@echo off
setlocal EnableExtensions DisableDelayedExpansion
chcp 65001 >nul

set "CHECK_ARG="
set "JOBS_ARG=2"
:parse_args
if "%~1"=="" goto args_done
if /I "%~1"=="--check" (
    set "CHECK_ARG=-Check"
    shift
    goto parse_args
)
if /I "%~1"=="--jobs" (
    if "%~2"=="" goto bad_args
    echo(%~2| findstr /R /X "[1-8]" >nul
    if errorlevel 1 goto bad_args
    set "JOBS_ARG=-Jobs %~2"
    shift
    shift
    goto parse_args
)
if /I "%~1"=="--help" goto usage
goto bad_args

:args_done
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%PS%" (
    echo [ERRO] Windows PowerShell nao foi encontrado.
    exit /b 2
)
"%PS%" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0PREPARAR-PIPELINES.ps1" %CHECK_ARG% %JOBS_ARG%
exit /b %ERRORLEVEL%

:bad_args
echo [ERRO] Argumento invalido. Use --check e/ou --jobs 1..8.
:usage
echo.
echo Uso: PREPARAR-PIPELINES.bat [--check] [--jobs N]
echo   --check     Valida caminhos, registros, GPU e comandos sem compilar.
echo   --jobs N    Processos de aquecimento (1 a 8; padrao: 2).
exit /b 2
