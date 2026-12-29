#!/usr/bin/env bash
#  libraries.sh keeps bin-libraries.zip honest.  The archive holds the
#  shared libraries a package carries beside the compiler - LLVM-C.dll for a
#  Windows compiler, and what the API units of turboada-runtime-apis.ada
#  load (SDL 3, OpenAL Soft, zlib, Opus) - one folder a system, and one a
#  machine where a system has more than one.  The manifest below states
#  where each file came from; this script reads it, and is run by hand when
#  a library is updated, never by the ordinary build.
#
#    libraries.sh verify   every member of the archive is a row of the
#                              manifest with that SHA-256, and every row a
#                              member
#    libraries.sh fetch    downloads the archive each row names into
#                              staging/libraries/sources and checks its
#                              SHA-256; a row taken unchanged from a release
#                              (origin `release') is then checked against
#                              the file inside it
#    libraries.sh build    builds the rows of origin `built' whose recipe
#                              is below - the Windows ARM64 libraries their
#                              projects publish no binary of - from their
#                              sources, with Zig as the C and C++ compiler
#                              for aarch64-windows-gnu, into
#                              staging/libraries/windows-aarch64, and prints
#                              each file's SHA-256
#    libraries.sh pack     puts the fetched and built Windows ARM64
#                              files into bin-libraries.zip under
#                              windows-aarch64/
#
#  It needs curl, sha256sum, unzip, zip and tar, and 7z to look inside a
#  .dmg; build also needs cmake,
#  ninja and Zig (on PATH, in zig/ as the makefile leaves it, or named by
#  ZIG), the version the manifest's rows were built with being the
#  makefile's ZIG_VERSION.  Zig is the whole toolchain: compiler, MinGW-w64
#  headers and libraries, libc++, archiver and resource compiler.
#
#  The recipes, which are the exact commands of the manifest's built rows:
#
#    zlib     target zlib, as zlib1.dll (the name zlib's own Windows
#             makefile gives it): cmake -DZLIB_BUILD_TESTING=OFF
#             -DZLIB_BUILD_STATIC=OFF -DZLIB_INSTALL=OFF
#    Opus     target opus, as opus.dll.  The tag archive has no
#             package_version file (the release tarball does), so one is
#             written with the row's version.  Opus finds an ARM
#             processor's features at run time, on Windows only when MSVC
#             compiles it, and its NEON code is declared only with that
#             detection, so this build is the portable C one, without
#             intrinsics: cmake -DBUILD_SHARED_LIBS=ON
#             -DOPUS_BUILD_PROGRAMS=OFF -DOPUS_BUILD_TESTING=OFF
#             -DOPUS_DISABLE_INTRINSICS=ON
#    OpenAL   target OpenAL, as soft_oal.dll (the name the project's own
#             Windows archive gives it), without C++ modules, which CMake
#             builds only with a dependency scanner Zig does not carry:
#             cmake -DLIBTYPE=SHARED -DALSOFT_UTILS=OFF -DALSOFT_EXAMPLES=OFF
#             -DALSOFT_TESTS=OFF -DALSOFT_INSTALL=OFF
#             -DALSOFT_ENABLE_MODULES=OFF -DCMAKE_CXX_SCAN_FOR_MODULES=OFF
#             -DCMAKE_DLLTOOL=CMAKE_DLLTOOL-NOTFOUND (no .def and import
#             library are made; Zig's linker writes no .def)
#
#  Every recipe is configured with -G Ninja -DCMAKE_BUILD_TYPE=Release, the
#  toolchain file written below, and a project include that drops the `lib'
#  prefix and gives the target its file name.
set -euo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
manifest() { cat <<'MANIFEST'
# Where every file of bin-libraries.zip came from, one row a
# member of the archive.
#
# member    the file's path in the archive.  LLVM-C.dll at the root and
#           windows/ are Windows on x86-64, windows-aarch64/ is Windows on
#           ARM64, linux/ is Linux on x86-64, macos/ holds universal
#           libraries (x86-64 and ARM64).
# library   the project, and version its version: what the file itself
#           reports (LLVM's version string, SDL's revision, AL_VERSION,
#           zlib's and libopus's version strings).
# origin    release: the file is, byte for byte, the file `within' the
#           archive `source', an asset of the project's own release on
#           GitHub.  built: libraries.sh built it from `source', the
#           project's source at that version, with Zig 0.16.0 (zig cc and
#           zig c++ -target aarch64-windows-gnu) and CMake; the commands are
#           in that script.  unrecorded: the manual (F.8) says the file was
#           built from the project's release of this version; nothing in the
#           tree records the build, so no source is stated.
# source    the URL of that archive, and source-sha256 its SHA-256; - when
#           unrecorded.
# within    release: the file's path inside the archive.  Otherwise -.
# sha256    the SHA-256 of the member.
#
# Read by the commands below (verify, fetch, build, pack) and checked against
# the archive by repro/the_library_archive_is_what_its_manifest_states.
member	library	version	origin	source	source-sha256	within	sha256
LLVM-C.dll	LLVM	22.1.8	release	https://github.com/llvm/llvm-project/releases/download/llvmorg-22.1.8/clang+llvm-22.1.8-x86_64-pc-windows-msvc.tar.xz	d96c2cc1736f4eb7fa43cb9bbdf56d93551a9ae0a9aadb9c99c3c3b2b712a234	clang+llvm-22.1.8-x86_64-pc-windows-msvc/bin/LLVM-C.dll	33d7f6e569dbcf119d3789a5662b6ba43a6f88f4f0c6df3a95ea27c668118356
windows/SDL3.dll	SDL	3.4.16	release	https://github.com/libsdl-org/SDL/releases/download/release-3.4.16/SDL3-devel-3.4.16-VC.zip	1a784cb2a5c64d56fe7a62090fe9d242d9865f235e4ea9678f1a6ba4e693e7de	SDL3-3.4.16/lib/x64/SDL3.dll	1f98969319302a100931f4385e5918a0bd53ab07773040682d22e7edb54858c0
windows/soft_oal.dll	OpenAL Soft	1.25.2	release	https://github.com/kcat/openal-soft/releases/download/1.25.2/openal-soft-1.25.2-bin.zip	67a0c4b800bd860c93c04f38caf8cbe4875f9c84700ac430efc451f70e265434	openal-soft-1.25.2-bin/bin/Win64/soft_oal.dll	3963b06e319180700be0bcc0d027336664bb3a4975876b4a5442f10746fab5b4
windows/zlib1.dll	zlib	1.3.2	unrecorded	-	-	-	f0fa735fb61503d8f265b064aee4ec668919fc63b0299ac247e72236da75ba38
windows/opus.dll	Opus	1.6.1	unrecorded	-	-	-	09fcc4591274fddaf32597efa711c2c996e0570d109e2e1d6a3f3d6c003f3138
windows-aarch64/LLVM-C.dll	LLVM	22.1.8	release	https://github.com/llvm/llvm-project/releases/download/llvmorg-22.1.8/clang+llvm-22.1.8-aarch64-pc-windows-msvc.tar.xz	de718c58ebbc5f61d58c17b90457fcf42983bc2c4a4aba3e010d108713bfd7f1	clang+llvm-22.1.8-aarch64-pc-windows-msvc/bin/LLVM-C.dll	b3c1c9cc7d53fdedcce1f46564496f4a6eb68d0b2fad05e750ccd3c5874961f0
windows-aarch64/SDL3.dll	SDL	3.4.16	release	https://github.com/libsdl-org/SDL/releases/download/release-3.4.16/SDL3-devel-3.4.16-VC.zip	1a784cb2a5c64d56fe7a62090fe9d242d9865f235e4ea9678f1a6ba4e693e7de	SDL3-3.4.16/lib/arm64/SDL3.dll	3fbdc441fed35b9ea63a89541351bd0f8ac948f4cd99369bf56eaf9d624c103f
windows-aarch64/soft_oal.dll	OpenAL Soft	1.25.2	built	https://github.com/kcat/openal-soft/archive/refs/tags/1.25.2.tar.gz	fb27e5839aa11f0e5b9d33756965291fad5d6909ab928ea1f796f4a1a6877894	-	ef83d4b98de0375d9c110c10174b0a7d223ea720243dab252460f38eae9a785b
windows-aarch64/zlib1.dll	zlib	1.3.2	built	https://github.com/madler/zlib/releases/download/v1.3.2/zlib-1.3.2.tar.gz	bb329a0a2cd0274d05519d61c667c062e06990d72e125ee2dfa8de64f0119d16	-	ee4de91e129629ad5f22e4eecdd1de8d38f40f59318c63ae5016fc962e2397eb
windows-aarch64/opus.dll	Opus	1.6.1	built	https://github.com/xiph/opus/archive/refs/tags/v1.6.1.tar.gz	bf0b97ec7a65890b8db90ef94c4d6c18de12584c3085031953a10986f5917745	-	76cd5132a195188ca6ac65b1c4c8331840655491f3bacfae28fe54eeb7b9a723
linux/libSDL3.so.0	SDL	3.4.16	unrecorded	-	-	-	2401e787b1444ad3385563b76d4d738fa169c94588d9e5388c888c5fb3ccd604
linux/libopenal.so.1	OpenAL Soft	1.25.2	unrecorded	-	-	-	37436ae5cbd7e1a0fb0690574d73ec548b9db295d6bbd5ce718250aa675256d8
linux/libz.so.1	zlib	1.3.2	unrecorded	-	-	-	9d8282d47819c616a8897c5dda2ed85956bd03e92ed36b8180b4bf86aaf13a6c
linux/libopus.so.0	Opus	1.6.1	unrecorded	-	-	-	23e752ee4e07edbc4a76f1971b12debc68ae99e532f883ef9cc1facdbdb0ee66
macos/libSDL3.0.dylib	SDL	3.4.16	release	https://github.com/libsdl-org/SDL/releases/download/release-3.4.16/SDL3-3.4.16.dmg	675660a9e457239af615f9e41f788612168d1639b9d2eda2957e8dace26687fd	SDL3/SDL3.xcframework/macos-arm64_x86_64/SDL3.framework/Versions/A/SDL3	546ce8509e3ead9ef8776bc71d15728824d21f4fb141fe433340253562024689
macos/libopus.0.dylib	Opus	1.6.1	unrecorded	-	-	-	a05878349c5c86b6915756d88bd8be89acb438328de369b274114fc368c0a7f9
MANIFEST
}
archive=$here/bin-libraries.zip
work=${WORK:-$here/staging/libraries}
sources=$work/sources
folder=windows-aarch64
triple=aarch64-windows-gnu

