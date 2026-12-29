@echo off
setlocal
cd /d "%~dp0"

set "SOURCE=turboada.c"
set "HEADER=turboada.h"
set "RUNTIME=turboada-runtime.ada"
set "LEGACY=turboada-runtime-legacy.ada"
set "APIS=turboada-runtime-apis.ada"
set "EXAMPLE=turboada-example-game"
set "ASSET_ARCHIVE=turboada-example-game-assets.zip"
set "GAME=te1"
set "BUNDLE=turboada-extension.html"
set "MANUAL=turboada-manual.md"
set "VSIX=turboada.vsix"
set "ICON=turboada-icon"
set "LIBRARIES=bin-libraries.zip"
set "REQUIRED_LIBRARY=LLVM-C.dll"
set "TOOLS=$Text = [IO.File]::ReadAllText('%~f0'); . ([ScriptBlock]::Create($Text.Substring($Text.IndexOf('#' + 'TOOLS' + '#'))));"
set "ZIG_VERSION=0.16.0"
set "LEFTOVERS=ta ta.exe ta.pdb ta.obj LLVM-C.dll %VSIX% icon.rc icon.res icon.res.o te1.rc zig.zip"
set "FOLDERS=staging builds zig test_results acats_logs"

set "TARGETS=linux macos freebsd windows"
set "MACHINES_linux=x86_64 aarch64 riscv64 powerpc64le powerpc64 mips64 mips64el"
set "MACHINES_macos=universal aarch64 x86_64"
set "MACHINES_freebsd=x86_64 aarch64 riscv64 powerpc64le powerpc64"
set "MACHINES_windows=x86_64 aarch64"
set "MACHINE_amd64=x86_64"
set "MACHINE_arm64=aarch64"
set "MACHINE_riscv=riscv64"
set "MACHINE_ppc64le=powerpc64le"
set "MACHINE_ppc64=powerpc64"
set "DEFAULT_MACHINE_linux=x86_64"
set "DEFAULT_MACHINE_macos=universal"
set "DEFAULT_MACHINE_freebsd=x86_64"
set "DEFAULT_MACHINE_windows=x86_64"
set "SLICES_universal=aarch64 x86_64"
set "ABI_mips64=gnuabi64"
set "ABI_mips64el=gnuabi64"
set "DARWIN_ARCH_aarch64=arm64"
set "DARWIN_ARCH_x86_64=x86_64"
set "CONTAINER_x86_64=amd64"
set "CONTAINER_aarch64=arm64"
set "CONTAINER_riscv64=riscv64"
set "CONTAINER_powerpc64le=ppc64le"
set "CONTAINER_mips64el=mips64le"
set "PORTABLE_CPU_x86_64=x86-64-v2"

set "TOOLCHAINS_native=gcc clang clang-cl zig"
set "TOOLCHAINS_linux={machine}-linux-{abi}-gcc {machine}-unknown-linux-{abi}-gcc docker podman zig"
set "TOOLCHAINS_macos=o64-clang zig"
set "TOOLCHAINS_freebsd=zig"
set "TOOLCHAINS_windows={machine}-w64-mingw32-gcc clang zig"
set "STANDARDS=gnu2x gnu17 gnu11"
set "PROGRAMS_gnu=lto whole"
set "PROGRAMS_llvm=whole"
set "PROGRAMS_msvc=whole"
set "PROGRAMS_zig=whole"
set "PROGRAM_lto_gnu=-fwhole-program -flto=1 -flto-partition=one"
set "PROGRAM_whole_gnu=-fwhole-program"
set "MACHINE_x86_64_gnu=-maccumulate-outgoing-args"
set "CPU_native_x86_64=-march=native"
set "CPU_baseline_x86_64=-march=x86-64 -mtune=generic"
set "CPU_native_aarch64=-mcpu=native"
set "CPU_baseline_aarch64=-march=armv8-a"
set "CPU_native_riscv64=-mcpu=native"
set "CPU_baseline_riscv64=-march=rv64gc"
set "CPU_native_powerpc64le=-mcpu=native"
set "CPU_baseline_powerpc64le=-mcpu=power8"
set "CPU_native_powerpc64=-mcpu=native"
set "CPU_baseline_powerpc64=-mcpu=powerpc64"
set "CPU_native_mips64=-march=native"
set "CPU_baseline_mips64=-march=mips64r2"
set "CPU_native_mips64el=-march=native"
set "CPU_baseline_mips64el=-march=mips64r2"
set "CPU_native_zig=-mcpu=native"
set "CPU_baseline_zig=-mcpu=baseline"
set "ZIG_TARGET_linux={machine}-linux-{abi}.2.34"
set "ZIG_TARGET_macos={machine}-macos"
set "ZIG_TARGET_freebsd={machine}-freebsd"
set "ZIG_TARGET_windows={machine}-windows-gnu"
set "TOOL_TARGET_macos_gnu=-arch {darwin}"
set "TOOL_TARGET_macos_llvm=-arch {darwin}"
set "TOOL_TARGET_windows_llvm=--target={machine}-w64-mingw32"

set "EXECUTABLE_linux=ta"
set "EXECUTABLE_macos=ta"
set "EXECUTABLE_freebsd=ta"
set "EXECUTABLE_windows=ta.exe"
set "COMPILER_FLAGS_linux=-O3 -Wall -g0"
set "COMPILER_FLAGS_macos=-O3 -Wall -g0"
set "COMPILER_FLAGS_freebsd=-O3 -Wall -g0"
set "COMPILER_FLAGS_windows=-O2 -Wall -g0"
set "LINK_LIBRARIES_linux=-lpthread -ldl -lm"
set "LINK_LIBRARIES_macos="
set "LINK_LIBRARIES_freebsd=-lpthread -lm"
set "LINK_LIBRARIES_windows=-static"
set "ARTWORK_linux=%ICON%.png"
set "ARTWORK_macos=%ICON%.icns"
set "ARTWORK_freebsd=%ICON%.png"
set "ARTWORK_windows=%ICON%.ico"
set "LAUNCHER_linux=turboada.desktop"
set "LAUNCHER_freebsd=turboada.desktop"
set "LIBRARY_MACHINES_linux=x86_64"
set "LIBRARY_MACHINES_macos=universal aarch64 x86_64"
set "LIBRARY_MACHINES_windows=x86_64 aarch64"
set "LIBRARY_FOLDER_windows_aarch64=windows-aarch64"
set "REQUIRED_MEMBER_windows_aarch64=windows-aarch64\LLVM-C.dll"
set "PACKAGED_LIBRARIES_windows=LLVM-C.dll SDL3.dll soft_oal.dll zlib1.dll opus.dll"
set "PROVED_APIS=Zlib Opus SDL OpenAL"
set "PE_MACHINE_x86_64=34404"
set "PE_MACHINE_aarch64=43620"
set "ICON_SOURCE=%ICON%.png"
set "ICON_LADDER=16 32 48"

