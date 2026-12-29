STAGE = if [ -t 1 ]; then printf '  \033[2m%s\033[0m\n' "$(1)"; \
        else printf '  %s\n' "$(1)"; fi

TARGET_Darwin   = macos
TARGET_FreeBSD  = freebsd
TARGET_Linux    = linux
TARGETS         = linux macos freebsd windows

MACHINES_linux          = x86_64 aarch64 riscv64 powerpc64le powerpc64 mips64 mips64el
MACHINES_macos          = universal aarch64 x86_64
MACHINES_freebsd        = x86_64 aarch64 riscv64 powerpc64le powerpc64
MACHINES_windows        = x86_64 aarch64
MACHINE_amd64           = x86_64
MACHINE_arm64           = aarch64
MACHINE_riscv           = riscv64
MACHINE_ppc64le         = powerpc64le
MACHINE_ppc64           = powerpc64
DEFAULT_MACHINE_macos   = universal
DEFAULT_MACHINE_windows = x86_64
NATIVE_MACHINES_macos   = aarch64 x86_64
SLICES_universal        = aarch64 x86_64
UNAME_MACHINE_FreeBSD   = -p

Machine_Named = $(or $(MACHINE_$1),$1)

HOST_SYSTEM     := $(shell uname -s)
HOST_MACHINE    := $(call Machine_Named,$(shell uname $(or $(UNAME_MACHINE_$(HOST_SYSTEM)),-m)))
HOST_IS_MACOS   := $(filter Darwin,$(HOST_SYSTEM))
HOST_IS_WINDOWS := $(filter MINGW% MSYS% CYGWIN%,$(HOST_SYSTEM))
HOST_TARGET     := $(or $(TARGET_$(HOST_SYSTEM)),\
                     $(if $(HOST_IS_WINDOWS),windows,linux))
TARGET          ?= $(HOST_TARGET)
FOREIGN         := $(filter-out $(HOST_TARGET),$(TARGET))
DEFAULT_MACHINE := $(or $(DEFAULT_MACHINE_$(TARGET)),$(if $(FOREIGN),x86_64,$(HOST_MACHINE)))
MACHINE         ?= $(DEFAULT_MACHINE)
override MACHINE := $(call Machine_Named,$(MACHINE))
BUILT_MACHINES  := $(or $(SLICES_$(MACHINE)),$(MACHINE))
CROSS           := $(or $(FOREIGN),$(filter-out $(HOST_MACHINE) $(NATIVE_MACHINES_$(TARGET)),$(BUILT_MACHINES)))
RUNS            := $(if $(FOREIGN),,$(filter $(HOST_MACHINE),$(BUILT_MACHINES)))

Found = $(if $(shell command -v $1 2>/dev/null),$1)
Abi   = $(or $(ABI_$1),gnu)

TOOLCHAINS_linux   = $(if $(CROSS),$(MACHINE)-linux-$(call Abi,$(MACHINE))-gcc \
                       $(MACHINE)-unknown-linux-$(call Abi,$(MACHINE))-gcc \
                       $(if $(CONTAINER_$(MACHINE)),docker podman),gcc clang) zig
TOOLCHAINS_macos   = $(if $(CROSS),o64-clang,gcc clang) zig
TOOLCHAINS_freebsd = $(if $(CROSS),,clang gcc) zig
TOOLCHAINS_windows = $(if $(CROSS),$(MACHINE)-w64-mingw32-gcc,gcc) clang zig
STANDARDS          = gnu2x gnu17 gnu11
PROGRAMS_gnu       = lto whole
PROGRAMS_llvm      = whole
PROGRAMS_zig       = whole
CPUS               = native any

NAMED          = $(if $(filter command% environment%,$(origin $1)),$($1))
TOOLCHAINS     = $(call NAMED,CC) \
                 $(filter-out $(call NAMED,CC),$(TOOLCHAINS_$(TARGET)))
CONFIGURATIONS = $(foreach Toolchain,$(TOOLCHAINS),\
                   $(foreach Standard,$(STANDARDS),\
                     $(foreach Program,$(PROGRAMS_$(call Family,$(Toolchain))),\
                       $(foreach Cpu,$(CPUS),\
                         $(Toolchain)/$(Standard)/$(Program)/$(Cpu)))))
MEMORY         = $(OUTPUT_DIR)/.configuration
REMEMBERED     = $(filter $(CONFIGURATIONS),$(shell cat $(MEMORY) 2>/dev/null))
ATTEMPTS       = $(REMEMBERED) $(filter-out $(REMEMBERED),$(CONFIGURATIONS))

