#!/usr/bin/env bash
#  targets.sh holds the targets table, the one statement of what TurboAda
#  supports, for everything that needs it:
#
#    matrix       the build matrix of build.yml, as JSON: one entry a host
#                 row whose proof is not none
#    scenarios    the repro scenarios that prove target rows, one a line
#    cross-acats  the triples an ACATS chapter runs for under emulation
#    notes        the release notes' support matrix, as Markdown
#    manual       the table of systems and architectures the manual carries
#                 in F.9, as Markdown; the manual must hold every line of it
#    rows KIND    the rows of one kind (host or target), tab separated
#    table        the whole table, as it is written below

set -euo pipefail

table() { cat <<'TABLE'
# What TurboAda supports, one row a combination.
#
# kind     host: a package of the compiler, bin-<system>-<machine>.zip, which
#          the makefile builds (make package TARGET=<system> MACHINE=<machine>).
#          target: a system and architecture the compiler generates code for
#          (ta --target=<triple>).
# system   host: linux, freebsd, macos, windows.  target: the compiler's
#          system (linux, macos, freebsd, windows for MinGW, msvc, vxworks,
#          integrity, qnx, none for bare metal, wasi).
# machine  the makefile's MACHINE, or the compiler's architecture.
# triple   target: the triple the proof compiles for.  host: -.
# build    host: native (on its own runner) or zig (cross-built with Zig on
#          Linux).  target: what links a program -- host (the runner's own C
#          compiler), zig, gnu-cross (the GNU cross toolchain), vendor (the
#          system's own driver: wr-c++, Green Hills cc, qcc; a stand-in in
#          CI), lld, lld-link, none (code is generated, nothing links it).
# runner   host: the GitHub runner the package is built on.  target: -.
# proof    suites: every suite ran on the shipped binary.  proved: a host
#          package built on its own runner, whose proof ran there (the
#          compiler answered its version, built and ran a program on each
#          runtime, and a program loaded every library the package
#          carries).  emulated: a program compiled, linked and ran under
#          emulation.  linked: a program linked, and did not run, through
#          the system's own linker, the vendor's driver or a stand-in for
#          it.  built: built, not run (a host package built; a target's
#          module generated and read by LLVM).  none: no proof yet; a host
#          row with none is not built.
# by       the job or scenario that proves the row: job:package (build.yml's
#          package job), job:cross-acats (an ACATS chapter under emulation),
#          repro/NAME (a scenario the cross job runs by name, so that it
#          must run), suite:repro/NAME (a scenario that needs the system's
#          own runner and runs there with the repro suite), - (nothing).
#
# The commands below make the build matrix, the cross job's scenario list
# and the release notes' support matrix from it, and it is checked
# against the makefile, the compiler and the manual by
# repro/the_targets_table_names_what_the_compiler_builds_for.
kind	system	machine	triple	build	runner	proof	by
host	linux	x86_64	-	native	ubuntu-24.04	suites	job:package
host	linux	aarch64	-	native	ubuntu-24.04-arm	suites	job:package
host	linux	riscv64	-	zig	ubuntu-24.04	built	job:package
host	linux	powerpc64le	-	zig	ubuntu-24.04	built	job:package
host	linux	powerpc64	-	zig	ubuntu-24.04	built	job:package
host	linux	mips64	-	zig	ubuntu-24.04	built	job:package
host	linux	mips64el	-	zig	ubuntu-24.04	built	job:package
host	freebsd	x86_64	-	zig	ubuntu-24.04	built	job:package
host	freebsd	aarch64	-	zig	ubuntu-24.04	built	job:package
host	freebsd	riscv64	-	zig	ubuntu-24.04	built	job:package
host	freebsd	powerpc64le	-	zig	ubuntu-24.04	built	job:package
host	freebsd	powerpc64	-	zig	ubuntu-24.04	built	job:package
host	macos	universal	-	native	macos-15	suites	job:package
host	windows	x86_64	-	native	windows-2025	suites	job:package
host	windows	aarch64	-	native	windows-11-arm	proved	job:package
target	linux	x86_64	x86_64-linux-gnu	host	-	suites	job:package
target	linux	aarch64	aarch64-linux-gnu	host	-	suites	job:package
target	linux	i686	i686-linux-musl	zig	-	emulated	job:cross-acats
target	linux	armv7	armv7-linux-musleabihf	zig	-	emulated	repro/a_32_bit_linux_program_cross_compiles_and_runs
target	linux	riscv32	riscv32-linux-musl	zig	-	emulated	repro/a_32_bit_linux_program_cross_compiles_and_runs
target	linux	powerpc	powerpc-linux-musl	zig	-	emulated	repro/a_32_bit_linux_program_cross_compiles_and_runs
target	linux	mips	mips-linux-musl	zig	-	emulated	repro/a_32_bit_linux_program_cross_compiles_and_runs
target	linux	mipsel	mipsel-linux-musl	zig	-	emulated	repro/a_32_bit_linux_program_cross_compiles_and_runs
target	linux	riscv64	riscv64-linux-musl	zig	-	emulated	repro/a_riscv64_linux_program_cross_compiles_and_runs
target	linux	powerpc64	powerpc64-linux-musl	zig	-	emulated	repro/a_powerpc64_target_runs_what_this_host_compiles
target	linux	powerpc64le	powerpc64le-linux-musl	zig	-	emulated	repro/a_powerpc64_target_runs_what_this_host_compiles
target	linux	mips64	mips64-linux-musl	zig	-	emulated	repro/a_mips64_target_runs_what_this_host_compiles
target	linux	mips64el	mips64el-linux-musl	zig	-	emulated	repro/a_mips64_target_runs_what_this_host_compiles
target	linux	sparc64	sparc64-linux-gnu	gnu-cross	-	emulated	repro/a_sparc64_linux_program_runs_what_this_host_compiles
target	linux	m68k	m68k-linux-gnu	gnu-cross	-	emulated	repro/an_m68k_linux_program_cross_compiles_and_runs
target	macos	aarch64	aarch64-apple-darwin	host	-	suites	job:package
target	macos	x86_64	x86_64-apple-darwin	host	-	built	repro/the_targets_table_names_what_the_compiler_builds_for
target	freebsd	x86_64	x86_64-unknown-freebsd	zig	-	linked	repro/a_freebsd_program_reaches_its_kernel_through_the_c_library
target	freebsd	aarch64	aarch64-unknown-freebsd	zig	-	built	repro/the_targets_table_names_what_the_compiler_builds_for
target	freebsd	riscv64	riscv64-unknown-freebsd	zig	-	built	repro/the_targets_table_names_what_the_compiler_builds_for
target	freebsd	powerpc64	powerpc64-unknown-freebsd	zig	-	built	repro/the_targets_table_names_what_the_compiler_builds_for
target	freebsd	powerpc64le	powerpc64le-unknown-freebsd	zig	-	built	repro/the_targets_table_names_what_the_compiler_builds_for
target	windows	x86_64	x86_64-w64-windows-gnu	host	-	suites	job:package
target	windows	aarch64	aarch64-w64-windows-gnu	zig	-	linked	repro/a_windows_program_links_through_zig_and_starts_its_tasks
target	msvc	x86_64	x86_64-pc-windows-msvc	lld-link	-	linked	repro/an_msvc_program_links_from_any_host
target	msvc	aarch64	aarch64-pc-windows-msvc	lld-link	-	linked	repro/an_msvc_program_links_from_any_host
target	vxworks	x86_64	x86_64-wrs-vxworks	vendor	-	linked	repro/a_vxworks_program_links_through_the_sdk_driver
target	vxworks	aarch64	aarch64-wrs-vxworks	vendor	-	linked	repro/a_vxworks_program_links_through_the_sdk_driver
target	vxworks	powerpc64	powerpc64-wrs-vxworks	vendor	-	linked	repro/a_vxworks_program_links_through_the_sdk_driver
target	vxworks	i686	i686-wrs-vxworks	vendor	-	built	repro/the_targets_table_names_what_the_compiler_builds_for
target	vxworks	armv7	armv7-wrs-vxworks	vendor	-	built	repro/the_targets_table_names_what_the_compiler_builds_for
target	vxworks	powerpc	powerpc-wrs-vxworks	vendor	-	built	repro/the_targets_table_names_what_the_compiler_builds_for
target	vxworks	riscv64	riscv64-wrs-vxworks	vendor	-	built	repro/the_targets_table_names_what_the_compiler_builds_for
target	integrity	aarch64	aarch64-integrity	vendor	-	linked	repro/an_integrity_program_calls_its_kernel_and_links_through_green_hills
target	integrity	powerpc64	powerpc64-integrity	vendor	-	linked	repro/an_integrity_program_calls_its_kernel_and_links_through_green_hills
target	qnx	x86_64	x86_64-pc-nto-qnx710	vendor	-	linked	repro/a_qnx_program_links_through_the_sdp_driver
target	qnx	aarch64	aarch64-unknown-nto-qnx710	vendor	-	linked	repro/a_qnx_program_links_through_the_sdp_driver
target	none	x86_64	x86_64-none-elf	lld	-	emulated	repro/a_bare_metal_program_calls_no_system_and_links_into_its_image
target	none	aarch64	aarch64-none-elf	lld	-	emulated	repro/a_bare_metal_program_calls_no_system_and_links_into_its_image
target	none	riscv64	riscv64-unknown-elf	lld	-	emulated	repro/a_bare_metal_program_calls_no_system_and_links_into_its_image
target	none	i686	i686-none-elf	lld	-	built	repro/the_targets_table_names_what_the_compiler_builds_for
target	none	armv7	armv7-none-elf	lld	-	built	repro/the_targets_table_names_what_the_compiler_builds_for
target	none	riscv32	riscv32-none-elf	lld	-	built	repro/the_targets_table_names_what_the_compiler_builds_for
target	none	powerpc64	powerpc64-none-elf	lld	-	built	repro/the_targets_table_names_what_the_compiler_builds_for
target	none	powerpc64le	powerpc64le-none-elf	lld	-	built	repro/the_targets_table_names_what_the_compiler_builds_for
target	none	powerpc	powerpc-none-elf	lld	-	built	repro/the_targets_table_names_what_the_compiler_builds_for
target	none	mips64	mips64-none-elf	lld	-	built	repro/the_targets_table_names_what_the_compiler_builds_for
target	none	mips64el	mips64el-none-elf	lld	-	built	repro/the_targets_table_names_what_the_compiler_builds_for
target	none	mips	mips-none-elf	lld	-	built	repro/the_targets_table_names_what_the_compiler_builds_for
target	none	mipsel	mipsel-none-elf	lld	-	built	repro/the_targets_table_names_what_the_compiler_builds_for
target	none	sparc64	sparc64-none-elf	lld	-	built	repro/the_targets_table_names_what_the_compiler_builds_for
target	none	m68k	m68k-none-elf	lld	-	built	repro/the_targets_table_names_what_the_compiler_builds_for
target	wasi	wasm32	wasm32-wasi	zig	-	emulated	repro/a_webassembly_program_runs_under_wasi
target	wasi	wasm64	wasm64-wasi	none	-	built	repro/the_targets_table_names_what_the_compiler_builds_for
TABLE
}

