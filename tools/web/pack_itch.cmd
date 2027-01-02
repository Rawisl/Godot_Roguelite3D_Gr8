@echo off
rem Builds the itch.io upload (the PC and the phone build, patched and zipped) with tools/web/pack_itch.sh.
rem Double-click pack_itch_1_luong.cmd (one thread) or pack_itch_da_luong.cmd (several threads); this file,
rem which both of them call with "single" or "multi", asks which one when opened by itself.
rem Finds Godot and Git Bash by itself; set GODOT or GIT_BASH to override.
setlocal EnableExtensions
chcp 65001 >nul
cd /d "%~dp0..\.."

set "THREADS=%~1"
if not defined THREADS (
	echo 1. Bản 1 luồng: chạy trên mọi trang, không cần tick gì thêm trên itch.
	echo 2. Bản đa luồng: phải tick "SharedArrayBuffer support" trên itch.
	choice /c 12 /m "Đóng gói bản nào"
	if errorlevel 2 (set "THREADS=multi") else (set "THREADS=single")
)
if "%THREADS%"=="single" (set "KIND=1 luồng") else (set "KIND=đa luồng")

rem --- Godot -------------------------------------------------------------------------------------
if not defined GODOT if exist "D:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe" set "GODOT=D:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe"
if not defined GODOT (
	echo Không tìm thấy Godot 4.7.2.
	set /p "GODOT=Kéo file Godot_v4.7.2-stable_win64_console.exe vào đây rồi bấm Enter: "
)
set "GODOT=%GODOT:"=%"
if not exist "%GODOT%" (
	echo Không có file "%GODOT%".
	goto :fail
)

rem --- Git Bash ----------------------------------------------------------------------------------
if not defined GIT_BASH if exist "D:\Tools\Git\Git\bin\bash.exe" set "GIT_BASH=D:\Tools\Git\Git\bin\bash.exe"
if not defined GIT_BASH if exist "%ProgramFiles%\Git\bin\bash.exe" set "GIT_BASH=%ProgramFiles%\Git\bin\bash.exe"
if not defined GIT_BASH for /f "delims=" %%G in ('where git.exe 2^>nul') do if not defined GIT_BASH if exist "%%~dpG..\bin\bash.exe" set "GIT_BASH=%%~dpG..\bin\bash.exe"
if not defined GIT_BASH (
	echo Không tìm thấy Git Bash. Cài Git for Windows rồi chạy lại.
	goto :fail
)

where python >nul 2>nul || (
	echo Không tìm thấy Python. Cài Python 3 rồi chạy lại.
	goto :fail
)

tasklist /fi "imagename eq Godot_v4.7.2-stable_win64.exe" 2>nul | "%SystemRoot%\System32\find.exe" /i "Godot" >nul && (
	echo Editor Godot đang mở. Nên đóng editor trước để nó không import lại cùng lúc.
	choice /c CK /m "Chạy tiếp (C) hay dừng (K)"
	if errorlevel 2 goto :fail
)

echo.
echo Bản %KIND%: đang export cho PC và điện thoại, mất khoảng 15-25 phút...
echo.
set "GODOT_FWD=%GODOT:\=/%"
"%GIT_BASH%" tools/web/pack_itch.sh %THREADS% "%GODOT_FWD%"
if errorlevel 1 goto :fail

echo.
echo Xong bản %KIND%. Upload file web_itch.zip vừa mở lên itch.
for %%I in ("%CD%\..\web_itch_%THREADS%\web_itch.zip") do explorer /select,"%%~fI"
pause
exit /b 0

:fail
echo.
echo Không đóng gói được, xem lỗi ở trên.
pause
exit /b 1
