@echo off
REM ============================================================
REM  Igris one-shot start script
REM  - Creates/uses a Python venv in backend\.venv
REM  - Installs requirements
REM  - Starts the FastAPI server on http://127.0.0.1:8000
REM ============================================================
setlocal ENABLEDELAYEDEXPANSION

set "ROOT=%~dp0"
set "BACKEND=%ROOT%backend"
set "VENV=%BACKEND%\.venv"

pushd "%BACKEND%" >nul

REM --- Pick a Python interpreter (prefer 3.11+, fall back to any python) ---
set "PYCMD="
where py >nul 2>nul && set "PYCMD=py -3"
if not defined PYCMD (
  where python >nul 2>nul && set "PYCMD=python"
)
if not defined PYCMD (
  echo [Igris] Python not found on PATH. Install Python 3.10+ from https://www.python.org/downloads/ and re-run.
  popd >nul
  exit /b 1
)

REM --- Create venv on first run ---
if not exist "%VENV%\Scripts\python.exe" (
  echo [Igris] Creating virtual environment at %VENV%
  %PYCMD% -m venv "%VENV%"
  if errorlevel 1 (
    echo [Igris] Failed to create virtual environment.
    popd >nul
    exit /b 1
  )
)

set "PY=%VENV%\Scripts\python.exe"

REM --- Install / update deps ---
echo [Igris] Installing dependencies (first run may take a minute)...
"%PY%" -m pip install --upgrade pip >nul
"%PY%" -m pip install -r requirements.txt
if errorlevel 1 (
  echo [Igris] Failed to install dependencies.
  popd >nul
  exit /b 1
)

REM --- Force a friendly-by-default environment for the webapp ---
set "APP_ENV=development"
set "DEBUG=false"
set "REDIS_REQUIRED=false"
set "REQUIRE_DATABASE=true"
set "AUTO_CREATE_TABLES=true"
set "DATABASE_URL=sqlite+aiosqlite:///./igris.db"
set "CORS_ORIGINS=http://localhost:8000,http://127.0.0.1:8000"

echo.
echo ============================================================
echo   Igris is starting at http://127.0.0.1:8000
echo   API docs:              http://127.0.0.1:8000/docs
echo   Data file:             %BACKEND%\igris.db  (SQLite, persistent)
echo   Press Ctrl+C to stop.
echo ============================================================
echo.

"%PY%" -m uvicorn app.main:app --host 127.0.0.1 --port 8000

popd >nul
endlocal
