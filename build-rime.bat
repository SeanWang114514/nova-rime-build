@echo off
rem Build rime.dll (librime + lua + octagram + nova-lm + ggml) on a fresh Windows machine.
rem   build-rime.bat setup   download and build every dependency
rem   build-rime.bat rime    compile rime.dll with the nova-lm plugin merged in
rem Adapted from nova-ime/nova-windows nova\win-setup\setup.bat + build.bat, trimmed to rime.dll only
rem (no weasel, no 32-bit, no WinSparkle) so it runs unattended on a GitHub runner.
rem Keep this file ASCII-only: cmd parses .bat in the console code page.
setlocal EnableExtensions
if not defined NOVA_ROOT set "NOVA_ROOT=C:\nova"
set "R=%NOVA_ROOT%"
set "SRC=%~dp0"
call :pins
if /i "%1"=="setup" goto setup
if /i "%1"=="rime" goto rime
echo usage: build-rime.bat setup^|rime
exit /b 1

rem ---------------------------------------------------------------------------
:setup
set "CURL=curl -fsSL --ssl-no-revoke --retry 3"
set "GIT=git -c http.sslBackend=openssl -c core.autocrlf=false"
where git >nul 2>&1 || (echo [setup] git not found. & exit /b 1)
call :find_vs || exit /b 1
for %%d in (dl tools deps src) do if not exist "%R%\%%d" mkdir "%R%\%%d"

echo [setup] == 7zr
call :fetch "%SEVENZR_URL%" "%R%\tools\7zr.exe" %SEVENZR_SHA256% || goto fail
set "SZ=%R%\tools\7zr.exe"

echo [setup] == boost %BOOST_VER%
set "BOOST_ROOT=%R%\deps\boost_%BOOST_VER%"
if not exist "%BOOST_ROOT%\boost\version.hpp" (
  call :fetch "%BOOST_URL%" "%R%\dl\boost_%BOOST_VER%.7z" %BOOST_SHA256% || goto fail
  "%SZ%" x -y -bd -o"%R%\deps" "%R%\dl\boost_%BOOST_VER%.7z" >nul || goto fail
)
rem librime links Boost.Regex only; the other weasel components are not needed here.
call :boost x64 64 || goto fail

echo [setup] == sources
call :clone "%GGML_URL%" "%R%\src\ggml" %GGML_SHA% || goto fail
call :clone "%LIBRIME_URL%" "%R%\src\librime" %LIBRIME_SHA% || goto fail
call :clone "%LUA_URL%" "%R%\src\librime-lua" %LUA_SHA% || goto fail
call :clone "%LUA_URL%" "%R%\src\librime-lua\thirdparty" %LUA_THIRDPARTY_SHA% || goto fail
call :clone "%OCTAGRAM_URL%" "%R%\src\librime-octagram" %OCTAGRAM_SHA% || goto fail

echo [setup] == librime deps
if not exist "%R%\src\librime\.nova-deps-ok" (
  call :fetch "%RIMEDEPS_URL%" "%R%\dl\rime-deps.7z" %RIMEDEPS_SHA256% || goto fail
  "%SZ%" x -y -bd -o"%R%\src\librime" "%R%\dl\rime-deps.7z" >nul || goto fail
  > "%R%\src\librime\.nova-deps-ok" echo %RIMEDEPS_SHA256%
)
if not exist "%R%\src\librime\plugins\lua" mklink /j "%R%\src\librime\plugins\lua" "%R%\src\librime-lua" >nul || goto fail
if not exist "%R%\src\librime\plugins\octagram" mklink /j "%R%\src\librime\plugins\octagram" "%R%\src\librime-octagram" >nul || goto fail

echo [setup] == ggml
if not exist "%R%\ggml-install\lib\ggml-cpu.lib" call :ggml || goto fail
if not exist "%R%\ggml-install\lib\ggml-cpu.lib" goto fail
echo [setup] SETUP_OK
exit /b 0