set "HOST_MACHINE=%PROCESSOR_ARCHITECTURE%"
if defined PROCESSOR_ARCHITEW6432 set "HOST_MACHINE=%PROCESSOR_ARCHITEW6432%"
call set "HOST_ALIAS=%%MACHINE_%HOST_MACHINE%%%"
if defined HOST_ALIAS set "HOST_MACHINE=%HOST_ALIAS%"
set "ZIG_NAME=zig-%HOST_MACHINE%-windows-%ZIG_VERSION%"
set "ZIG_URL=https://ziglang.org/download/%ZIG_VERSION%/%ZIG_NAME%.zip"

call :dispatch %1 %2 %3
set "RESULT=%errorlevel%"
if "%~1"=="" echo %cmdcmdline% | "%SystemRoot%\System32\find.exe" /i "%~f0" >nul && pause
exit /b %RESULT%

:dispatch
if "%~1"==""           goto build
if /i "%~1"=="build"   goto build
if /i "%~1"=="package" goto package
if /i "%~1"=="vsix"    goto vsix
if /i "%~1"=="clean"   goto clean
if /i "%~1"=="help"    goto usage
if /i "%~1"=="/?"      goto usage
if /i "%~1"=="-h"      goto usage
echo Invalid parameter - %~1
call :usage
exit /b 1

:usage
echo Makes TurboAda: the compiler, the runtimes beside it and the libraries
echo programs load.
echo.
echo MAKE [command] [target] [machine]
echo.
echo   build      The compiler, its runtimes and libraries in bin-^<target^>; the
echo              default.
echo   package    Everything a release carries, in builds\bin-^<target^>-^<machine^>,
echo              zipped beside it and proven: version, programs built and run,
echo              the macOS slices, the Windows DLL set.
echo   vsix       The VS Code extension, bin-^<target^>\%VSIX%.
echo   clean      Deletes the bin-^<target^> folders, builds, staging, any Zig, the
echo              test results and the leftovers of older builds.
echo   help       Displays this help.
echo.
echo   target     linux, macos, freebsd or windows; windows by default.
echo   machine    x86_64 or aarch64; linux and freebsd also riscv64, powerpc64le
echo              and powerpc64, linux also mips64 and mips64el; macos also
echo              universal, both slices, its default. Every other target
echo              defaults to x86_64; this machine is %HOST_MACHINE%.
echo.
echo The default machine builds in bin-^<target^>, any other in
echo bin-^<target^>-^<machine^>. Each build tries its configurations in order -
echo compiler, C standard, whole-program optimisation, processor - and remembers
echo the first that works in .configuration, which it tries first the next time.
echo With no toolchain for the target installed, it offers to download Zig
echo %ZIG_VERSION%, which builds every target, into zig\.
echo.
echo LLVM-C.dll, the official Windows build from the llvm-project release, is
echo unpacked from %LIBRARIES% and must stay with ta.exe, which loads it when it
echo runs. The libraries the API units load (SDL3, OpenAL Soft, zlib, Opus) are
echo unpacked from the folder %LIBRARIES% keeps for the target and machine
echo beside the compiler, which copies the ones a program needs beside the
echo program it links. .github/libraries.sh states where each file came from.
exit /b 0

:clean
del /q %LEFTOVERS% >nul 2>nul
for %%D in (%FOLDERS%) do rmdir /s /q %%D >nul 2>nul
for /d %%D in (bin-*) do rmdir /s /q "%%D" >nul 2>nul
for /d %%D in (.acats-unpack.*) do rmdir /s /q "%%D" >nul 2>nul
echo Cleaned.
exit /b 0

:build
call :select "%~2" "%~3" || exit /b 1
set "CPUS=native any"
set "STAGE=%BIN%"
call :require_sources          || exit /b 1
call :required_library         || exit /b 1
call :compile                  || exit /b 1
call :beside                   || exit /b 1
echo Built %STAGE%\%EXECUTABLE%.
exit /b 0

:package
call :select "%~2" "%~3" || exit /b 1
set "CPUS=baseline any"
set "STAGE=builds\bin-%TARGET%-%MACHINE%"
set "ARCHIVE=builds\bin-%TARGET%-%MACHINE%.zip"
call :require_sources          || exit /b 1
call :required_library         || exit /b 1
echo   emptying %STAGE%
set "KEPT="
if exist "%STAGE%\.configuration" set /p KEPT=<"%STAGE%\.configuration"
rmdir /s /q "%STAGE%" >nul 2>nul
mkdir "%STAGE%"
if defined KEPT >"%STAGE%\.configuration" echo %KEPT%
call :vsix_into                || exit /b 1
call :icons || (
  echo Cannot build the icons. Making archives needs PowerShell 5 or later.
  exit /b 1
)
set "PACKAGING=1"
call :compile                  || exit /b 1
call :beside                   || exit /b 1
echo   copying the example game source into %STAGE%
copy /y "%EXAMPLE%.ada" "%STAGE%\" >nul
if defined LAUNCHER call :launcher || exit /b 1
call :example                  || exit /b 1
if /i "%TARGET%"=="windows" del /q "%STAGE%\%ICON%.ico" >nul 2>nul
if /i "%TARGET%"=="windows" del /q "%STAGE%\ta.pdb" >nul 2>nul
rmdir /s /q staging >nul 2>nul
call :archive                  || exit /b 1
exit /b 0

:vsix
call :select "%~2" "%~3" || exit /b 1
set "STAGE=%BIN%"
call :vsix_into || exit /b 1
echo Built %STAGE%\%VSIX%.
exit /b 0

:select
set "TARGET=%~1"
if not defined TARGET set "TARGET=windows"
set "KNOWN="
for %%T in (%TARGETS%) do (
  if /i "%%T"=="%TARGET%" set "KNOWN=%%T"
)
if defined KNOWN set "TARGET=%KNOWN%"
if not defined KNOWN (
  echo Target is '%TARGET%'; it must be one of %TARGETS%.
  exit /b 1
)
call set "DEFAULT_MACHINE=%%DEFAULT_MACHINE_%TARGET%%%"
set "MACHINE=%~2"
if not defined MACHINE set "MACHINE=%DEFAULT_MACHINE%"
call set "ALIAS=%%MACHINE_%MACHINE%%%"
if defined ALIAS set "MACHINE=%ALIAS%"
call set "MACHINES=%%MACHINES_%TARGET%%%"
set "KNOWN="
for %%M in (%MACHINES%) do (
  if /i "%%M"=="%MACHINE%" set "KNOWN=%%M"
)
if defined KNOWN set "MACHINE=%KNOWN%"
if not defined KNOWN (
  echo Machine is '%MACHINE%'; for %TARGET% it must be one of %MACHINES%.
  exit /b 1
)
call set "BUILT_MACHINES=%%SLICES_%MACHINE%%%"
if not defined BUILT_MACHINES set "BUILT_MACHINES=%MACHINE%"
set "BIN=bin-%TARGET%"
if not "%MACHINE%"=="%DEFAULT_MACHINE%" set "BIN=bin-%TARGET%-%MACHINE%"
set "RUNS="
if "%TARGET%"=="windows" if "%MACHINE%"=="%HOST_MACHINE%" set "RUNS=1"
set "TOOLCHAINS=%TOOLCHAINS_native%"
if not defined RUNS call set "TOOLCHAINS=%%TOOLCHAINS_%TARGET%%%"
set "SLICE=%MACHINE%"
call :fill TOOLCHAINS
call set "EXECUTABLE=%%EXECUTABLE_%TARGET%%%"
call set "COMPILER_FLAGS=%%COMPILER_FLAGS_%TARGET%%%"
call set "LINK_LIBRARIES=%%LINK_LIBRARIES_%TARGET%%%"
call set "ARTWORK=%%ARTWORK_%TARGET%%%"
call set "LAUNCHER=%%LAUNCHER_%TARGET%%%"
call set "LIBRARY_MACHINES=%%LIBRARY_MACHINES_%TARGET%%%"
set "SHARED_LIBRARIES="
for %%M in (%LIBRARY_MACHINES%) do if "%%M"=="%MACHINE%" set "SHARED_LIBRARIES=1"
call set "LIBRARY_FOLDER=%%LIBRARY_FOLDER_%TARGET%_%MACHINE%%%"
if not defined LIBRARY_FOLDER set "LIBRARY_FOLDER=%TARGET%"
call set "REQUIRED_MEMBER=%%REQUIRED_MEMBER_%TARGET%_%MACHINE%%%"
if not defined REQUIRED_MEMBER set "REQUIRED_MEMBER=%REQUIRED_LIBRARY%"
call set "PACKAGED_LIBRARIES=%%PACKAGED_LIBRARIES_%TARGET%%%"
call set "PE_MACHINE=%%PE_MACHINE_%MACHINE%%%"
call set "PORTABLE_CPU=%%PORTABLE_CPU_%HOST_MACHINE%%%"
if not defined PORTABLE_CPU set "PORTABLE_CPU=generic"
exit /b 0