die () { echo "libraries.sh: $*" >&2; exit 1; }
rows () { manifest | awk -F'\t' '!/^#/ && $1 != "member" && NF'; }
sum () { sha256sum "$1" | cut -d' ' -f1; }

find_zig () {
  zig=${ZIG:-$(command -v zig || true)}
  [[ -n $zig ]] || zig=$here/zig/zig
  [[ -x $zig ]] || die "Zig is not on PATH, in zig/ or named by ZIG"
  wanted=$(sed -n 's/^ZIG_VERSION *= *//p' "$here/makefile")
  [[ $("$zig" version) == "$wanted" ]] ||
    echo "note: this is Zig $("$zig" version); the manifest's rows were built with $wanted" >&2
}

fetched () {
  local url=$1 wanted=$2 file=$sources/${1##*/}
  mkdir -p "$sources"
  [[ -f $file ]] || curl -fsSL -o "$file" "$url" || die "cannot download $url"
  [[ $(sum "$file") == "$wanted" ]] || die "$file is not the archive the manifest names (SHA-256 differs)"
  echo "$file"
}

unpacked () {
  local file=$1 within=${2:-} into=$work/unpacked/${1##*/}
  if [[ ! -e $into/$within ]]; then
    mkdir -p "$into"
    case $file in
      *.zip)    unzip -q -o "$file" ${within:+"$within"} -d "$into" ;;
      *.tar.*)  tar -xf "$file" -C "$into" ${within:+"$within"} ;;
      *.dmg)    7z x -y -o"$into" "$file" ${within:+"$within"} > /dev/null ;;
      *)        die "no rule unpacks $file" ;;
    esac
  fi
  echo "$into${within:+/$within}"
}