rem ---------------------------------------------------------------------------
:rime
call :find_vs || exit /b 1
set "LR=%R%\src\librime"
if not exist "%LR%\plugins\nova-lm" mkdir "%LR%\plugins\nova-lm"
copy /y "%SRC%nova-lm\nova_lm.cc" "%LR%\plugins\nova-lm\" >nul || goto fail
copy /y "%SRC%nova-lm\tree_lm.h" "%LR%\plugins\nova-lm\" >nul || goto fail
copy /y "%SRC%nova-lm\build-win.cmake" "%LR%\plugins\nova-lm\CMakeLists.txt" >nul || goto fail
call :librime || goto fail
echo [rime] RIME_OK
exit /b 0

:fail
echo [BUILD_FAILED]
exit /b 1

rem ---------------------------------------------------------------------------
:pins
set "SEVENZR_URL=https://github.com/ip7z/7zip/releases/download/24.09/7zr.exe"
set "SEVENZR_SHA256=d2c0045523cf053a6b43f9315e9672fc2535f06aeadd4ffa53c729cd8b2b6dfe"
set "BOOST_VER=1_84_0"
set "BOOST_URL=https://archives.boost.io/release/1.84.0/source/boost_1_84_0.7z"
set "BOOST_SHA256=81a4d10075731966477276c47324ecd9cac02da49899d36c48eba66e40014f25"
set "LIBRIME_URL=https://github.com/rime/librime.git"
set "LIBRIME_SHA=a251145d3aafa33871824a40bbec04c966bd8b56"
set "RIMEDEPS_URL=https://github.com/rime/librime/releases/download/1.16.0/rime-deps-a251145-Windows-msvc-x64.7z"
set "RIMEDEPS_SHA256=8ddfa46881a8f20c37fbbfdc3b9d0e9c5f7958f486cce4335a18be6ea8277af2"
set "LUA_URL=https://github.com/hchunhui/librime-lua.git"
set "LUA_SHA=6da5d6cedb853380ed1b5b9b6979cb1a9c028353"
set "LUA_THIRDPARTY_SHA=9e5bb71db1544913f8005dadc3df8439c00d08b7"
set "OCTAGRAM_URL=https://github.com/lotem/librime-octagram.git"
set "OCTAGRAM_SHA=57d18b9f58e5284bd891d559f6bdd16cf60341e9"
set "GGML_URL=https://github.com/ggml-org/ggml.git"
set "GGML_SHA=417a024b4fb6bc3116d41af7c067166a039bdf12"
set "PLATFORM_TOOLSET=v143"
set "BJAM_TOOLSET=msvc-14.3"
exit /b 0