rows() { table | awk -F'\t' -v kind="$1" '!/^#/ && $1 == kind'; }

case "${1:-}" in
  rows)
    rows "${2:?rows needs host or target}" ;;

  table)
    table ;;

  matrix)
    rows host | awk -F'\t' '
      function platform(runner) {
        return runner ~ /^macos/ ? "macos" : runner ~ /^windows/ ? "windows" : "linux"
      }
      function recipe(host, target, machine) {
        if (host == "macos")   return "osascript make.applescript quiet package"
        if (host == "windows") return "make.bat package " target " " machine
        return "make package TARGET=" target " MACHINE=" machine
      }
      $7 == "none" { next }
      {
        package = $2 "-" $3; host = platform($6)
        printf "%s{\"package\":\"%s\",\"runner\":\"%s\",\"host\":\"%s\",\"command\":\"%s\"", \
               (count++ ? "," : "{\"include\":["), package, $6, host, recipe(host, $2, $3)
        printf ",\"machine\":\"%s\",\"zig\":%s,\"suite\":%s,\"proof\":\"%s\"", \
               $3, ($5 == "zig" ? "true" : "false"), ($7 == "suites" ? "true" : "false"), $7
        if (package == "linux-x86_64") printf ",\"vsix\":\"builds/bin-%s/turboada.vsix\"", package
        printf "}"
      }
      END { if (!count) exit 1; print "]}" }' ;;

  scenarios)
    rows target | awk -F'\t' '$8 ~ /^repro\// && !seen[$8]++ { print $8 }' ;;

  cross-acats)
    rows target | awk -F'\t' '$8 == "job:cross-acats" { print $4 }' ;;

  notes)
    awk -F'\t' '
      function proved(kind, proof, by,    text) {
        text = proof == "suites"   ? "every suite ran on the shipped binary" \
             : proof == "proved"   ? "built on its own runner, where it built and ran programs and loaded each library" \
             : proof == "emulated" ? "a program compiled, linked and ran under emulation" \
             : proof == "linked"   ? "a program linked, through the system linker, the vendor driver or a stand-in" \
             : proof == "built"    ? (kind == "host" ? "built, not run" \
                                                     : "code generated and read by LLVM, not linked") \
             :                       "no proof yet"
        sub(/^suite:/, "", by)
        return by ~ /^repro\// ? text " (`" by "`)" : text
      }
      function name(s) {
        return s == "linux" ? "Linux" : s == "macos" ? "macOS" \
             : s == "freebsd" ? "FreeBSD" : s == "windows" ? "Windows (MinGW)" \
             : s == "msvc" ? "Windows (MSVC)" : s == "vxworks" ? "VxWorks" \
             : s == "integrity" ? "INTEGRITY" : s == "qnx" ? "QNX Neutrino" \
             : s == "none" ? "bare metal" : s == "wasi" ? "WASI" : s
      }
      /^#/ || $1 == "kind" { next }
      $1 == "host" {
        if (!hosts++) print "### Downloads\n\n| Download | Runs on | Built | Proved by |\n| --- | --- | --- | --- |"
        if ($7 == "none") {
          missing = missing "- " ($2 == "windows" ? "Windows" : name($2)) " on " $3 ": not built yet.\n"
          next
        }
        printf "| `bin-%s-%s.zip` | %s on %s | %s on `%s` | %s |\n", $2, $3, \
               ($2 == "windows" ? "Windows" : name($2)), \
               ($3 == "universal" ? "Apple silicon and Intel" : $3), \
               ($5 == "zig" ? "cross-built with Zig" : "natively"), $6, proved($1, $7, $8)
      }
      $1 == "target" {
        if (!targets++) {
          if (missing != "") printf "\n%s", missing
          print "\n### Code generation targets (`ta --target=TRIPLE`)\n"
          print "| System | Architecture | Triple | Links through | Proved by |\n| --- | --- | --- | --- | --- |"
        }
        printf "| %s | %s | `%s` | %s | %s |\n", name($2), $3, $4, $5, proved($1, $7, $8)
      }' <(table) ;;

  manual)
    rows target | awk -F'\t' '
      !($2 in machines) { order[++count] = $2 }
      { machines[$2] = machines[$2] ($2 in listed ? ", " : "") $3; listed[$2] }
      END {
        print "| System | `--target` system | Architectures |\n| --- | --- | --- |"
        for (i = 1; i <= count; i++) {
          s = order[i]
          title = s == "linux" ? "Linux" : s == "macos" ? "macOS" : s == "freebsd" ? "FreeBSD" \
                : s == "windows" ? "Windows (MinGW)" : s == "msvc" ? "Windows (MSVC)" \
                : s == "vxworks" ? "VxWorks" : s == "integrity" ? "INTEGRITY" \
                : s == "qnx" ? "QNX Neutrino" : s == "none" ? "bare metal" : s == "wasi" ? "WASI" : s
          word = s == "macos" ? "darwin" : s == "qnx" ? "nto" : s
          printf "| %s | `%s` | %s |\n", title, word, machines[s]
        }
      }' ;;

  *)
    echo "usage: targets.sh matrix | scenarios | cross-acats | notes | manual | rows KIND | table" >&2
    exit 2 ;;
esac
