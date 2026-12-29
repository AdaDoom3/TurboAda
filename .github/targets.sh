#!/usr/bin/env bash
#  targets.sh reads release-targets.tsv, the one statement of what TurboAda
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

set -euo pipefail

table="$(dirname "$0")/../release-targets.tsv"
[[ -f $table ]] || { echo "error: release-targets.tsv not found beside .github" >&2; exit 1; }

rows() { awk -F'\t' -v kind="$1" '!/^#/ && $1 == kind' "$table"; }

case "${1:-}" in
  rows)
    rows "${2:?rows needs host or target}" ;;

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
      }' "$table" ;;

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
    echo "usage: targets.sh matrix | scenarios | cross-acats | notes | manual | rows KIND" >&2
    exit 2 ;;
esac