:fill
set "ABI=gnu"
call set "SLICE_ABI=%%ABI_%SLICE%%%"
if defined SLICE_ABI set "ABI=%SLICE_ABI%"
call set "DARWIN=%%DARWIN_ARCH_%SLICE%%%"
call set "%~1=%%%~1:{machine}=%SLICE%%%"
call set "%~1=%%%~1:{abi}=%ABI%%%"
if defined DARWIN call set "%~1=%%%~1:{darwin}=%DARWIN%%%"
exit /b 0

:require_sources
set "MISSING="
for %%F in ("%SOURCE%" "%HEADER%" "%RUNTIME%" "%LEGACY%" "%APIS%") do if not exist %%F set "MISSING=%%~F"
if not defined MISSING exit /b 0
echo Cannot find %MISSING%. Run this script from the folder it came in.
exit /b 1

:required_library
if not "%TARGET%"=="windows" exit /b 0
if exist "%BIN%\%REQUIRED_LIBRARY%" exit /b 0
if not defined SHARED_LIBRARIES (
  echo %LIBRARIES% carries %REQUIRED_LIBRARY% for %LIBRARY_MACHINES% only: put one
  echo built for %MACHINE% in %BIN%\ and run this again.
  exit /b 1
)
if not exist "%LIBRARIES%" (
  echo Cannot find %REQUIRED_LIBRARY% or %LIBRARIES%.
  exit /b 1
)
if not exist "%BIN%" mkdir "%BIN%"
echo   unpacking %REQUIRED_LIBRARY% into %BIN%
powershell -NoProfile -Command ^
  "%TOOLS%" ^
  "Expand-Zip '%LIBRARIES%' 'staging\llvm' 'unpacking %REQUIRED_LIBRARY%';" ^
  "Move-Item 'staging\llvm\%REQUIRED_MEMBER%' '%BIN%' -Force"
rmdir /s /q staging\llvm >nul 2>nul
if exist "%BIN%\%REQUIRED_LIBRARY%" exit /b 0
echo Cannot unpack %LIBRARIES%. Extract %REQUIRED_LIBRARY% into %BIN% by hand and try again.
exit /b 1

:compile
set "CONFIGURATIONS="
for %%t in (%TOOLCHAINS%) do call :rows %%t
if not exist "%STAGE%" mkdir "%STAGE%"
set "MEMORY=%STAGE%\.configuration"
set "OUT=%STAGE%\%EXECUTABLE%"
set "REMEMBERED="
if exist "%MEMORY%" set /p REMEMBERED=<"%MEMORY%"
set "ATTEMPTS="
for %%r in (%CONFIGURATIONS%) do if "%%r"=="%REMEMBERED%" set "ATTEMPTS=%%r"
for %%r in (%CONFIGURATIONS%) do if not "%%r"=="%ATTEMPTS%" call set "ATTEMPTS=%%ATTEMPTS%% %%r"
if not exist staging mkdir staging
del /q staging\failure.log >nul 2>nul
set "REJECTED= "
for %%r in (%ATTEMPTS%) do (
  call :attempt %%r
  if not errorlevel 1 exit /b 0
  if errorlevel 2 exit /b 1
)
if exist staging\failure.log (
  echo No configuration builds %SOURCE% for %TARGET% %MACHINE%. The first said:
  type staging\failure.log
  exit /b 1
)
call :find_zig && (
  echo Building for %TARGET% %MACHINE% needs one of: %TOOLCHAINS%.
  exit /b 1
)
call :offer_zig || exit /b 1
goto compile

:rows
call :family %~1
call set "PROGRAMS=%%PROGRAMS_%FAMILY%%%"
for %%s in (%STANDARDS%) do for %%p in (%PROGRAMS%) do for %%u in (%CPUS%) do call set "CONFIGURATIONS=%%CONFIGURATIONS%% %~1/%%s/%%p/%%u"
exit /b 0

:family
set "FAMILY=gnu"
set "CLANGLESS=%~1"
set "CLANGLESS=%CLANGLESS:clang=%"
if not "%CLANGLESS%"=="%~1" set "FAMILY=llvm"
if "%~1"=="clang-cl" set "FAMILY=msvc"
if "%~1"=="zig" set "FAMILY=zig"
exit /b 0

:attempt
for /f "tokens=1-4 delims=/" %%a in ("%~1") do (
  set "TOOL=%%a"
  set "STANDARD=%%b"
  set "PROGRAM=%%c"
  set "CPU=%%d"
)
call set "UNREJECTED=%%REJECTED: %TOOL% = %%"
if not "%UNREJECTED%"=="%REJECTED%" exit /b 1
call :family %TOOL%
call :driver || exit /b 1
call set "PROGRAM_FLAGS=%%PROGRAM_%PROGRAM%_%FAMILY%%%"
set "RESOURCE="
if defined PACKAGING if "%TARGET%"=="windows" call :resource %FAMILY%
set "DESCRIBED=%DRIVER% -std=%STANDARD% %PROGRAM_FLAGS%"
for %%m in (%BUILT_MACHINES%) do (
  call :slice_flags %%m
  call set "DESCRIBED=%%DESCRIBED%% %%SLICE_FLAGS%%"
)
echo   compiling %SOURCE% with %DESCRIBED%
call :compile_slices >staging\attempt.log 2>&1
if not errorlevel 1 if "%TARGET%"=="windows" call :built_for_machine >>staging\attempt.log 2>&1
if not errorlevel 1 if defined RUNS call :runs >>staging\attempt.log 2>&1
if not errorlevel 1 (
  type staging\attempt.log
  >"%MEMORY%" echo %~1
  echo Built %OUT% with %~1, remembered in %MEMORY%.
  exit /b 0
)
if not exist staging\failure.log copy /y staging\attempt.log staging\failure.log >nul
"%SystemRoot%\System32\findstr.exe" /r /c:"turboada\.[ch][:(][0-9][0-9]*[:,][0-9][0-9]*.*error:" staging\attempt.log >nul && goto attempt_rejected
"%SystemRoot%\System32\findstr.exe" /c:"for another machine than" /c:"bad value" staging\attempt.log >nul && set "REJECTED=%REJECTED%%TOOL% "
if "%~1"=="%REMEMBERED%" del /q "%MEMORY%" >nul 2>nul
goto attempt_failed
:attempt_rejected
if "%~1"=="%REMEMBERED%" (
  type staging\attempt.log
  echo %~1 built %SOURCE% last time and rejects it now: fix the source, or
  echo delete %MEMORY% to try the other configurations.
  exit /b 2
)
set "REJECTED=%REJECTED%%TOOL% "
:attempt_failed
for /f "delims=" %%l in ('%SystemRoot%\System32\findstr.exe /i /c:"error" staging\attempt.log') do (
  echo     %%l
  exit /b 1
)
exit /b 1