rem ---------------------------------------------------------------------------
:find_vs
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
if not exist "%VSWHERE%" (echo [setup] Visual Studio not found. & exit /b 1)
for /f "usebackq delims=" %%i in (`"%VSWHERE%" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do set "VSDIR=%%i"
if not defined VSDIR (echo [setup] VS C++ tools not found. & exit /b 1)
set "VCVARS=%VSDIR%\VC\Auxiliary\Build\vcvarsall.bat"
set "CMAKEBIN=%VSDIR%\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin"
set "NINJABIN=%VSDIR%\Common7\IDE\CommonExtensions\Microsoft\CMake\Ninja"
exit /b 0

:fetch
if exist "%~2" (
  certutil -hashfile "%~2" SHA256 | findstr /i /x "%~3" >nul && exit /b 0
  del /q "%~2"
)
%CURL% -o "%~2" "%~1" || (echo [setup] download failed: %~1 & exit /b 1)
certutil -hashfile "%~2" SHA256 | findstr /i /x "%~3" >nul || (echo [setup] sha256 mismatch: %~2 & del /q "%~2" & exit /b 1)
exit /b 0

:clone
if exist "%~2\.git" (
  for /f %%h in ('git -C "%~2" rev-parse HEAD') do if /i "%%h"=="%~3" exit /b 0
  echo [setup] %~2 is not at %~3. Delete it and rerun.
  exit /b 1
)
git init -q "%~2" || exit /b 1
git -C "%~2" remote add origin "%~1"
%GIT% -C "%~2" fetch -q --depth 1 origin %~3 || (echo [setup] fetch failed: %~1 %~3 & exit /b 1)
git -C "%~2" checkout -q FETCH_HEAD || exit /b 1
exit /b 0

:boost
set "BLIB=%BOOST_ROOT%\stage\lib\libboost_regex-vc143-mt-s-x%~2-1_84.lib"
if exist "%BLIB%" exit /b 0
setlocal
call "%VCVARS%" %~1 >nul || exit /b 1
cd /d "%BOOST_ROOT%"
if not exist b2.exe call bootstrap.bat >nul || exit /b 1
b2 -j8 --with-regex define=BOOST_USE_WINAPI_VERSION=0x0603 toolset=%BJAM_TOOLSET% link=static runtime-link=static architecture=x86 address-model=%~2 stage > "%R%\boost-%~1.log" 2>&1
endlocal
if not exist "%BLIB%" (echo [setup] boost %~1 build failed, see %R%\boost-%~1.log & exit /b 1)
exit /b 0

:ggml
setlocal
call "%VCVARS%" x64 >nul || exit /b 1
set "PATH=%CMAKEBIN%;%NINJABIN%;%PATH%"
cmake -S "%R%\src\ggml" -B "%R%\src\ggml\build" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded -DBUILD_SHARED_LIBS=OFF -DGGML_BACKEND_DL=OFF -DGGML_NATIVE=OFF -DGGML_AVX2=ON -DGGML_FMA=ON -DGGML_F16C=ON -DGGML_AVX=ON -DGGML_AVX512=OFF -DGGML_OPENMP=OFF -DGGML_CPU_REPACK=ON -DGGML_LLAMAFILE=ON -DGGML_BUILD_TESTS=OFF -DGGML_BUILD_EXAMPLES=OFF "-DCMAKE_INSTALL_PREFIX=%R:\=/%/ggml-install" > "%R%\ggml.log" 2>&1 || (type "%R%\ggml.log" & exit /b 1)
cmake --build "%R%\src\ggml\build" -j 8 >> "%R%\ggml.log" 2>&1 || (type "%R%\ggml.log" & exit /b 1)
cmake --install "%R%\src\ggml\build" >> "%R%\ggml.log" 2>&1 || exit /b 1
endlocal
exit /b 0

:librime
setlocal
call "%VCVARS%" x64 >nul || exit /b 1
set "PATH=%CMAKEBIN%;%NINJABIN%;%PATH%"
set "BOOST_ROOT=%R%\deps\boost_%BOOST_VER%"
set "LRF=%LR:\=/%"
cmake -S "%LR%" -B "%LR%\build" -G Ninja -DCMAKE_BUILD_TYPE:STRING=Release "-DCMAKE_USER_MAKE_RULES_OVERRIDE:PATH=%LRF%/cmake/c_flag_overrides.cmake" "-DCMAKE_USER_MAKE_RULES_OVERRIDE_CXX:PATH=%LRF%/cmake/cxx_flag_overrides.cmake" -DCMAKE_EXE_LINKER_FLAGS_INIT:STRING=-llibcmt -DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded -DBUILD_STATIC=ON -DBUILD_SHARED_LIBS=ON -DBUILD_TEST=OFF -DENABLE_LOGGING=ON "-DBOOST_ROOT=%BOOST_ROOT:\=/%" "-DBoost_ROOT=%BOOST_ROOT:\=/%" "-DCMAKE_PREFIX_PATH:PATH=%LRF%" "-DCMAKE_INSTALL_PREFIX:PATH=%LRF%/dist" "-DNOVA_GGML_DIR:PATH=%R:\=/%/ggml-install" > "%R%\build-librime.log" 2>&1 || (type "%R%\build-librime.log" & exit /b 1)
cmake --build "%LR%\build" --target install -j 8 >> "%R%\build-librime.log" 2>&1 || (type "%R%\build-librime.log" & exit /b 1)
findstr /c:"rime_plugins_modules: lua;nova_lm;octagram" "%R%\build-librime.log" >nul || (echo [rime] librime plugins missing, see build-librime.log & exit /b 1)
endlocal
exit /b 0
