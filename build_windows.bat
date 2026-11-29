@echo off
rem Gera proto3ds.exe (estatico, sem DLLs). Rode no "Developer Command Prompt for VS 2022".
rem Requisitos: Visual Studio 2022 (C++), CMake e vcpkg com a variavel VCPKG_ROOT apontando para ele.
if "%VCPKG_ROOT%"=="" (
  echo Defina VCPKG_ROOT, ex.: set VCPKG_ROOT=C:\vcpkg
  exit /b 1
)
cmake -S desktop -B build -A x64 -DCMAKE_TOOLCHAIN_FILE=%VCPKG_ROOT%\scripts\buildsystems\vcpkg.cmake -DVCPKG_TARGET_TRIPLET=x64-windows-static -DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded || exit /b 1
cmake --build build --config Release || exit /b 1
ctest --test-dir build -C Release --output-on-failure || exit /b 1
copy /Y build\Release\proto3ds.exe proto3ds.exe
echo.
echo Pronto: proto3ds.exe  (arraste um .3dsx sobre ele ou rode: proto3ds.exe jogo.3dsx)