:runs
"%OUT%" --version >nul 2>nul && exit /b 0
echo %OUT% was built and does not run.
exit /b 1

:built_for_machine
powershell -NoProfile -Command "%TOOLS% Test-Machine '%OUT%' %PE_MACHINE%" && exit /b 0
echo error: %TOOL% built %OUT% for another machine than %MACHINE%.
exit /b 1

:driver
set "DRIVER=%TOOL%"
if "%FAMILY%"=="zig" goto driver_zig
if "%FAMILY%"=="msvc" goto driver_msvc
if "%TOOL%"=="docker" goto driver_container
if "%TOOL%"=="podman" goto driver_container
where %TOOL% >nul 2>nul
exit /b

:driver_zig
call :find_zig || exit /b 1
set "DRIVER=%ZIG% cc"
exit /b 0

:driver_container
call set "CONTAINER=%%CONTAINER_%MACHINE%%%"
if not defined CONTAINER exit /b 1
where %TOOL% >nul 2>nul || exit /b 1
set DRIVER=%TOOL% run --rm --platform linux/%CONTAINER% --volume "%CD%":/work --workdir /work gcc:13 gcc
exit /b 0

:driver_msvc
where clang-cl >nul 2>nul || exit /b 1
set "RESDIR="
for /f "delims=" %%d in ('clang-cl /clang:-print-resource-dir 2^>nul') do set "RESDIR=%%d"
if not defined RESDIR exit /b 1
set "BUILTINS=%RESDIR%\lib\windows\clang_rt.builtins-%MACHINE%.lib"
if not exist "%BUILTINS%" set "BUILTINS=%RESDIR%\lib\%MACHINE%-pc-windows-msvc\clang_rt.builtins.lib"
if not exist "%BUILTINS%" exit /b 1
set "SYSROOT="
if exist ".xwin\crt\include" if exist ".xwin\sdk\Include" set "SYSROOT=/vctoolsdir .xwin\crt /winsdkdir .xwin\sdk"
exit /b 0

:slice_flags
set "SLICE=%~1"
set "SLICE_CPU=%CPU%"
set "FOREIGN_SLICE="
if not "%TARGET%"=="windows" set "FOREIGN_SLICE=1"
if not "%SLICE%"=="%HOST_MACHINE%" set "FOREIGN_SLICE=1"
if defined FOREIGN_SLICE if "%CPU%"=="native" set "SLICE_CPU=baseline"
set "CPU_KEY=%SLICE%"
if "%FAMILY%"=="zig" set "CPU_KEY=zig"
call set "CPU_FLAGS=%%CPU_%SLICE_CPU%_%CPU_KEY%%%"
call set "MACHINE_FLAGS=%%MACHINE_%SLICE%_%FAMILY%%%"
set "SLICE_FLAGS="
if "%FAMILY%"=="zig" if defined FOREIGN_SLICE call set "SLICE_FLAGS=-target %%ZIG_TARGET_%TARGET%%%"
if not "%FAMILY%"=="zig" call set "SLICE_FLAGS=%%TOOL_TARGET_%TARGET%_%FAMILY%%%"
if defined SLICE_FLAGS call :fill SLICE_FLAGS
if not "%FAMILY%"=="msvc" (
  set "SLICE_FLAGS=%SLICE_FLAGS% %CPU_FLAGS% %MACHINE_FLAGS%"
  exit /b 0
)
for %%f in (%CPU_FLAGS%) do call set "SLICE_FLAGS=%%SLICE_FLAGS%% /clang:%%f"
exit /b 0

:compile_slices
set "SLICES="
for %%m in (%BUILT_MACHINES%) do (
  call :compile_slice %%m || exit /b 1
)
if "%BUILT_MACHINES%"=="%MACHINE%" exit /b 0
echo   joining the %TARGET% slices into a universal binary
del /q "%OUT%" >nul 2>nul
powershell -NoProfile -Command "%TOOLS% Join-Slices '%OUT%' '%SLICES%'" || exit /b 1
del /q %SLICES% >nul 2>nul
exit /b 0

:compile_slice
call :slice_flags %~1
set "SLICE_OUT=%OUT%"
if not "%BUILT_MACHINES%"=="%MACHINE%" set "SLICE_OUT=staging\%EXECUTABLE%-%~1"
set "SLICES=%SLICES% %SLICE_OUT%"
if "%FAMILY%"=="msvc" goto compile_msvc
%DRIVER% %COMPILER_FLAGS% -std=%STANDARD% %PROGRAM_FLAGS% %SLICE_FLAGS% -o "%SLICE_OUT:\=/%" %SOURCE% %RESOURCE% %LINK_LIBRARIES%
exit /b

:compile_msvc
clang-cl /nologo /O2 /clang:-std=%STANDARD% %SLICE_FLAGS% -fuse-ld=lld %SYSROOT% /Fe:"%SLICE_OUT%" %SOURCE% %RESOURCE% "%BUILTINS%"
set "RC=%errorlevel%"
del /q ta.obj >nul 2>nul
exit /b %RC%

:beside
copy /y "%RUNTIME%" "%STAGE%\" >nul
copy /y "%LEGACY%" "%STAGE%\" >nul
copy /y "%APIS%" "%STAGE%\" >nul
if "%TARGET%"=="windows" if not "%STAGE%"=="%BIN%" copy /y "%BIN%\%REQUIRED_LIBRARY%" "%STAGE%\" >nul
if not exist "%LIBRARIES%" exit /b 0
if not defined LIBRARY_MACHINES exit /b 0
if not defined SHARED_LIBRARIES (
  echo   %LIBRARIES% carries no %TARGET% libraries built for %MACHINE%
  exit /b 0
)
echo   unpacking the %TARGET% libraries programs load into %STAGE%
powershell -NoProfile -Command ^
  "%TOOLS%" ^
  "Expand-Zip '%LIBRARIES%' 'staging\payload' 'unpacking %LIBRARIES%';" ^
  "if (Test-Path 'staging\payload\%LIBRARY_FOLDER%') { Copy-Item 'staging\payload\%LIBRARY_FOLDER%\*' '%STAGE%' -Force }"