verify () {
  local status=0 listed
  listed=$(unzip -Z1 "$archive" | grep -v '/$' | sort)
  while IFS=$'\t' read -r member _ _ _ _ _ _ wanted; do
    grep -qxF -- "$member" <<< "$listed" ||
      { echo "FAIL  $member is a row of the manifest and not in the archive"; status=1; continue; }
    [[ $(unzip -p "$archive" "$member" | sha256sum | cut -d' ' -f1) == "$wanted" ]] ||
      { echo "FAIL  $member is not the file the manifest states (SHA-256 differs)"; status=1; }
  done < <(rows)
  while IFS= read -r member; do
    rows | awk -F'\t' -v m="$member" '$1 == m { found = 1 } END { exit !found }' ||
      { echo "FAIL  $member is in the archive and the manifest has no row for it"; status=1; }
  done <<< "$listed"
  [[ $status -ne 0 ]] || echo "OK    bin-libraries.zip holds the $(rows | grep -c .) files the manifest states"
  return $status
}

fetch () {
  local file
  while IFS=$'\t' read -r member _ _ origin url wanted within sha; do
    [[ $url != - ]] || continue
    file=$(fetched "$url" "$wanted")
    [[ $origin == release ]] || continue
    [[ $(sum "$(unpacked "$file" "$within")") == "$sha" ]] ||
      die "$member is not $within of ${url##*/}"
    echo "OK    $member is $within of ${url##*/}"
  done < <(rows)
}