FAMILY_zig               = zig
PROGRAM_lto_gnu          = -fwhole-program -flto=$(LTO_JOBS)
PROGRAM_whole_gnu        = -fwhole-program
MACHINE_x86_64_gnu       = -maccumulate-outgoing-args
LTO_JOBS                 = $(if $(HOST_IS_WINDOWS),1 -flto-partition=one,auto)
CPU_native_x86_64        = -march=native
CPU_baseline_x86_64      = -march=x86-64 -mtune=generic
CPU_native_aarch64       = -mcpu=native
CPU_baseline_aarch64     = -march=armv8-a
CPU_native_riscv64       = -mcpu=native
CPU_baseline_riscv64     = -march=rv64gc
CPU_native_powerpc64le   = -mcpu=native
CPU_baseline_powerpc64le = -mcpu=power8
CPU_native_powerpc64     = -mcpu=native
CPU_baseline_powerpc64   = -mcpu=powerpc64
CPU_native_mips64        = -march=native
CPU_baseline_mips64      = -march=mips64r2
CPU_native_mips64el      = -march=native
CPU_baseline_mips64el    = -march=mips64r2
CPU_native_zig           = -mcpu=native
CPU_baseline_zig         = -mcpu=baseline
PORTABLE_CPU_x86_64      = x86-64-v2
ABI_mips64               = gnuabi64
ABI_mips64el             = gnuabi64
DARWIN_ARCH_aarch64      = arm64
DARWIN_ARCH_x86_64       = x86_64
CONTAINER_x86_64         = amd64
CONTAINER_aarch64        = arm64
CONTAINER_riscv64        = riscv64
CONTAINER_powerpc64le    = ppc64le
CONTAINER_mips64el       = mips64le
ZIG_TARGET_linux         = $1-linux-$(call Abi,$1).2.34
ZIG_TARGET_macos         = $1-macos
ZIG_TARGET_freebsd       = $1-freebsd
ZIG_TARGET_windows       = $1-windows-gnu
TOOL_TARGET_macos_gnu    = -arch $(DARWIN_ARCH_$1)
TOOL_TARGET_macos_llvm   = -arch $(DARWIN_ARCH_$1)
TOOL_TARGET_windows_llvm = --target=$1-w64-mingw32
DRIVER_zig               = $(ZIG) cc
DRIVER_docker            = docker $(CONTAINED_GCC)
DRIVER_podman            = podman $(CONTAINED_GCC)
CONTAINED_GCC            = run --rm --platform linux/$(CONTAINER_$(MACHINE)) \
                           --volume $(CURDIR):/work --workdir /work gcc:13 gcc

Field         = $(word $2,$(subst /, ,$1))
Family        = $(or $(FAMILY_$1),$(if $(findstring clang,$1),llvm,gnu))
Driver        = $(or $(DRIVER_$1),$1)
Foreign_Slice = $(or $(FOREIGN),$(filter-out $(HOST_MACHINE),$1))
Row_Family    = $(call Family,$(call Field,$1,1))
Row_Driver    = $(strip $(call Driver,$(call Field,$1,1)))
Row_Flags     = $(strip -std=$(call Field,$1,2) \
                  $(PROGRAM_$(call Field,$1,3)_$(call Row_Family,$1)))
Slice_Cpu     = $(if $(and $(filter native,$1),$(call Foreign_Slice,$2)),baseline,$1)
Slice_Flags   = $(strip $(if $(filter zig,$(call Row_Family,$1)),\
                  $(if $(call Foreign_Slice,$2),\
                    -target $(call ZIG_TARGET_$(TARGET),$2)) \
                  $(CPU_$(call Slice_Cpu,$(call Field,$1,4),$2)_zig),\
                  $(call TOOL_TARGET_$(TARGET)_$(call Row_Family,$1),$2) \
                  $(CPU_$(call Slice_Cpu,$(call Field,$1,4),$2)_$2) \
                  $(MACHINE_$2_$(call Row_Family,$1))))
Describe      = $(call Row_Driver,$1) $(call Row_Flags,$1) \
                $(foreach Machine,$(BUILT_MACHINES),\
                  $(call Slice_Flags,$1,$(Machine)))
Compile_To    = $(call Row_Driver,$1) $(COMPILER_FLAGS) $(call Row_Flags,$1) \
                $(call Slice_Flags,$1,$2) $(call NAMED,CFLAGS) -o $3 \
                turboada.c $(RESOURCE) $(LINK_LIBRARIES)
Command       = $(if $(word 2,$(BUILT_MACHINES)),\
                  $(foreach Machine,$(BUILT_MACHINES),\
                    $(call Compile_To,$1,$(Machine),\
                      $(call Slice_Path,$(Machine))) &&) \
                  $(LIPO) -create -output $(EXECUTABLE_PATH) $(SLICES),\
                  $(call Compile_To,$1,$(MACHINE),$(EXECUTABLE_PATH)))

SOURCE_ERROR = turboada\.[ch]:[0-9]+:[0-9]+: (fatal )?error
ATTEMPT_LOG  = staging/attempt.log
FAILURE_LOG  = staging/failure.log
RUNS_HERE    = $(if $(RUNS),./$(EXECUTABLE_PATH) --version >/dev/null 2>&1,:)

BUILD_EXECUTABLE = \
  mkdir -p staging $(OUTPUT_DIR); rm -f $(FAILURE_LOG); Skipped=; \
  Attempt () { \
    case " $$Skipped " in *" $${1%%/*} "*) return 1;; esac; \
    command -v $$2 >/dev/null 2>&1 || return 1; \
    $(call STAGE,compiling turboada.c with $$3); \
    if { eval "$$4" && { $(RUNS_HERE) || { \
           echo "$(EXECUTABLE_PATH) was built and does not run"; false; }; }; \
       } >$(ATTEMPT_LOG) 2>&1; then \
      cat $(ATTEMPT_LOG); echo $$1 >$(MEMORY); \
      echo "Built $(EXECUTABLE_PATH) with $$1, remembered in $(MEMORY)."; \
      return 0; \
    fi; \
    test -f $(FAILURE_LOG) || cp $(ATTEMPT_LOG) $(FAILURE_LOG); \
    if grep -Eq '$(SOURCE_ERROR)' $(ATTEMPT_LOG); then \
      test "$$1" != "$(REMEMBERED)" || { cat $(ATTEMPT_LOG); \
        echo "$$1 built turboada.c last time and rejects it now: fix the"; \
        echo "source, or delete $(MEMORY) to try the other configurations."; \
        exit 1; }; \
      Skipped="$$Skipped $${1%%/*}"; \
    elif test "$$1" = "$(REMEMBERED)"; then rm -f $(MEMORY); fi; \
    printf '    %s\n' \
      "`grep -m1 -i error $(ATTEMPT_LOG) || tail -n1 $(ATTEMPT_LOG)`"; \
    return 1; \
  }; \
  $(foreach Row,$(ATTEMPTS),\
    Attempt $(Row) $(firstword $(call Row_Driver,$(Row))) \
      '$(strip $(call Describe,$(Row)))' \
      '$(strip $(call Command,$(Row)))' ||) \
  { if test -f $(FAILURE_LOG); then \
      echo "No configuration builds turboada.c for $(TARGET) $(MACHINE);"; \
      echo "the first said:"; cat $(FAILURE_LOG); \
    else \
      echo "Building for $(TARGET) $(MACHINE) needs one of:" \
           "$(strip $(TOOLCHAINS))."; \
    fi; \
    exit 1; }