rmdir /s /q staging\payload >nul 2>nul
exit /b 0

:example
if not exist "%ASSET_ARCHIVE%" (
  echo.
  echo   WARNING: %ASSET_ARCHIVE% is missing; %GAME% ships as
  echo   WARNING: source only, with no assets and no prebuilt binary.
  echo.
  exit /b 0
)
if not defined RUNS (
  echo   cross package: %GAME% is not built; %EXAMPLE% ships as source and asset zip; the built compiler cannot run here to build it
  copy /y "%ASSET_ARCHIVE%" "%STAGE%\" >nul
  exit /b 0
)
echo   unzipping the game assets into %STAGE%
powershell -NoProfile -Command "%TOOLS% Expand-Zip '%ASSET_ARCHIVE%' '%STAGE%' 'unzipping the game assets'" || (
  echo Cannot unzip the game assets. Making archives needs PowerShell 5 or later.
  exit /b 1
)
echo   building %GAME%.exe from %EXAMPLE%.ada with the packaged compiler
set "TA_TARGET_CPU=%PORTABLE_CPU%"
if not defined RESOURCE call :resource
set "GAME_LINK="
if defined RESOURCE set GAME_LINK=-largs "%RESOURCE%"
if not defined RESOURCE if exist "%STAGE%\%ICON%.ico" (
  >staging\te1.rc echo 1 ICON "%ICON_PATH%"
  set "GAME_LINK=-largs staging\te1.rc"
)
"%STAGE%\ta.exe" --gnat -O2 %EXAMPLE%.ada -o "%STAGE%\%GAME%.exe" %GAME_LINK% && goto example_built
if defined RESOURCE goto example_failed
if not defined GAME_LINK goto example_failed
echo.
echo   WARNING: %GAME%.exe is built WITHOUT its icon: no resource compiler
echo   WARNING: (windres, llvm-rc, rc or zig rc) could compile %ARTWORK%.
echo.
"%STAGE%\ta.exe" --gnat -O2 %EXAMPLE%.ada -o "%STAGE%\%GAME%.exe" && goto example_built
:example_failed
set "TA_TARGET_CPU="
echo Cannot build the example game with the packaged compiler.
exit /b 1
:example_built
set "TA_TARGET_CPU="
del /q "%STAGE%\%GAME%.exe.native.ll" "%STAGE%\%GAME%.exe.native.ali" >nul 2>nul
exit /b 0

:archive
if not exist builds mkdir builds
del /q "%ARCHIVE%" >nul 2>nul
powershell -NoProfile -Command "%TOOLS% Compress-Folder '%STAGE%' '%ARCHIVE%' 'packing %ARCHIVE%'" || (
  echo Cannot pack %ARCHIVE%. Making archives needs PowerShell 5 or later.
  exit /b 1
)
rmdir /s /q staging\proof >nul 2>nul
powershell -NoProfile -Command "%TOOLS% Expand-Zip '%ARCHIVE%' 'staging\proof' 'unpacking %ARCHIVE% to prove it'" || exit /b 1
call :prove_%TARGET% || exit /b 1
if defined RUNS (
  call :prove || exit /b 1
) else (
  echo %ARCHIVE% was built for %TARGET% %MACHINE% and cannot run here.
)
rmdir /s /q staging\proof >nul 2>nul
echo Packaged %ARCHIVE%.
exit /b 0

:prove_linux
:prove_freebsd
exit /b 0

:prove_macos
set "WANTED="
for %%m in (%BUILT_MACHINES%) do call set "WANTED=%%WANTED%% %%DARWIN_ARCH_%%m%%"
powershell -NoProfile -Command "%TOOLS% Test-Slices 'staging\proof\%EXECUTABLE%' '%WANTED%'" || (
  echo %ARCHIVE% lacks a slice of%WANTED%.
  exit /b 1
)
exit /b 0

:prove_windows
for %%D in (%EXECUTABLE% %PACKAGED_LIBRARIES%) do if not exist "staging\proof\%%D" (
  echo %ARCHIVE% does not carry %%D.
  exit /b 1
)
powershell -NoProfile -Command "%TOOLS% Test-Machine 'staging\proof' %PE_MACHINE%" || (
  echo %ARCHIVE% carries a program or a library that is not built for %MACHINE%.
  exit /b 1
)
for %%D in (libwinpthread libgcc_s libstdc++ libiconv libxml2 libzstd) do if exist "staging\proof\%%D*.dll" (
  echo %ARCHIVE% carries a MinGW runtime DLL, %%D.
  exit /b 1
)
exit /b 0

:prove
call :version || exit /b 1
set "ANSWERED="
for /f "delims=" %%L in ('staging\proof\ta.exe --version') do if not defined ANSWERED set "ANSWERED=%%L"
if not "%ANSWERED%"=="ta %VERSION%" (
  echo The packaged compiler does not answer 'ta %VERSION%'; it answered:
  "staging\proof\ta.exe" --version
  exit /b 1
)
> "staging\proof\hello.adb" (
  echo with Text_IO;
  echo procedure Hello is
  echo begin
  echo   Text_IO.Put_Line ^("packaged ta works"^);
  echo end Hello;
)
pushd staging\proof
.\ta.exe hello.adb -o hello || (
  popd
  exit /b 1
)
.\hello.exe | "%SystemRoot%\System32\findstr.exe" /c:"packaged ta works" >nul || (
  popd
  echo The packaged compiler cannot build and run a program.
  exit /b 1
)
popd
> "staging\proof\legacy.adb" (
  echo with Ada.Strings.Fixed, Text_IO;
  echo procedure Legacy is
  echo begin
  echo   Text_IO.Put_Line ^(Ada.Strings.Fixed.Trim ^("  legacy units served  ", Ada.Strings.Both^)^);
  echo end Legacy;
)
pushd staging\proof
.\ta.exe legacy.adb -o legacy || (
  popd
  exit /b 1
)
.\legacy.exe | "%SystemRoot%\System32\findstr.exe" /c:"legacy units served" >nul || (
  popd
  echo The packaged compiler cannot serve %LEGACY%.
  exit /b 1
)
popd
> "staging\proof\apis.adb" (
  echo with Interfaces.C.Strings, System, Text_IO, Zlib, Opus, SDL, OpenAL;
  echo procedure Apis is
  echo   use type Interfaces.C.int, Interfaces.C.size_t;
  echo begin
  echo   if Interfaces.C.Strings.Strlen ^(Zlib.zlibVersion^) ^> 0 then
  echo     Text_IO.Put_Line ^("loaded Zlib"^);
  echo   end if;
  echo   if Interfaces.C.Strings.Strlen ^(Opus.opus_get_version_string^) ^> 0 then
  echo     Text_IO.Put_Line ^("loaded Opus"^);
  echo   end if;
  echo   if SDL.SDL_GetVersion ^> 0 then
  echo     Text_IO.Put_Line ^("loaded SDL"^);
  echo   end if;
  echo   if OpenAL.alcGetError ^(System.Null_Address^) ^>= 0 then
  echo     Text_IO.Put_Line ^("loaded OpenAL"^);
  echo   end if;
  echo end Apis;
)
pushd staging\proof
.\ta.exe apis.adb -o apis || (
  popd
  exit /b 1
)
.\apis.exe > apis.out
popd
for %%A in (%PROVED_APIS%) do "%SystemRoot%\System32\findstr.exe" /x /c:"loaded %%A" "staging\proof\apis.out" >nul || (
  echo The packaged compiler cannot serve %APIS% or load the library %%A binds.
  exit /b 1
)
exit /b 0

