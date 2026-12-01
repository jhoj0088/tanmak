@echo off
rem Venn twins (regular enemy) battle only. Pick a difficulty, the fight starts right away.
echo Venn twins battle test
echo   1 = easy    2 = normal    3 = hard
set DIFF=
set /p DIFF=Difficulty (1/2/3, Enter = 2): 
if "%DIFF%"=="1" (set D=0) else if "%DIFF%"=="3" (set D=2) else (set D=1)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\play.ps1" -GameArgs "battle=venn diff=%D%"
if errorlevel 1 pause