RUNTIME     = turboada-runtime.ada
LEGACY      = turboada-runtime-legacy.ada
APIS        = turboada-runtime-apis.ada
RUNTIMES    = $(RUNTIME) $(LEGACY) $(APIS)
EXAMPLE     = turboada-example-game
ASSET_ARCHIVE = $(EXAMPLE)-assets.zip
GAME        = te1
GAME_ICON   = staging/$(ICON).ico
GAME_MARK   = TURBOICO
MANUAL      = turboada-manual.md
VSIX        = turboada.vsix
VSIX_STAGE  = staging/vsix
BUNDLE      = turboada-extension.html
ICON        = turboada-icon
ICON_SOURCE = $(ICON).png
ICON_LADDER = $(foreach Size,16 32 48,$(ICON)-$(Size).png) $(ICON_SOURCE)
LEFTOVERS   = ta ta.exe ta.pdb ta.obj LLVM-C.dll $(VSIX) icon.rc icon.res \
              icon.res.o te1.rc zig.zip

ICON_WRITER = \
  Byte () { printf "\\$$(printf '%03o' $$(($$1 & 255)))"; }; \
  Big () { Byte $$(($$1 >> 24)); Byte $$(($$1 >> 16)); \
           Byte $$(($$1 >> 8)); Byte $$1; }; \
  Little () { Byte $$1; Byte $$(($$1 >> 8)); \
              Byte $$(($$1 >> 16)); Byte $$(($$1 >> 24)); }; \
  Short () { Byte $$(($$1 >> 8)); Byte $$1; }; \
  Zeros () { Written=0; while [ $$Written -lt $$1 ]; do Byte 0; \
             Written=$$((Written + 1)); done; }; \
  Number () { od -An -tu1 -j$$1 -N4 $${2:-$(ICON_SOURCE)} \
              | { read a b c d; echo $$((a<<24 | b<<16 | c<<8 | d)); }; }; \
  Length=`wc -c < $(ICON_SOURCE)`; Width=`Number 16`; \
  case $$Width in \
    16) Chunk=icp4;; 32) Chunk=icp5;; 64) Chunk=icp6;; 128) Chunk=ic07;; \
    256) Chunk=ic08;; 512) Chunk=ic09;; 1024) Chunk=ic10;; *) Chunk=ic07;; \
  esac

ICON_ICO = { Short 0; Byte 1; Byte 0; Byte $(words $(ICON_LADDER)); Byte 0; \
             Offset=$$((6 + 16 * $(words $(ICON_LADDER)))); \
             for Entry in $(ICON_LADDER); do Size=`wc -c < $$Entry`; \
               Byte $$((`Number 16 $$Entry` % 256)); \
               Byte $$((`Number 20 $$Entry` % 256)); \
               Byte 0; Byte 0; Byte 1; Byte 0; Byte 32; Byte 0; \
               Little $$Size; Little $$Offset; Offset=$$((Offset + Size)); \
             done; cat $(ICON_LADDER); }

ICON_ICNS = { printf icns; Big $$((Length + 16)); printf %s $$Chunk; \
              Big $$((Length + 8)); cat $(ICON_SOURCE); }

ICON_RSRC = Icns=`wc -c < $(OUTPUT_DIR)/$(ICON).icns`; Data=$$((Icns + 4)); \
            { Big 333319; Big 131072; Zeros 16; Short 2; \
              Big 9; Big 50; Big 32; \
              Big 2; Big 82; Big $$((256 + Data + 46)); \
              Zeros 8; Short 1024; Zeros 22; \
              Big 256; Big $$((256 + Data)); Big $$Data; Big 46; \
              Zeros 240; Big $$Icns; cat $(OUTPUT_DIR)/$(ICON).icns; \
              Zeros 24; Short 28; Short 46; Short 0; \
              printf icns; Short 0; Short 10; \
              Short 49081; Short 65535; Big 0; }

Slice_Path = staging/$(EXECUTABLE)-$1
SLICES     = $(foreach Machine,$(BUILT_MACHINES),$(call Slice_Path,$(Machine)))

LLVM_DIRECTORIES     = /opt/homebrew/opt/llvm/lib /usr/local/opt/llvm/lib \
                       /Library/Developer/CommandLineTools/usr/lib
LLVM_PRESENT_Darwin  = ls $(addsuffix /libLLVM.dylib,$(LLVM_DIRECTORIES)) \
                       2>/dev/null | grep -q .
LLVM_PRESENT_Linux   = ldconfig -p 2>/dev/null \
                       | grep -Eq 'libLLVM(-|\.so\.)(1[7-9]|[2-9][0-9])'