:version
set "MAJOR="
set "MINOR="
for /f "tokens=3" %%V in ('%SystemRoot%\System32\findstr.exe /r /c:"^#define TURBOADA_VERSION_MAJOR" %HEADER%') do set "MAJOR=%%V"
for /f "tokens=3" %%V in ('%SystemRoot%\System32\findstr.exe /r /c:"^#define TURBOADA_VERSION_MINOR" %HEADER%') do set "MINOR=%%V"
set "VERSION=%MAJOR%.%MINOR%"
if not defined MAJOR goto version_missing
if not defined MINOR goto version_missing
exit /b 0
:version_missing
echo Cannot read TURBOADA_VERSION_MAJOR/_MINOR from %HEADER%.
exit /b 1

:icons
if not exist "%ICON_SOURCE%" exit /b 1
for %%S in (%ICON_LADDER%) do if not exist "%ICON%-%%S.png" exit /b 1
if not exist "%STAGE%" mkdir "%STAGE%"
echo   building the %TARGET% icons
powershell -NoProfile -Command ^
  "%TOOLS%" ^
  "$Png = [IO.File]::ReadAllBytes((Join-Path $PWD '%ICON_SOURCE%'));" ^
  "$Big = { param($v) [byte[]]@((($v -shr 24) -band 255),(($v -shr 16) -band 255)," ^
  "                             (($v -shr 8) -band 255),($v -band 255)) };" ^
  "$Little = { param($v) [byte[]]@(($v -band 255),(($v -shr 8) -band 255)," ^
  "                                (($v -shr 16) -band 255),(($v -shr 24) -band 255)) };" ^
  "$Wide = ($Png[16] -shl 24) + ($Png[17] -shl 16) + ($Png[18] -shl 8) + $Png[19];" ^
  "$Chunk = @{16='icp4';32='icp5';64='icp6';128='ic07';256='ic08';512='ic09';1024='ic10'}[$Wide];" ^
  "if (-not $Chunk) { $Chunk = 'ic07' };" ^
  "$Stage = Join-Path $PWD '%STAGE%';" ^
  "$Ladder = @(foreach ($Size in '%ICON_LADDER%'.Split(' ')) { '%ICON%-' + $Size + '.png' }) + '%ICON_SOURCE%';" ^
  "$Ico = [byte[]]@(0,0,1,0,$Ladder.Count,0); $Images = [byte[]]@(); $Offset = 6 + 16 * $Ladder.Count;" ^
  "foreach ($Name in $Ladder) {" ^
  "  $Entry = [IO.File]::ReadAllBytes((Join-Path $PWD $Name));" ^
  "  $Ico += [byte[]]@($Entry[19],$Entry[23],0,0,1,0,32,0) + (& $Little $Entry.Length) + (& $Little $Offset);" ^
  "  $Images += $Entry; $Offset += $Entry.Length };" ^
  "$Ico += $Images;" ^
  "if ('%TARGET%' -eq 'windows') {" ^
  "  [IO.File]::WriteAllBytes((Join-Path $Stage '%ICON%.ico'), $Ico) };" ^
  "$Icns = [Text.Encoding]::ASCII.GetBytes('icns') + (& $Big ($Png.Length + 16)) +" ^
  "        [Text.Encoding]::ASCII.GetBytes($Chunk) + (& $Big ($Png.Length + 8)) + $Png;" ^
  "if ('%TARGET%' -eq 'macos') {" ^
  "  [IO.File]::WriteAllBytes((Join-Path $Stage '%ICON%.icns'), $Icns) };" ^
  "if ('%TARGET%' -in 'linux', 'freebsd') {" ^
  "  [IO.File]::WriteAllBytes((Join-Path $Stage '%ICON%.png'), $Png) };" ^
  "$Data = $Icns.Length + 4;" ^
  "$Map = [byte[]]::new(24) + [byte[]]@(0,28,0,46,0,0) +" ^
  "       [Text.Encoding]::ASCII.GetBytes('icns') + [byte[]]@(0,0,0,10,191,185,255,255,0,0,0,0);" ^
  "$Fork = (& $Big 256) + (& $Big (256 + $Data)) + (& $Big $Data) + (& $Big 46) +" ^
  "        [byte[]]::new(240) + (& $Big $Icns.Length) + $Icns + $Map;" ^
  "$Double = (& $Big 333319) + (& $Big 131072) + [byte[]]::new(16) + [byte[]]@(0,2) +" ^
  "          (& $Big 9) + (& $Big 50) + (& $Big 32) +" ^
  "          (& $Big 2) + (& $Big 82) + (& $Big $Fork.Length) +" ^
  "          [byte[]]::new(8) + [byte[]]@(4,0) + [byte[]]::new(22) + $Fork;" ^
  "if ('%TARGET%' -eq 'macos') {" ^
  "  New-Item -ItemType Directory -Force -Path (Join-Path $Stage '__MACOSX') > $null;" ^
  "  [IO.File]::WriteAllBytes((Join-Path $Stage '__MACOSX\._ta'), $Double) }"
if exist "%STAGE%\%ARTWORK%" exit /b 0
exit /b 1

:launcher
powershell -NoProfile -Command ^
  "%TOOLS%" ^
  "$Entry = '[Desktop Entry]','Type=Application','Name=TurboAda'," ^
  "         'Comment=TurboAda compiler','Exec=ta %%F','Icon=%ICON%'," ^
  "         'Terminal=true','Categories=Development;Building;';" ^
  "[IO.File]::WriteAllText((Join-Path $PWD '%STAGE%\%LAUNCHER%')," ^
  "                        ($Entry -join [char]10) + [char]10)"
if exist "%STAGE%\%LAUNCHER%" exit /b 0
echo Cannot write %LAUNCHER%. Making archives needs PowerShell 5 or later.
exit /b 1

:vsix_into
if not exist "%BUNDLE%" (
  echo Cannot find %BUNDLE%. Run this script from the folder it came in.
  exit /b 1
)
where node >nul 2>nul || (
  echo node is needed to fold the compiler's tables into the extension.
  exit /b 1
)
if not exist "%STAGE%" mkdir "%STAGE%"
del /q "%STAGE%\%VSIX%" >nul 2>nul
rmdir /s /q staging\vsix >nul 2>nul
mkdir staging\vsix\extension\syntaxes
for %%F in ("%MANUAL%" "%ICON%.png" turboada-logo.png) do (
  if exist %%F ( copy /y %%F staging\vsix\extension\ >nul ) else (
    echo %%~F is missing; building %VSIX% without it.
  )
)
echo   splitting %BUNDLE%
call :split
echo   folding the compiler's tables into the extension
node staging\vsix\extension\fold-tables.js staging\vsix\extension turboada.h || exit /b 1
del /q staging\vsix\extension\fold-tables.js
echo   packing %VSIX%
powershell -NoProfile -Command ^
  "%TOOLS%" ^
  "Compress-Folder 'staging\vsix' 'staging\vsix.zip' 'packing %VSIX%';" ^
  "Move-Item 'staging\vsix.zip' '%STAGE%\%VSIX%' -Force"
