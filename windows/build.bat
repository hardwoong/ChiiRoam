@echo off
setlocal
cd /d "%~dp0"
if not exist ".venv\Scripts\python.exe" (
    py -3.12 -m venv .venv || exit /b 1
)
set "PY=.venv\Scripts\python.exe"
"%PY%" -m pip install -r requirements.txt || exit /b 1
"%PY%" -m unittest -v test_meadow test_updates test_pack || exit /b 1
"%PY%" main.py --smoke-test || exit /b 1
"%PY%" -m PyInstaller --noconfirm --clean --onefile --windowed --name ChiiRoam --add-data "frames.json;." --add-data "..\VERSION;." --add-data "..\assets\fonts;fonts" --add-data "..\assets\fit.json;." main.py || exit /b 1
echo Ready: dist\ChiiRoam.exe