LLVM_PRESENT_FreeBSD = ls /usr/local/llvm[0-9]*/lib/libLLVM*.so* 2>/dev/null \
                       | grep -q .
LLVM_PRESENT_Windows = test -f $(BIN_DIR)/$(REQUIRED_LIBRARY)
LLVM_INSTALL_Darwin  = Install brew install llvm
LLVM_INSTALL_FreeBSD = Install pkg install -y llvm
LLVM_INSTALL_Linux   = Install apt-get install -y \
                         --no-install-recommends llvm; \
                       Install dnf install -y llvm-libs; \
                       Install pacman -S --noconfirm llvm-libs; \
                       Install zypper install -y libLLVM; \
                       Install apk add llvm-libs
LLVM_INSTALL_Windows = Install $(UNPACK_LIBRARIES) $(BIN_DIR)
COMPILER_INSTALL_Darwin  = Install xcode-select --install
COMPILER_INSTALL_FreeBSD = Install pkg install -y gcc
COMPILER_INSTALL_Linux   = Install apt-get install -y \
                             --no-install-recommends gcc libc6-dev; \
                           Install dnf install -y gcc; \
                           Install pacman -S --noconfirm gcc; \
                           Install zypper install -y gcc; \
                           Install apk add gcc musl-dev
COMPILER_INSTALL_Windows = Install pacman -S --noconfirm \
                             $${MINGW_PACKAGE_PREFIX:-mingw-w64-x86_64}-gcc
PROVISION_HOST    = $(if $(HOST_IS_WINDOWS),Windows,$(HOST_SYSTEM))
LLVM_PRESENT      = $(or $(LLVM_PRESENT_$(PROVISION_HOST)),$(LLVM_PRESENT_Linux))
LLVM_INSTALL      = $(or $(LLVM_INSTALL_$(PROVISION_HOST)),$(LLVM_INSTALL_Linux))
COMPILER_INSTALL  = $(or $(COMPILER_INSTALL_$(PROVISION_HOST)),\
                      $(COMPILER_INSTALL_Linux))
TOOLCHAIN_PRESENT = { $(foreach Toolchain,$(TOOLCHAINS),\
                        command -v $(firstword $(call Driver,$(Toolchain))) ||) \
                      false; } >/dev/null 2>&1
INSTALL_SUDO      = $(if $(HOST_IS_MACOS)$(HOST_IS_WINDOWS),,$(SUDO))

Installer = Install () { \
              command -v $$1 >/dev/null 2>&1 || return 0; \
              echo "$1 not found - installing with $$1"; \
              $(INSTALL_SUDO) "$$@" && $2 && exit 0; \
            }

ZIG_VERSION       = 0.16.0
ZIG_NAME          = zig-$(HOST_MACHINE)-$(HOST_TARGET)-$(ZIG_VERSION)
ZIG_PACKING       = $(if $(HOST_IS_WINDOWS),zip,tar.xz)
ZIG_UNPACK_zip    = unzip -q
ZIG_UNPACK_tar.xz = tar -xJf
ZIG_URL           = https://ziglang.org/download/$(ZIG_VERSION)/$(ZIG_NAME).$(ZIG_PACKING)
ZIG               = $(or $(call Found,zig),$(CURDIR)/zig/zig)
FETCH_ZIG         = echo "Zig $(ZIG_VERSION) builds every target; it is one" \
                         "download into zig/, which make finds by itself."; \
                    Reply=; \
                    if [ -t 0 ]; then printf 'Download it now? [y/N] '; \
                      read Reply; fi; \
                    test "$$Reply" = y || test "$$Reply" = Y || { \
                      echo "Install one of them and run make again."; \
                      exit 0; }; \
                    $(call STAGE,downloading $(ZIG_NAME)); \
                    { curl -fsSLo zig.$(ZIG_PACKING) $(ZIG_URL) || \
                      wget -qO zig.$(ZIG_PACKING) $(ZIG_URL); } && \
                    $(ZIG_UNPACK_$(ZIG_PACKING)) zig.$(ZIG_PACKING) && \
                    rm -rf zig zig.$(ZIG_PACKING) && mv $(ZIG_NAME) zig

COMPILER_FLAGS_linux      = -O3 -Wall -g0
COMPILER_FLAGS_macos      = -O3 -Wall -g0
COMPILER_FLAGS_freebsd    = -O3 -Wall -g0
COMPILER_FLAGS_windows    = -O2 -Wall -g0
LINK_LIBRARIES_linux      = -lpthread -ldl -lm
LINK_LIBRARIES_freebsd    = -lpthread -lm
LINK_LIBRARIES_windows    = -static
SLICED_macos              = lipo
SUFFIX_windows            = .exe
ARTWORK_linux             = $(ICON).png
ARTWORK_macos             = $(ICON).icns
ARTWORK_freebsd           = $(ICON).png
ARTWORK_windows           = $(ICON).ico
ICON_BUILD_linux          = cp $(ICON_SOURCE) $(OUTPUT_DIR)/$(ICON).png
ICON_BUILD_freebsd        = $(ICON_BUILD_linux)
ICON_BUILD_macos          = $(ICON_ICNS) > $(OUTPUT_DIR)/$(ICON).icns; \
                            mkdir -p $(OUTPUT_DIR)/__MACOSX; \
                            $(ICON_RSRC) > $(OUTPUT_DIR)/__MACOSX/._$(EXECUTABLE)