rmdir /s /q staging\vsix >nul 2>nul
if exist "%STAGE%\%VSIX%" exit /b 0
echo Cannot write %VSIX%. Making archives needs PowerShell 5 or later.
exit /b 1

:split
setlocal disabledelayedexpansion
set "OUT="
for /f "delims=" %%L in ('findstr /n "^" "%BUNDLE%"') do (
  set "LINE=%%L"
  setlocal enabledelayedexpansion
  set "LINE=!LINE:*:=!"
  set "TAG="
  if "!LINE:~0,7!"=="<script" set "TAG=1"
  if "!LINE!"=="</script>" set "TAG=1"
  if defined TAG (
    endlocal
    set "OUT="
    for /f tokens^=2^ delims^=^" %%N in ("%%L") do call :destination "%%N"
  ) else (
    if defined OUT >>"!OUT!" echo(!LINE!
    endlocal
  )
)
endlocal
exit /b 0

:destination
set "NAME=%~1"
set "OUT=staging\vsix\extension\%NAME%"
if "%NAME:~0,22%"=="extension.vsixmanifest" set "OUT=staging\vsix\%NAME%"
if "%NAME:~0,1%"=="[" set "OUT=staging\vsix\%NAME%"
type nul >"%OUT%"
exit /b 0

:resource
set "RESOURCE=staging\icon.res.o"
if "%~1"=="zig" set "RESOURCE=staging\icon.res"
if not exist staging mkdir staging
del /q staging\icon.rc staging\icon.res staging\icon.res.o >nul 2>nul
if not exist "%STAGE%\%ICON%.ico" call :icons
set "ICON_PATH=%CD%\%STAGE%\%ICON%.ico"
set "ICON_PATH=%ICON_PATH:\=/%"
set "WINDRES=%MACHINE%-w64-mingw32-windres"
where %WINDRES% >nul 2>nul || if "%MACHINE%"=="x86_64" set "WINDRES=windres"
if exist "%STAGE%\%ICON%.ico" >staging\icon.rc echo 1 ICON "%ICON_PATH%"
if exist staging\icon.rc if "%~1"=="zig" %ZIG% rc staging\icon.rc "%RESOURCE%" >nul 2>nul
if exist staging\icon.rc if not "%~1"=="zig" %WINDRES% staging\icon.rc -O coff -o "%RESOURCE%" >nul 2>nul
if exist staging\icon.rc if not exist "%RESOURCE%" (
  set "RESOURCE=staging\icon.res"
  llvm-rc /nologo /fo staging\icon.res staging\icon.rc >nul 2>nul
)
del /q staging\icon.rc >nul 2>nul
if exist "%RESOURCE%" exit /b 0
set "RESOURCE="
echo WARNING: building without the icon; %ARTWORK% could not be compiled in.
exit /b 0

:find_zig
set "ZIG=zig"
where zig >nul 2>nul && exit /b 0
set "ZIG=zig\zig.exe"
if exist "%ZIG%" exit /b 0
set "ZIG="
exit /b 1

:offer_zig
call :find_zig && exit /b 0
echo No toolchain for %TARGET% %MACHINE% was found. Zig %ZIG_VERSION% is one download
echo that builds every target.
set /p "REPLY=Download it now? [y/N] "
if /i not "%REPLY%"=="y" (
  echo Install one of %TOOLCHAINS% and run this again.
  exit /b 1
)
powershell -NoProfile -Command ^
  "%TOOLS%" ^
  "Get-File '%ZIG_URL%' 'zig.zip' 'downloading Zig %ZIG_VERSION%';" ^
  "Expand-Zip 'zig.zip' '.' 'unpacking Zig %ZIG_VERSION%';" ^
  "Move-Item '%ZIG_NAME%' 'zig' -Force;" ^
  "Remove-Item 'zig.zip'"
set "ZIG=zig\zig.exe"
if exist "%ZIG%" exit /b 0
set "ZIG="
echo Cannot download Zig. Install one of %TOOLCHAINS% and try again.
exit /b 1

#TOOLS#
$ErrorActionPreference = 'Stop'
$ProgressPreference    = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol =
  [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$Drawn   = -not [Console]::IsOutputRedirected -and $env:NO_ANIMATE -ne '1'
$Esc     = [string][char]27
$Dim     = if ($Drawn -and $env:NO_COLOUR -ne '1') { "$Esc[2m" } else { '' }
$Off     = if ($Dim) { "$Esc[0m" } else { '' }
$Full    = [string][char]0x2588
$Empty   = [string][char]0x00B7
$Eighths = @('') + (0x258F, 0x258E, 0x258D, 0x258C, 0x258B, 0x258A, 0x2589 | ForEach-Object { [string][char]$_ })
$Pulses  = 0x25E6, 0x25CC, 0x25CD, 0x25CE | ForEach-Object { [string][char]$_ }
$Clock   = [Diagnostics.Stopwatch]::StartNew()
$global:Drew = -1000
if ($Drawn) { [Console]::OutputEncoding = [Text.Encoding]::UTF8 }
$Darwin_Cpus = @{ 16777223 = 'x86_64'; 16777228 = 'arm64' }
$Fat_Magic   = 3405691582

function Resolve-Here ([string] $Path) {
  if ([IO.Path]::IsPathRooted($Path)) { return [IO.Path]::GetFullPath($Path) }
  [IO.Path]::GetFullPath((Join-Path $PWD $Path))
}

function Write-Frame ([string] $Text) { [Console]::Out.Write("`r$Esc[2K$Text") }

function Show-Pulse ([string] $Label) {
  if (-not $Drawn) { return }
  $Now = $Clock.ElapsedMilliseconds
  if ($Now - $global:Drew -lt 120) { return }
  $global:Drew = $Now
  Write-Frame ("  $Dim" + $Pulses[[int][Math]::Floor($Now / 240) % 4] + " $Label$Off")
}

function Show-Bar ([double] $Done, [double] $Total, [string] $Label) {
  if (-not $Drawn) { return }
  if ($Total -le 0) { Show-Pulse $Label; return }
  $Now = $Clock.ElapsedMilliseconds
  if ($Done -lt $Total -and $Now - $global:Drew -lt 40) { return }
  $global:Drew = $Now
  $Fill  = [Math]::Min($Done / $Total, 1.0) * 32
  $Whole = [int][Math]::Floor($Fill)
  $Part  = [int][Math]::Floor(($Fill - $Whole) * 8)
  $Cells = $Full * $Whole
  if ($Whole -lt 32 -and $Part -gt 0) { $Cells += $Eighths[$Part]; $Whole++ }
  $Cells += $Empty * (32 - $Whole)
  $Percent = [int][Math]::Floor([Math]::Min($Done / $Total, 1.0) * 100)
  Write-Frame ("  $Dim$Cells$Off " + ('{0,3}' -f $Percent) + "%  $Dim$Label$Off")
}

function Start-Step { if ($Drawn) { [Console]::Out.Write("$Esc[?25l") }; $global:Drew = -1000 }
function Stop-Step  { if ($Drawn) { [Console]::Out.Write("`r$Esc[2K$Esc[?25h") } }

function Get-File ([string] $Url, [string] $Out, [string] $Label) {
  Add-Type -AssemblyName System.Net.Http
  $Client = New-Object Net.Http.HttpClient
  Start-Step
  try {
    $Response = $Client.GetAsync($Url, [Net.Http.HttpCompletionOption]::ResponseHeadersRead).GetAwaiter().GetResult()
    [void] $Response.EnsureSuccessStatusCode()
    $Total  = $Response.Content.Headers.ContentLength
    if ($null -eq $Total) { $Total = 0 }
    $Source = $Response.Content.ReadAsStreamAsync().GetAwaiter().GetResult()
    $Target = [IO.File]::Create((Resolve-Here $Out))
    try {
      $Buffer = New-Object byte[] 65536
      $Done   = 0
      while (($Read = $Source.Read($Buffer, 0, $Buffer.Length)) -gt 0) {
        $Target.Write($Buffer, 0, $Read)
        $Done += $Read
        Show-Bar $Done $Total $Label
      }
    } finally { $Target.Dispose(); $Source.Dispose() }
  } finally { $Client.Dispose(); Stop-Step }
}

function Expand-Zip ([string] $Zip, [string] $Destination, [string] $Label) {
  Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
  $Root    = (Resolve-Here $Destination).TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
  $Archive = [IO.Compression.ZipFile]::OpenRead((Resolve-Here $Zip))
  Start-Step
  try {
    $Count = $Archive.Entries.Count
    $Done  = 0
    foreach ($Entry in $Archive.Entries) {
      $Path = [IO.Path]::GetFullPath((Join-Path $Root $Entry.FullName))
      if (-not $Path.StartsWith($Root, [StringComparison]::OrdinalIgnoreCase)) {
        throw "$($Entry.FullName) would land outside $Destination"
      }
      if ($Entry.FullName.EndsWith('/') -or $Entry.FullName.EndsWith('\')) {
        [void] [IO.Directory]::CreateDirectory($Path)
      } else {
        [void] [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($Path))
        [IO.Compression.ZipFileExtensions]::ExtractToFile($Entry, $Path, $true)
      }
      $Done++
      Show-Bar $Done $Count $Label
    }
  } finally { $Archive.Dispose(); Stop-Step }
}

function Compress-Folder ([string] $Folder, [string] $Zip, [string] $Label) {
  Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
  $Root  = (Resolve-Here $Folder).TrimEnd('\', '/')
  $Files = @(Get-ChildItem -LiteralPath $Root -Recurse -Force -File |
             Where-Object { $_.DirectoryName -ne $Root -or
                            -not $_.Name.StartsWith('.') })
  $Bare  = @(Get-ChildItem -LiteralPath $Root -Recurse -Force -Directory |
             Where-Object { -not (Get-ChildItem -LiteralPath $_.FullName -Force) })
  $Out   = Resolve-Here $Zip
  if (Test-Path -LiteralPath $Out) { Remove-Item -LiteralPath $Out -Force }
  $Archive = [IO.Compression.ZipFile]::Open($Out, [IO.Compression.ZipArchiveMode]::Create)
  Start-Step
  try {
    $Done = 0
    foreach ($File in $Files) {
      $Name = $File.FullName.Substring($Root.Length + 1).Replace('\', '/')
      [void] [IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
        $Archive, $File.FullName, $Name, [IO.Compression.CompressionLevel]::Optimal)
      $Done++
      Show-Bar $Done $Files.Count $Label
    }
    foreach ($Directory in $Bare) {
      [void] $Archive.CreateEntry($Directory.FullName.Substring($Root.Length + 1).Replace('\', '/') + '/')
    }
  } finally { $Archive.Dispose(); Stop-Step }
}

function Get-Big ([byte[]] $Bytes, [int] $At) {
  ([uint32] $Bytes[$At] -shl 24) -bor ([uint32] $Bytes[$At + 1] -shl 16) -bor
  ([uint32] $Bytes[$At + 2] -shl 8) -bor [uint32] $Bytes[$At + 3]
}

function Get-Big-Bytes ([uint32] $Value) {
  [byte[]] @((($Value -shr 24) -band 255), (($Value -shr 16) -band 255),
             (($Value -shr 8) -band 255), ($Value -band 255))
}

function Join-Slices ([string] $Out, [string] $Slices) {
  $Names   = $Slices.Trim() -split '\s+'
  $Align   = 16384
  $Offset  = $Align
  $Entries = @()
  $Bodies  = @()
  foreach ($Name in $Names) {
    $Bytes    = [IO.File]::ReadAllBytes((Resolve-Here $Name))
    $Entries += ,@([BitConverter]::ToUInt32($Bytes, 4), [BitConverter]::ToUInt32($Bytes, 8), $Offset, $Bytes.Length)
    $Bodies  += ,$Bytes
    $Offset   = ($Offset + $Bytes.Length + $Align - 1) -band (-bnot ($Align - 1))
  }
  $Joined = (Get-Big-Bytes $Fat_Magic) + (Get-Big-Bytes $Names.Count)
  foreach ($Entry in $Entries) {
    $Joined += (Get-Big-Bytes $Entry[0]) + (Get-Big-Bytes $Entry[1]) + (Get-Big-Bytes $Entry[2]) +
               (Get-Big-Bytes $Entry[3]) + (Get-Big-Bytes 14)
  }
  for ($i = 0; $i -lt $Bodies.Count; $i++) {
    $Joined += [byte[]]::new($Entries[$i][2] - $Joined.Length) + $Bodies[$i]
  }
  [IO.File]::WriteAllBytes((Resolve-Here $Out), $Joined)
}

function Test-Machine ([string] $Path, [int] $Wanted) {
  foreach ($File in Get-ChildItem -LiteralPath (Resolve-Here $Path) -File |
                    Where-Object { '.exe', '.dll' -contains $_.Extension }) {
    $Bytes  = New-Object byte[] 4096
    $Stream = [IO.File]::OpenRead($File.FullName)
    try { [void] $Stream.Read($Bytes, 0, $Bytes.Length) } finally { $Stream.Dispose() }
    $Header = [BitConverter]::ToInt32($Bytes, 60)
    if ($Header -lt 0 -or $Header + 6 -gt $Bytes.Length -or
        [BitConverter]::ToUInt16($Bytes, $Header + 4) -ne $Wanted) {
      throw "$($File.Name) is not built for the machine of this package"
    }
  }
}

function Test-Slices ([string] $Path, [string] $Wanted) {
  $Bytes = [IO.File]::ReadAllBytes((Resolve-Here $Path))
  $Found = if ((Get-Big $Bytes 0) -eq $Fat_Magic) {
    @(for ($i = 0; $i -lt (Get-Big $Bytes 4); $i++) { $Darwin_Cpus[[int] (Get-Big $Bytes (8 + 20 * $i))] })
  } else { @($Darwin_Cpus[[int] [BitConverter]::ToUInt32($Bytes, 4)]) }
  foreach ($Slice in $Wanted.Trim() -split '\s+') {
    if ($Found -notcontains $Slice) { throw "$Path lacks the $Slice slice" }
  }
}
