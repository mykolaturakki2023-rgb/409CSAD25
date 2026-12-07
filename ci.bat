@echo off
rem Configure, build and test the project (Windows).
setlocal

cd /d "%~dp0"

if "%BUILD_DIR%"=="" set "BUILD_DIR=build"
if "%CONFIG%"=="" set "CONFIG=Release"

echo == Configure ==
cmake -S . -B "%BUILD_DIR%" -DCMAKE_BUILD_TYPE=%CONFIG% || exit /b 1

echo == Build ==
cmake --build "%BUILD_DIR%" --config %CONFIG% --parallel || exit /b 1

echo == Test ==
ctest --test-dir "%BUILD_DIR%" -C %CONFIG% --output-on-failure || exit /b 1

echo == Run hello ==
"%BUILD_DIR%\bin\hello.exe" || exit /b 1

echo CI PASSED
exit /b 0