ICON_BUILD_windows        = $(ICON_ICO) > $(OUTPUT_DIR)/$(ICON).ico
ICON_EMBED_linux          = { cat $(GAME_ICON); \
                              printf '$(GAME_MARK)%010d' \
                                `wc -c < $(GAME_ICON)`; \
                            } >> $(GAME_PATH)
ICON_EMBED_macos          = cp $(OUTPUT_DIR)/__MACOSX/._$(EXECUTABLE) \
                               $(OUTPUT_DIR)/__MACOSX/._$(GAME)
ICON_EMBED_freebsd        = $(ICON_EMBED_linux)
ICON_EMBED_windows        = :
GAME_LINK_windows         = $(if $(RESOURCE),-largs $(RESOURCE))
UNPACKAGED_windows        = $(ICON).ico ta.pdb
LAUNCHER_linux            = turboada.desktop
LAUNCHER_freebsd          = turboada.desktop
RESOURCE_COMPILER_windows = $(firstword $(foreach Compiler,\
                              $(MACHINE)-w64-mingw32-windres windres \
                              llvm-windres,$(call Found,$(Compiler))))
RUNNER_windows            = $(if $(filter x86_64,$(MACHINE)),\
                              $(if $(call Found,wine),env -u TMPDIR wine))
LIBRARY_MACHINES_linux    = x86_64
LIBRARY_MACHINES_macos    = universal aarch64 x86_64
LIBRARY_MACHINES_windows  = x86_64 aarch64
LIBRARY_PATTERN_linux     = linux/*
LIBRARY_PATTERN_macos     = macos/*
LIBRARY_PATTERN_windows   = LLVM-C.dll windows/*
LIBRARY_PATTERN_windows_aarch64 = windows-aarch64/*
REQUIRED_LIBRARY_windows  = LLVM-C.dll
PACKAGED_LIBRARIES_windows = LLVM-C.dll SDL3.dll soft_oal.dll zlib1.dll opus.dll
PROVED_APIS_linux         = Zlib Opus SDL OpenAL
PROVED_APIS_windows       = Zlib Opus SDL OpenAL
PE_MACHINE_x86_64         = 100 134
PE_MACHINE_aarch64        = 100 170
API_LOADED_Zlib           = Interfaces.C.Strings.Strlen (Zlib.zlibVersion) > 0
API_LOADED_Opus           = Interfaces.C.Strings.Strlen \
                              (Opus.opus_get_version_string) > 0
API_LOADED_SDL            = SDL.SDL_GetVersion > 0
API_LOADED_OpenAL         = OpenAL.alcGetError (System.Null_Address) >= 0

$(if $(filter $(TARGETS),$(TARGET)),,\
  $(error TARGET is '$(TARGET)'; it must be one of $(TARGETS)))
$(if $(filter $(MACHINES_$(TARGET)),$(MACHINE)),,\
  $(error MACHINE is '$(MACHINE)'; for $(TARGET) it must be one of \
    $(MACHINES_$(TARGET))))

$(foreach Role,COMPILER_FLAGS SUFFIX ARTWORK LAUNCHER RESOURCE_COMPILER \
               LIBRARY_MACHINES LIBRARY_PATTERN REQUIRED_LIBRARY SLICED \
               LINK_LIBRARIES RUNNER ICON_EMBED GAME_LINK PACKAGED_LIBRARIES,\
  $(eval $(Role) = $(value $(Role)_$(TARGET))))

SHARED_LIBRARIES = $(if $(filter $(MACHINE),$(LIBRARY_MACHINES)),\
                     $(or $(LIBRARY_PATTERN_$(TARGET)_$(MACHINE)),$(LIBRARY_PATTERN)))
UNPACK_LIBRARIES = unzip -qoj $(LIBRARY_SOURCE) \
                     $(patsubst %,'%',$(SHARED_LIBRARIES)) -d
PROVED_APIS      = $(or $(if $(SHARED_LIBRARIES),$(PROVED_APIS_$(TARGET))),Zlib)
LIBRARIES_NOTE   = test -z "$(LIBRARY_PATTERN)" || \
                   test -n "$(SHARED_LIBRARIES)" || \
                   echo "  $(LIBRARY_SOURCE) carries no $(TARGET) libraries" \
                        "built for $(MACHINE)"

BIN_DIR           = bin-$(TARGET)$(if $(filter $(DEFAULT_MACHINE),\
                      $(MACHINE)),,-$(MACHINE))
BIN_DIRS          = $(foreach Target,$(TARGETS),bin-$(Target) bin-$(Target)-*)
PACKAGE_DIR       = builds/bin-$(TARGET)-$(MACHINE)
OUTPUT_DIR        = $(BIN_DIR)
LIBRARY_SOURCE    = bin-libraries.zip
EXECUTABLE        = ta$(SUFFIX)
EXECUTABLE_PATH   = $(OUTPUT_DIR)/$(EXECUTABLE)
MACHINE_STAMP     = $(BIN_DIR)/.machine
BESIDE_RUNTIMES   = $(addprefix $(BIN_DIR)/,$(RUNTIMES))
BESIDE_LIBRARIES  = $(BIN_DIR)/.bundled-libraries
RESOURCE_OBJECT   = $(if $(RESOURCE_COMPILER),staging/$(ICON).o)

LIPO := $(shell command -v lipo || command -v llvm-lipo || \
                command -v "$$(llvm-config --bindir 2>/dev/null)/llvm-lipo")
SUDO := $(shell [ $$(id -u) -eq 0 ] || echo sudo)

ARCHIVE       = builds/bin-$(TARGET)-$(MACHINE).zip
PROOF         = staging/proof
VERSION      := $(shell sed -n \
                  's/^\#define TURBOADA_VERSION_M[AI][JN]OR *\([0-9]*\).*/\1/p' \
                  turboada.h | paste -sd. -)
