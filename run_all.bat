@echo off
REM lm-memory-book-test — full test suite runner
REM Designed for ROG Ally (AMD Ryzen Z1 Extreme, Windows 11)
REM
REM Before running:
REM   1. Enable Performance Mode in Armoury Crate
REM   2. Close background apps to free RAM
REM   3. Ensure conda env 'lm-memory' is active: conda activate lm-memory

echo.
echo ============================================================
echo   lm-memory-book-test — full suite
echo   ROG Ally: enable Performance Mode before running
echo ============================================================
echo.

REM Check conda env
python -c "import peft" 2>nul || (
    echo ERROR: peft not found. Run: conda activate lm-memory
    pause
    exit /b 1
)

REM Check models
if not exist "models\base\config.json" (
    echo ERROR: BF16 base model not found at models\base\
    echo Run: huggingface-cli download microsoft/bitnet-b1.58-2B-4T-bf16 --local-dir .\models\base
    pause
    exit /b 1
)

if not exist "bitnet_cpp\build\bin\llama-cli.exe" (
    echo ERROR: bitnet.cpp not built. Run setup from bitnet_cpp\ directory.
    pause
    exit /b 1
)

mkdir results 2>nul

echo [1/3] Synthetic facts test
echo     Estimated time: 15-25 min
python test_lm_memory.py --verbose --report
if errorlevel 1 echo WARNING: Synthetic test did not reach pass threshold

echo.
echo [2/3] Book test ^(Paullin — Navy of the American Revolution^)
echo     Estimated time: 30-60 min
python test_book_memory.py --verbose --report
if errorlevel 1 echo WARNING: Book test did not reach pass threshold

echo.
echo [3/3] Nautical Almanac test ^(1914 star positions, 0.1 arcminute^)
echo     Estimated time: 40-80 min
python test_almanac_memory.py --verbose --report
if errorlevel 1 echo WARNING: Almanac test did not reach pass threshold

echo.
echo ============================================================
echo   All tests complete. Results in .\results\
echo ============================================================
echo.

dir results\*.json
pause