toolchain () {
  find_zig
  mkdir -p "$work/tools"
  for tool in ar ranlib rc; do
    printf '#!/bin/sh\nexec "%s" %s "$@"\n' "$zig" $tool > "$work/tools/zig-$tool"
    chmod +x "$work/tools/zig-$tool"
  done
  cat > "$work/tools/toolchain.cmake" <<CMAKE
set (CMAKE_SYSTEM_NAME Windows)
set (CMAKE_SYSTEM_PROCESSOR aarch64)
set (CMAKE_C_COMPILER "$zig" cc -target $triple)
set (CMAKE_CXX_COMPILER "$zig" c++ -target $triple)
set (CMAKE_AR "$work/tools/zig-ar")
set (CMAKE_RANLIB "$work/tools/zig-ranlib")
set (CMAKE_RC_COMPILER "$work/tools/zig-rc")
set (CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set (CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set (CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
CMAKE
  cat > "$work/tools/names.cmake" <<'CMAKE'
set (CMAKE_SHARED_LIBRARY_PREFIX "")
if (CMAKE_CURRENT_SOURCE_DIR STREQUAL CMAKE_SOURCE_DIR)
  cmake_language (DEFER CALL set_target_properties ${PRODUCT_TARGET} PROPERTIES OUTPUT_NAME ${PRODUCT_NAME})
endif ()
CMAKE
  export ZIG_GLOBAL_CACHE_DIR=${ZIG_GLOBAL_CACHE_DIR:-$work/zig-cache}
}

source_of () {
  local url wanted tree
  IFS=$'\t' read -r _ _ _ _ url wanted _ _ < <(rows | awk -F'\t' -v m="$folder/$1" '$1 == m')
  [[ -n ${url:-} ]] || die "the manifest has no row for $folder/$1"
  tree=$(unpacked "$(fetched "$url" "$wanted")")
  echo "$tree"/*
}

version_of () { rows | awk -F'\t' -v m="$folder/$1" '$1 == m { print $3 }'; }

made () {
  local name=$1 tree=$2 target=$3
  shift 3
  rm -rf "$work/build/$name"
  cmake -G Ninja -S "$tree" -B "$work/build/$name" -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_TOOLCHAIN_FILE="$work/tools/toolchain.cmake" \
        -DCMAKE_PROJECT_INCLUDE="$work/tools/names.cmake" \
        -DPRODUCT_TARGET="$target" -DPRODUCT_NAME="${name%.dll}" "$@" > "$work/$name.configure.log" 2>&1 ||
    die "cmake did not configure $name: see $work/$name.configure.log"
  cmake --build "$work/build/$name" > "$work/$name.build.log" 2>&1 ||
    die "$name did not build: see $work/$name.build.log"
  mkdir -p "$work/$folder"
  cp "$(find "$work/build/$name" -type f -name "$name" | head -1)" "$work/$folder/$name"
  printf '%s  %s\n' "$(sum "$work/$folder/$name")" "$folder/$name"
}

build () {
  local opus
  toolchain
  made zlib1.dll "$(source_of zlib1.dll)" zlib \
       -DZLIB_BUILD_TESTING=OFF -DZLIB_BUILD_STATIC=OFF -DZLIB_INSTALL=OFF
  opus=$(source_of opus.dll)
  echo "PACKAGE_VERSION=\"$(version_of opus.dll)\"" > "$opus/package_version"
  made opus.dll "$opus" opus \
       -DBUILD_SHARED_LIBS=ON -DOPUS_BUILD_PROGRAMS=OFF -DOPUS_BUILD_TESTING=OFF \
       -DOPUS_DISABLE_INTRINSICS=ON
  made soft_oal.dll "$(source_of soft_oal.dll)" OpenAL \
       -DLIBTYPE=SHARED -DALSOFT_UTILS=OFF -DALSOFT_EXAMPLES=OFF -DALSOFT_TESTS=OFF \
       -DALSOFT_INSTALL=OFF -DALSOFT_ENABLE_MODULES=OFF -DCMAKE_CXX_SCAN_FOR_MODULES=OFF \
       -DCMAKE_DLLTOOL=CMAKE_DLLTOOL-NOTFOUND
}

pack () {
  local file
  mkdir -p "$work/$folder"
  while IFS=$'\t' read -r member _ _ origin url wanted within sha; do
    [[ $member == "$folder"/* ]] || continue
    file=$work/$member
    [[ $origin != release ]] || cp "$(unpacked "$(fetched "$url" "$wanted")" "$within")" "$file"
    [[ -f $file ]] || die "$member is not built yet: run libraries.sh build"
    [[ $(sum "$file") == "$sha" ]] || die "$file is not the file the manifest states: correct its row"
    touch -d '2026-01-01 00:00:00 UTC' "$file"
  done < <(rows)
  (cd "$work" && zip -q -X "$archive" "$folder"/*.dll)
  verify
}

case ${1:-} in
  verify|fetch|build|pack) "$1" ;;
  *) sed -n '2,/^set -euo/p' "${BASH_SOURCE[0]}" | sed '$d; s/^#  \{0,1\}//'; exit 2 ;;
esac