MINGW_RUNTIME = 'libwinpthread\|libgcc_s\|libstdc++\|libiconv\|libxml2\|libzstd'

PROVE_CONTENTS_linux   = :
PROVE_CONTENTS_freebsd = :
PROVE_CONTENTS_macos   = archs=$$($(LIPO) -archs $(PROOF)/ta); \
                         for want in $(foreach Machine,$(BUILT_MACHINES),\
                                       $(DARWIN_ARCH_$(Machine))); do \
                           echo "$$archs" | grep -qw $$want || { \
                             echo "$(ARCHIVE) lacks the $$want slice"; \
                             exit 1; }; \
                         done
PE_MACHINE_OF          = Pe_Machine () { \
                           At=`od -An -tu1 -j60 -N4 "$$1" | { read a b c d; \
                                 echo $$((a | b << 8 | c << 16 | d << 24)); }`; \
                           od -An -tu1 -j$$((At + 4)) -N2 "$$1" \
                             | { read a b; echo "$$a $$b"; }; }
PROVE_CONTENTS_windows = $(PE_MACHINE_OF); \
                         for File in $(EXECUTABLE) $(PACKAGED_LIBRARIES); do \
                           test -f $(PROOF)/$$File || { \
                             echo "$(ARCHIVE) does not carry $$File"; \
                             exit 1; }; \
                         done; \
                         for File in $(PROOF)/*.exe $(PROOF)/*.dll; do \
                           test "`Pe_Machine $$File`" = \
                                "$(PE_MACHINE_$(MACHINE))" || { \
                             echo "$(ARCHIVE) carries `basename $$File`, which" \
                                  "is not built for $(MACHINE)"; \
                             exit 1; }; \
                         done; \
                         if unzip -l $(ARCHIVE) | grep -qi $(MINGW_RUNTIME); \
                         then \
                           echo "$(ARCHIVE) carries a MinGW runtime DLL"; \
                           exit 1; \
                         fi
PROVE_VERSION = cd $(PROOF) && chmod +x $(EXECUTABLE) && \
  { $(RUNNER) ./$(EXECUTABLE) --version | tr -d '\r' \
      | grep -xF "ta $(VERSION)" >/dev/null || \
    { echo "the packaged compiler does not answer 'ta $(VERSION)'"; exit 1; }; }
PROVE_RUNS  = $(if $(RUNS),$(PROVE_HERE),$(PROVE_CROSS))
PROVE_CROSS = $(if $(RUNNER),\
  $(PROVE_VERSION) && echo "$(ARCHIVE) runs under $(lastword $(RUNNER))",\
  echo "$(ARCHIVE) was built for $(TARGET) $(MACHINE) and cannot run here")
PROVE_HERE  = $(PROVE_VERSION) && \
  printf '%s\n' 'with Text_IO;' 'procedure Hello is' 'begin' \
    '  Text_IO.Put_Line ("packaged ta works");' 'end Hello;' > hello.adb && \
  ./$(EXECUTABLE) hello.adb -o hello && \
  { ./hello | grep -xF "packaged ta works" >/dev/null || \
    { echo "the packaged compiler cannot build and run a program"; \
      exit 1; }; } && \
  printf '%s\n' 'with Ada.Strings.Fixed, Text_IO;' 'procedure Legacy is' \
    'begin' '  Text_IO.Put_Line (Ada.Strings.Fixed.Trim' \
    '    ("  legacy units served  ", Ada.Strings.Both));' \
    'end Legacy;' > legacy.adb && \
  ./$(EXECUTABLE) legacy.adb -o legacy && \
  { ./legacy | grep -xF "legacy units served" >/dev/null || \
    { echo "the packaged compiler cannot serve $(LEGACY)"; exit 1; }; } && \
  printf '%s\n' \
    'with Interfaces.C.Strings, System, Text_IO;' \
    $(foreach Api,$(PROVED_APIS),'with $(Api);') \
    'procedure Apis is' '  use type Interfaces.C.int, Interfaces.C.size_t;' \
    'begin' \
    $(foreach Api,$(PROVED_APIS),'  if $(API_LOADED_$(Api)) then' \
      '    Text_IO.Put_Line ("loaded $(Api)");' '  end if;') \
    'end Apis;' > apis.adb && \
  ./$(EXECUTABLE) apis.adb -o apis && ./apis | tr -d '\r' > apis.out && \
  for Api in $(PROVED_APIS); do \
    grep -xF "loaded $$Api" apis.out >/dev/null || \
    { echo "the packaged compiler cannot serve $(APIS) or load the" \
           "library $$Api binds"; exit 1; }; \
  done

GAME_PATH     = $(OUTPUT_DIR)/$(GAME)$(SUFFIX)
BUILD_EXAMPLE = $(if $(wildcard $(ASSET_ARCHIVE)),$(if $(RUNS),\
  unzip -qo $(ASSET_ARCHIVE) -d $(OUTPUT_DIR) && \
  TA_TARGET_CPU=$(or $(PORTABLE_CPU_$(HOST_MACHINE)),generic) \
    ./$(EXECUTABLE_PATH) --gnat -O2 $(EXAMPLE).ada -o $(GAME_PATH) \
      $(GAME_LINK) && \
    $(ICON_EMBED) && \
    rm -f $(GAME_PATH).native.ll $(GAME_PATH).native.ali,\
  cp $(ASSET_ARCHIVE) $(OUTPUT_DIR)/ && \
    echo "  cross package: $(GAME) is not built; $(EXAMPLE) ships as" \
         "source and asset zip; the built compiler cannot run here"),\
  echo "  $(ASSET_ARCHIVE) is missing: $(GAME) ships as source only")

PACK_VSIX = \
  command -v zip >/dev/null || { echo "zip is needed to package"; exit 1; }; \
  command -v node >/dev/null || { \
    echo "node is needed to fold the compiler's tables into the extension"; \
    exit 1; }; \
  mkdir -p $(dir $1) && rm -rf $(VSIX_STAGE) && \
  mkdir -p $(VSIX_STAGE)/extension/syntaxes && \
  cp $(ICON).png turboada-logo.png $(VSIX_STAGE)/extension/ && \
  { test -f $(MANUAL) && cp $(MANUAL) $(VSIX_STAGE)/extension/ || \
    echo "$(MANUAL) is missing; packaging without the manual search"; } && \
  $(call STAGE,splitting $(BUNDLE)) && \
  awk '/^<\/script>$$/ { out = ""; next } \
       /^<script/ { match ($$0, /id="[^"]*"/); \
                    name = substr ($$0, RSTART + 4, RLENGTH - 5); \
                    out = (name ~ /^(extension.vsixmanifest|\[)/) \
                          ? "$(VSIX_STAGE)/" name \
                          : "$(VSIX_STAGE)/extension/" name; next } \
       out != "" { print > out }' $(BUNDLE) && \
  $(call STAGE,folding the compiler's tables into the extension) && \
  node $(VSIX_STAGE)/extension/fold-tables.js $(VSIX_STAGE)/extension turboada.h && \
  rm $(VSIX_STAGE)/extension/fold-tables.js && rm -f $1 && \
  $(call STAGE,packing $(VSIX)) && \
  (cd $(VSIX_STAGE) && zip -qr $(abspath $1) .) && rm -rf $(VSIX_STAGE)

all: build

build: ta $(if $(RUNS),provision-llvm)

icon: $(GAME_ICON)

$(GAME_ICON): $(ICON_LADDER)
	@mkdir -p $(@D)
	@$(call STAGE,writing $@ for $(GAME) to carry)
	@$(ICON_WRITER); $(ICON_ICO) > $@

ta: $(EXECUTABLE_PATH) $(BESIDE_RUNTIMES) $(BESIDE_LIBRARIES)

$(EXECUTABLE_PATH): turboada.c turboada.h $(MACHINE_STAMP) | provision-toolchain
	@$(BUILD_EXECUTABLE)

$(MACHINE_STAMP): FORCE
	@mkdir -p $(@D)
	@test "`cat $@ 2>/dev/null`" = "$(MACHINE)" || echo $(MACHINE) > $@

$(BESIDE_RUNTIMES): $(BIN_DIR)/%: %
	@mkdir -p $(@D)
	@$(call STAGE,copying $< beside the compiler)
	cp $< $@

$(BESIDE_LIBRARIES): $(wildcard $(LIBRARY_SOURCE)) $(MACHINE_STAMP)
	@mkdir -p $(@D)
	@$(call STAGE,unpacking the libraries programs load beside the compiler)
	@$(LIBRARIES_NOTE)
	test -z "$(SHARED_LIBRARIES)" || test ! -f $(LIBRARY_SOURCE) || \
	  ! command -v unzip >/dev/null || \
	  $(UNPACK_LIBRARIES) $(@D) || test $$? -eq 11
	touch $@

provision-llvm:
	@$(LLVM_PRESENT) && exit 0; \
	 $(call Installer,libLLVM,$(LLVM_PRESENT)); \
	 $(LLVM_INSTALL); \
	 echo "libLLVM 17 or later not found; install the system's llvm package"

provision-toolchain:
	@$(TOOLCHAIN_PRESENT) && exit 0; \
	 echo "Building for $(TARGET) $(MACHINE) needs one of:" \
	      "$(strip $(TOOLCHAINS))."; \
	 $(if $(CROSS),$(FETCH_ZIG),\
	   $(call Installer,a C compiler,$(TOOLCHAIN_PRESENT)); \
	   $(COMPILER_INSTALL); \
	   echo "No C compiler could be installed; install GCC or Clang.")

package: OUTPUT_DIR = $(PACKAGE_DIR)
package: CPUS       = baseline any
package: RESOURCE   = $(RESOURCE_OBJECT)
package: turboada.c turboada.h $(RUNTIMES) $(ICON_LADDER) $(GAME_ICON) \
         provision-toolchain $(if $(RUNS),provision-llvm)
	@test -z "$(SHARED_LIBRARIES)" || test -f $(LIBRARY_SOURCE) || { \
	  echo "$(LIBRARY_SOURCE) holds the only copy of the libraries"; \
	  echo "$(TARGET) loads at run time, and is missing"; exit 1; }
	@test -z "$(REQUIRED_LIBRARY)" || test -n "$(SHARED_LIBRARIES)" || \
	  test -f $(BIN_DIR)/$(REQUIRED_LIBRARY) || { \
	  echo "$(LIBRARY_SOURCE) carries $(REQUIRED_LIBRARY) for" \
	       "$(LIBRARY_MACHINES) only: put one built for $(MACHINE)"; \
	  echo "in $(BIN_DIR)/ and package again"; exit 1; }
	@test -z "$(SLICED)" || test -n "$(LIPO)" || { \
	  echo "joining and proving the $(TARGET) slices needs lipo"; exit 1; }
	@$(call STAGE,emptying $(OUTPUT_DIR))
	@Kept=`cat $(MEMORY) 2>/dev/null`; rm -rf $(OUTPUT_DIR); \
	 mkdir -p staging $(OUTPUT_DIR); \
	 test -z "$$Kept" || echo "$$Kept" > $(MEMORY)
	@$(call PACK_VSIX,$(OUTPUT_DIR)/$(VSIX))
	@$(call STAGE,building the $(TARGET) icon)
	@$(ICON_WRITER); $(ICON_BUILD_$(TARGET))
	@test -z "$(RESOURCE_OBJECT)" || { set -x; \
	  echo '1 ICON "$(abspath $(OUTPUT_DIR)/$(ICON).ico)"' \
	    | $(RESOURCE_COMPILER) -O coff -o $(RESOURCE_OBJECT); }
	@test -n "$(RESOURCE_OBJECT)$(filter-out windows,$(TARGET))" || \
	  echo "No resource compiler: $(EXECUTABLE) is built without its icon."
	@$(BUILD_EXECUTABLE)
	rm -f $(addprefix $(OUTPUT_DIR)/,$(UNPACKAGED_$(TARGET)))
	cp $(RUNTIMES) $(EXAMPLE).ada $(OUTPUT_DIR)/
	test -z "$(LAUNCHER)" || printf '%s\n' '[Desktop Entry]' \
	  'Type=Application' 'Name=TurboAda' 'Comment=TurboAda compiler' \
	  'Exec=ta %F' 'Icon=$(ICON)' 'Terminal=true' \
	  'Categories=Development;Building;' > $(OUTPUT_DIR)/$(LAUNCHER)
	@$(LIBRARIES_NOTE)
	test -z "$(SHARED_LIBRARIES)" || \
	  $(UNPACK_LIBRARIES) $(OUTPUT_DIR)
	test -z "$(REQUIRED_LIBRARY)" || test ! -f $(BIN_DIR)/$(REQUIRED_LIBRARY) || \
	  cp $(BIN_DIR)/$(REQUIRED_LIBRARY) $(OUTPUT_DIR)/
	@$(call STAGE,building $(GAME) from $(EXAMPLE).ada)
	$(BUILD_EXAMPLE)
	@$(call STAGE,packing $(ARCHIVE))
	@rm -f $(ARCHIVE)
	cd $(OUTPUT_DIR) && zip -qr $(abspath $(ARCHIVE)) . -x '.*'
	@$(call STAGE,proving $(ARCHIVE))
	rm -rf $(PROOF) && mkdir -p $(PROOF) && unzip -q $(ARCHIVE) -d $(PROOF)
	$(PROVE_CONTENTS_$(TARGET))
	$(PROVE_RUNS)
	rm -rf $(PROOF)
	@echo "Packaged $(ARCHIVE):"; unzip -l $(ARCHIVE) | tail -n +4

vsix: $(BIN_DIR)/$(VSIX)
	@echo "Built $<:"; unzip -l $< | tail -n +4

$(BIN_DIR)/$(VSIX): $(BUNDLE) turboada.h $(ICON).png $(wildcard $(MANUAL))
	@$(call PACK_VSIX,$@)

help:
	@printf '%s\n' \
	  'Makes TurboAda: the compiler, the runtimes beside it and the libraries' \
	  'programs load.' \
	  '' \
	  '  make [command] [TARGET=target] [MACHINE=machine]' \
	  '' \
	  '  build     The compiler, its runtimes and libraries in bin-<target>;' \
	  '            the default. make ta does the same without installing' \
	  '            libLLVM.' \
	  '  package   Everything a release carries, in builds/bin-<target>-<machine>/,' \
	  '            zipped beside it and proven: version, programs built and' \
	  '            run, the macOS slices, the Windows DLL set.' \
	  '  vsix      The VS Code extension, bin-<target>/$(VSIX).' \
	  '  clean     Deletes the bin-<target> folders, builds, staging, any Zig,' \
	  '            the test results and the leftovers of older builds.' \
	  '  help      Shows this.' \
	  '' \
	  '  TARGET    linux, macos, freebsd or windows; this system ($(HOST_TARGET))' \
	  '            by default.' \
	  '  MACHINE   x86_64 or aarch64; linux and freebsd also riscv64,' \
	  '            powerpc64le and powerpc64, linux also mips64 and mips64el;' \
	  '            macos also universal, both slices, its default. Windows' \
	  '            defaults to x86_64, this system to this machine' \
	  '            ($(HOST_MACHINE)), any other target to x86_64.' \
	  '' \
	  'The default machine builds in bin-<target>, any other in' \
	  'bin-<target>-<machine>. Each build tries its configurations in order -' \
	  'compiler, C standard, whole-program optimisation, processor - and' \
	  'remembers the first that works in .configuration, which it tries first' \
	  'the next time. A missing C compiler and libLLVM are installed with the' \
	  'system package manager; a cross build with no cross toolchain offers to' \
	  'download Zig into zig/. $(LIBRARY_SOURCE) holds the libraries the API' \
	  'units load (SDL3, OpenAL Soft, zlib, Opus) and the Windows LLVM-C.dll,' \
	  'one folder per target and machine, unpacked beside the compiler;' \
	  '.github/libraries.sh states where each file came from.'

clean: clean-test
	rm -f $(LEFTOVERS)
	rm -rf staging builds zig $(BIN_DIRS)

clean-test:
	rm -rf test_results acats_logs .acats-unpack.*

FORCE:

.PHONY: all build ta icon package vsix help provision-llvm \
        provision-toolchain clean clean-test FORCE
