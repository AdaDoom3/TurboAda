#!/usr/bin/env bash
[ "${BASH_SOURCE[0]}" != "$0" ] || set -euo pipefail

SELF=${0##*/}
HERE=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
TA_ROOT=$HERE
TA_LIB=$HERE/$(basename -- "${BASH_SOURCE[0]}")

case $(uname -s 2>/dev/null) in
    Darwin)               TA_HOST=macos ;;
    MINGW*|MSYS*|CYGWIN*) TA_HOST=windows; export MSYS=winsymlinks:nativestrict ;;
    *)                    TA_HOST=linux ;;
esac

TA_TOOLS=${TURBOADA_TOOLS:-$TA_ROOT/tools/bin}
case ":$PATH:" in
    *":$TA_TOOLS:"*) ;;
    *) [ ! -d "$TA_TOOLS" ] || { PATH=$TA_TOOLS:$PATH; export PATH; } ;;
esac

TA_TIMEOUT_DEFAULTS='acats       30   30   410
extensions  30   30   600
project    120   60   600
bonus      120   60   600
repro      120  300  2400
fuzz        60   20   600
debug       30   30  1800
gameplay   600  300  1500
acats42    120   60   900'

TA_CRASH='internal error|^internal:|\.ll:[0-9]+:[0-9]+: error:|LLVM ERROR|PLEASE submit|Segmentation fault|Assertion failed|core dumped'
TA_SHELL_NOISE='^[^ ]*: line [0-9]+: *[0-9]+ (Segmentation fault|Aborted|Killed|Bus error|Illegal instruction|Floating point exception|Terminated|Trace/breakpoint trap)'

TA_VERDICTS='pass fail open not-applicable unavailable pending'

TA_CROSS_TARGETS='i686-linux-musl            qemu-i386       zig
armv7-linux-musleabihf     qemu-arm        zig
arm-linux-musleabi         qemu-arm        zig
riscv32-linux-musl         qemu-riscv32    zig
mips-linux-musl            qemu-mips       zig
mipsel-linux-musl          qemu-mipsel     zig
mips64-linux-muslabin32    qemu-mipsn32    zig
mips64el-linux-muslabin32  qemu-mipsn32el  zig
powerpc-linux-musl         qemu-ppc        zig
m68k-linux-gnu             qemu-m68k       m68k-linux-gnu-gcc
aarch64-linux-musl         qemu-aarch64    zig
riscv64-linux-musl         qemu-riscv64    zig
mips64-linux-musl          qemu-mips64     zig
mips64el-linux-musl        qemu-mips64el   zig
powerpc64-linux-musl       qemu-ppc64      zig
powerpc64le-linux-musl     qemu-ppc64le    zig
sparc64-linux-gnu          qemu-sparc64    sparc64-linux-gnu-gcc'

TA_TARGET_FLAG=${TA_TARGET_FLAG:-}
TA_EMULATOR=${TA_EMULATOR:-}

usage(){ cat <<TEXT
Usage: $SELF [COMMAND] [SELECTOR...] [-j N] [--accept] [--only L] [--skip L]
          [--target TRIPLE]

Test and measure the TurboAda compiler.  Every suite runs through one
engine: each test is an item in one pool of workers, every verdict is a
row of results.tsv, and one table reports them.  With no arguments, runs
every test.

Commands:
  run [SELECTOR...]   run the selected tests and print a report (the default)
  q [SELECTOR...]     a quick run of one ACATS group (default: c32)
  check [SELECTOR...] run, then diff against the baseline; exit 1 on a
                      regression: a test the baseline passed that no longer
                      does, or a test the baseline does not know that fails
  bless [SELECTOR...] run, then record the results in the baseline
  ci [SELECTOR...]    run the selected tests for the .github integrator
                      (default: every suite), print the first failures' logs,
                      write summary.md into the step summary when GitHub
                      Actions asks; exit 1 on a failure in any suite but
                      debug, on an ACATS 1.11 test with any verdict but
                      pass, on a suite that reported nothing, on a
                      SUITE/NAME selector that reaches no test, or on a
                      test one reached that did not run (not-applicable,
                      unavailable, pending): what is asked for by name
                      must run.  --only/--skip narrow it further
  list [SELECTOR...]  list the tests the selectors expand to, as SUITE/NAME
  unpack              unpack tests.zip, which holds both ACATS corpora and the
                      suites extensions, project, bonus, debug, repro and fuzz;
                      every command that runs tests does this first
  pack                write tests.zip from those directories as they stand; a
                      test added or changed is in the archive only after this
  acats [PREFIX]      run the conformance suite, or the tests whose file
                      name starts with PREFIX
  extensions [NAME]   run the extension tests (extensions/)
  project [CASE]      run the project-file cases (project/), such as gpr,
                      gpj/t07-macro or build
  bonus [FEATURE]     run the acats-bonus suite, or one feature's directory
  debug [SESSION]     run the debugging sessions (debug/run.sh --list names
                      them); a failure here reports but never gates ci
  repro [NAME]        run the reproducers, or one; a support file's name
                      runs the program it supports
  fuzz [CELL]         run the fuzz corpus, or one cell's directory
  acats42 [PREFIX]    run ACATS 4.2A under -ada22, or the tests whose name
                      starts with PREFIX; the corpus rides in tests.zip
                      (TA_ACATS42 or --acats42 DIR names another)
  machine [PREFIX]    run the machine-dependent tests of ACATS 4.2A
                      (acats42-machine-dependent/, from tests.zip): the ones
                      whose verdict is a property of the machine, kept apart
                      from acats42 and run only when named
  foreign [PREFIX]    run the tests of ACATS 4.2A that have a Fortran or COBOL
                      part (acats42-other-compilers/, from tests.zip); one
                      whose compiler is not on this host is not run and says
                      so; run only when named
  gameplay [TIER] [NAME]
                      run the gameplay suite (gameplay/): its movement and
                      fuzz tiers and its scripted scenarios, or one TIER --
                      movement, fuzz, fun, behaviour, bench, audit,
                      survival or scenarios -- or one map, case, bench or
                      scenario of it; the rest run only when named
  bench [MODE]        measure rather than test; see Benchmark modes below
  help                display this help and exit

The suite commands exit 1 when a test in the run fails; run never does.
NAME, CASE, FEATURE, SESSION and CELL are a test's name, a directory of
them, or a shell pattern matching either.

Selectors:
  all                 every test of every suite (default)
  a, b, c, d, e, l    one ACATS class
  PREFIX              ACATS tests whose file name starts with PREFIX (c45)
  SUITE               one suite: acats acats42 extensions project bonus debug
                      repro fuzz gameplay
  SUITE/NAME          what the suite command above would take as its argument

Options:
  -j N                run N tests at a time (default: the processor count)
  --accept            rewrite the expected output of the project cases and
                      of the debug programs from this run; read the diff
                      before committing it
  --only L            run only these suites (comma or space separated); a
                      suite outside the list yields no tests even if named
  --skip L            run every suite but these (comma or space separated);
                      TA_ONLY and TA_SKIP set the same from the environment
  --target TRIPLE     build every test for TRIPLE and run it under that
                      target's emulator; see Cross targets below (TA_TARGET
                      sets the same from the environment)
  --acats42 DIR       an ACATS 4.2A corpus to run in place of tests.zip's,
                      its chapters and SUPPORT, or a directory holding it
                      as acats42/ (TA_ACATS42 sets the same)

The suites and what each test must do:
  acats       ACATS 1.11 (tests.zip, unpacked to acats/ and refreshed
              whenever tests.zip changes), judged by class as the ACVC
              defines them: B tests must be rejected with an error near
              every marked line (a note or a warning answers none; where
              the error of a marked line stands at another line of the
              same construct, testing/acats-errlines/FILE.errlines names
              the marked line and that line), C tests must print PASSED,
              L tests must not link.
  extensions  extensions/NAME.ada builds, runs, prints PASSED and no FAILED.
              Headers: -- LINK: unit.ada (compiled first, linked in; the
              unit is support, not a test), -- SYMBOL: s / -- SYMBOL-NOT: s
              (nm must find, or must not find, s in the program),
              -- ARGS: words (the command line, shell-quoted).
  project     project/gpr/gNN-*.gpr, project/gpj/tNN-*.gpj: \`ta -P CASE -n
              [CASE.args]' run in the case's directory; stdout, stderr and
              \`exit N' must equal CASE.expected.  project/build/bNN-*.gp[rj]:
              \`ta -P CASE' in a scratch copy with CC and CXX unset, then the
              program it linked; \`build exit N', the program's output and
              \`exit N' join the comparison.  A CASE.known file marks an
              expected failure, reported as open with its first line as the
              reason; a .known case that passes fails, so the marker goes.
  bonus       acats-bonus/FEATURE/NAME.ada, ACATS 4.2 tests for the post-83
              features.  A b-test is graded as ACATS 4.2's own tools grade
              it, on line numbers: a tag (\`-- ERROR:', \`-- POSSIBLE
              ERROR: [SET]', \`-- OPTIONAL ERROR:', \`-- OK', \`-- N/A =>
              ERROR.', \`-- ANX-C RQMT') opens a comment, or a comment
              inside one after code; its range is its line, moved by a
              {sl:sp;el:ep} indicator after it, or the whole unit (or
              file) when it is the unit's sole tag.  Every ERROR tag needs
              an error of its own in its range and every set one at a
              line of its own; an error in an N/A or ANX-C range makes the
              test not applicable; NAME.errlines may name, per marked
              line, the lines whose errors stand for it.  An error at an
              OK line, or one no tag expects, fails the test.  Any other
              test must print PASSED and no FAILED.
              NAME.ir lists \`present TEXT' and \`absent TEXT' lines the
              program's IR must and must not hold.
  debug       debug/run.sh, one session per program: -g, DWARF, gdb, lldb,
              DAP and REPL cases; a feature not merged yet is pending.
  repro       repro/NAME.ada, the program each fix was landed with, run in
              its own empty directory, and repro/DIR/run.sh, a scripted
              scenario whose exit code is its verdict: 0 pass, 77
              unavailable (the host lacks a tool it needs), 78
              not-applicable (it does not apply to this machine), any
              other a failure.  A file another
              file names in a WITH: header is support, not a test.  A
              program states what it expects in \`-- KEY: value' lines at
              the top of the file, before its first line of Ada; with none
              it must compile, link, run to exit 0, and print no line that
              begins with FAIL or WRONG or ends with WRONG.  Otherwise:
                -- FLAGS: -ada83           extra compiler flags
                -- WITH: a.ada b.ll        files copied beside it and compiled with it
                -- HOSTS: linux macos      hosts the test can judge; elsewhere not-applicable
                -- EXPECT: error TEXT      compilation must fail, with TEXT in an error line
                -- EXPECT: errors N        compilation must fail with exactly N error lines
                -- EXPECT: note TEXT       TEXT must appear in a note line
                -- EXPECT: warning TEXT    TEXT must appear in a warning line
                -- EXPECT: no-warning      compilation must produce no warning at all
                -- EXPECT: raise NAME      the run must end in \`Unhandled exception: NAME'
                -- EXPECT: print TEXT      some line of the output must be exactly TEXT
              EXPECT lines may repeat.  note and errors are checked with
              error; warning, no-warning and print combine with the
              others; error or errors stops before running; raise
              replaces the exit-0 rule.
  fuzz        fuzz/CELL/NAME.ada, the feature-matrix corpus.  The first
              line says \`-- CLASS: A|B|C' (else the name's first letter):
              A and C must build, run, print PASSED and no FAILED; B is
              judged as a bonus b-test is.  What ships is what passes.
  acats42     ACATS 4.2A (tests.zip, unpacked to acats42/ and refreshed
              whenever tests.zip changes), CHAPTER/NAME, every test's
              files compiled with
              -ada22 beside the support units of acats42-support/ (ImpDef
              and Report as TurboAda tailors them) and the foundations its
              units name (\`\$MACRO's of a .tst file expanded), in the
              order of their names; a test whose files compile a unit
              again is built as a library, file by file, when one
              compilation refuses it, and a test that reads a file
              another test writes (it names the writer in its
              LEGAL_FILE_NAME call) runs after the writer.  B
              tests compile file by file and are judged as a bonus b-test
              is, over every file; L tests must be refused by the compile,
              the binder, the link or the run; A tests must run to exit
              0; E tests pass on PASSED or TENTATIVELY PASSED, or on a
              rejection they document; CZ tests by their output against
              the sample Annex C of the user's guide prints for them (on
              their final result line when the guide is not there); C
              and D tests as a bonus test, and NOT-APPLICABLE
              makes it not-applicable, as does a rejection only at \`N/A => ERROR'
              or \`ANX-C RQMT' lines or at a pragma naming convention
              Fortran or COBOL; a Fortran or COBOL part is compiled with
              gfortran or cobc (TA_FORTRAN and TA_COBOL name others) and
              the test is unavailable only where the host has neither; a
              rejection only at \`OPTIONAL ERROR' lines passes.
              acats42-support/run-environment names the tests that are
              run in a bounded machine, and the bound.  An
              Annex E test whose program is more than one partition has
              a line in acats42-support/partitions, its partitions as
              \`ta --partition NAME=MAIN[:UNIT,...]' takes them: they are
              built by one compile, started in that order in a meeting
              place of the test's own, and the test passes when every
              partition that has a main subprogram prints PASSED (where
              they pass tentatively, the numbers CXE1001 leaves to be
              compared by hand must differ); the partitions of LXE3001
              and LXE3002 are created one file at a time, and those
              tests pass when the second creation is refused or when
              Program_Error ends a partition's elaboration and no
              partition fails.  The tests of a Specialized Needs Annex
              the implementation does not claim
              (ACATS42_UNCLAIMED_ANNEXES, by letter: an ?XE test is Annex
              E's, which is claimed on every host but Windows) are not
              applicable, as the user's guide grades them (4.1.2).
  gameplay    the example game, Turbo Engine, driven headless through its
              \`--simulate BATCH --out DIR' mode (swarm/apis-2026-10/
              SIMULATION.md is the contract) by ./craft test, which
              writes every verdict.  One item is one game process, which
              loads its map once for all its rows.  Tiers:
                movement/MAP   the cases of gameplay/movement/cases.tsv on a
                               test map of gameplay/maps/, each measure
                               within its tolerance of the oracle in craft or
                               of the contract; determinism (byte-identical
                               reruns) and prediction (client against server)
                fuzz/MAP       fuzzing and exploring bots from every spawn of
                               a map under turboada-example-game-assets/maps/:
                               invariant violations, stuck players, pickups
                               no explorer touched, tick-time spikes, speed
                               against real time, determinism across processes
                fun/MAP/MODE   seeded bot matches, each metric of
                               gameplay/fun.tsv against its band (on demand)
                behaviour/MAP  deathmatches and duels at every difficulty:
                               how naturally the bots aim and move and how
                               often a person-like bot beats each difficulty,
                               against gameplay/behaviour.tsv (on demand)
                bench/BENCH    craft bench, one bench an item: recoil against
                               the reference kick table, sprint, smooth (a client
                               walk: camera jerk, pops, frame time and pacing),
                               rest, anim, speed, look and art (the remix
                               gates), each metric against gameplay/bench.tsv
                               (on demand)
                audit/claims   craft audit, the over-promise audit, a row a
                               claim (on demand)
                survival/nights  gameplay/night-shift.tsv's Night Shift runs:
                               a clean end, the ledger adding up, the grade,
                               the wave reached, the first death, recruit
                               against veteran (on demand)
                scenarios/NAME gameplay/scenarios/NAME/run.sh, a scripted
                               scenario that builds the game itself and
                               plays it (a build and a deterministic match,
                               the console and the menus walked, serving
                               across a NAT router); its exit code is its
                               verdict, 77 unavailable
                scenarios/night_shift  the first wave against a player
                               standing at the start, and its replay
                               (on demand)
              Each tier's tables and verdicts land in test_results/RUN/
              gameplay/TIER/ with report.html: heatmaps,
              distributions, and a reproduction command and replay for every
              failure.  The game is GAME, else bin-<platform>/te1, built
              from turboada-example-game.ada when that is newer; a game
              that does not answer --simulate makes every row unavailable, and
              one that does not build makes every row a failure (the
              scripted scenarios build their own, and their logs land in
              test_results/RUN/logs/gameplay/scenarios/).

Every judge fails a compile that crashes (a signal, a timeout, an internal
error, an LLVM error) whatever else it printed.

A verdict, the third field of results.tsv, is one of six words:
  pass            the test did what it must
  fail            it did not; a test that never ran because its compile
                  failed or crashed is a fail, never anything milder
  open            it fails and is listed as known: an ACATS 4.2A test in
                  acats42-support/open-tests, a project case with a .known
                  file.  It does not gate ci; a listed test that passes is
                  a fail until its line is struck
  not-applicable  the test says it does not apply to this implementation
                  or machine
  unavailable     the host lacks a tool or a corpus the test needs
  pending         it waits for a feature that is not built yet
A failure's detail, the fourth field, opens with its cause -- compiler
crashed (SIGSEGV), timeout after N s, rejected: <first error>, link
failed, accepted, error missed at line N, unexpected error, diagnostics
differ, program crashed (SIG...), run failed: exit N, reported FAILED, no
verdict, output differs, harness -- and the FAILURES section groups by it,
one line a test with its log beside it.

Every run writes one summary, summary.tsv, and renders it three ways: on
the terminal (plain ASCII with no colour when the output is not a
terminal, or with PLAIN=1), as test_summary.txt, and as summary.md, which
ci puts into the GitHub step summary and a release carries as its
conformance report.  It opens with the run's facts -- the commit when the
directory is a git checkout, the compiler's version, its build
configuration and path, the host, the corpora, the workers -- counts
every suite by verdict (ACATS 1.11 and ACATS 4.2A by class as well), and
closes with SINCE THE LAST RUN: the tests newly failing and newly passing
against the latest earlier run of the same selection in test_results/.
check compares with the baseline file instead.

Cross targets, reached as --target TRIPLE or TA_TARGET=TRIPLE, as in
\`$SELF --target i686-linux-musl acats c3':
Every test the engine builds itself -- ACATS, extensions, bonus, fuzz and
the repro programs -- is compiled with --target=TRIPLE, linked through the
route the compiler takes for that target, run under the target's
emulator and judged exactly as natively; a B test is only compiled.  A
scripted test (a repro scenario, a debug session, a project case,
gameplay) drives its own tools on the host and is not-applicable.  Before
any test, the run builds and runs a probe program for the target, and
stops with one line when the emulator or the link tool is missing or the
probe does not run.  The results land in test_results/TRIPLE-ID/, and
check and bless use test.TRIPLE.baseline.  The targets, their emulators
and the tools they link through:
$(printf '%s\n' "$TA_CROSS_TARGETS" | awk '{ printf "  %-27s %-15s %s\n", $1, $2, $3 }')

A scenario script (repro/DIR/run.sh, or gameplay/scenarios/DIR/run.sh
with one more ../) starts

    set -euo pipefail
    . "\$(dirname -- "\${BASH_SOURCE[0]}")/../../testing/lib.sh"
    scenario

and then has HERE (its directory), ADA83 (the compiler, absolute), WORK
(an empty directory removed on exit) and \`timed compile|run|SECONDS CMD',
which caps CMD at the suite's limit or at SECONDS.  A script that does not
source the library still gets ADA83 and TMPDIR from the harness.  One whose
partitions must reach each other starts \`scenario partitions', and is not
applicable on a host where the partitions of a program have nowhere to
meet (Windows).  One that builds for a processor the host's LLVM may not
generate code for calls \`generates_code_or_unavailable LOG' on the log of
a build that failed, and is unavailable when that is why.  A shell script
that stands in for a tool the compiler starts by name is made with
\`stand_in SCRIPT': on Windows, where a program is an .exe, it gets one
beside it that hands its arguments to the script.  \`stand_in_linker SCRIPT LD' writes
one that records its arguments in link.log and links its objects into its
output with LD -r, naming the emulation its first object is for: an ld.lld
built for Windows links for Windows unless told.

Benchmark modes, reached as \`$SELF bench MODE'.  The programs are embedded
in this script; bench/README.md describes the harness.
  counts              what repeats on any machine, a shared CI runner
                      included: instructions executed by the compiler's
                      front end and by each program (Cachegrind, so it needs
                      valgrind), the program's text section in bytes, and
                      peak memory; a delta table against bench/baseline.tsv,
                      and exit 1 when an instruction count of a program
                      without tasks rose more than THRESHOLD percent
  bless               counts, written to bench/baseline.tsv (with ONLY, the
                      named programs' rows alone are replaced)
  stages              where compile time goes: the compiler's own phase
                      times from one run (TURBOADA_PHASE_TIMES), so the
                      shares sum to 100%
  parser              front end against input size, to expose non-linear cost
  stress              one large input of each shape that once cost too much:
                      overloads, literals, formals, declarations, dependences
  corpus              throughput over the conformance suite, slowest inputs named
  compare REFERENCE   this compiler against another build of it, with deltas
  profile             the functions in turboada.c that compiling spends time in
  codegen             run time of the generated code, against GNAT where present
  overhead            time of one operation of each language structure, and
                      what objects, allocations, raises and tasks occupy,
                      against GNAT where present
  memory              peak memory of the compiler and of what it produces
  all                 every mode but compare, profile and bless (the default)

counts and bless measure nothing by the clock.  Every other mode but
memory and profile times by the wall clock and wants a quiet machine: it
refuses to start above LOAD_MAX unless FORCE=1.

To compare two builds, keep the old binary and name it:

  cp bin-*/ta /tmp/before && make && ./$SELF bench compare /tmp/before

Environment:
  MALLOC_MMAP_THRESHOLD_, MALLOC_TRIM_THRESHOLD_
                     set to one megabyte unless given, so that the C library
                     hands a large freed block back at once on every host
                     and a test that measures memory measures the program
  ADA83              compiler to test (default: bin-<platform>/ta, rebuilt
                     with make when it is missing or older than turboada.c or turboada.h)
  OPT                the flag ACATS tests link with (default: -O2); under
                     bench, the level alone (default: 2)
  JOBS, NPROC        parallel workers (default: the processor count)
  COMPILE_TIMEOUT    per-compile cap in seconds, for every suite
  TEST_TIMEOUT       per-run cap in seconds, for every suite
  LINK_TIMEOUT       ACATS per-test link cap in seconds (default: 20)
  WORKER_TIMEOUT     last-resort cap around one ACATS test
  SCENARIO_TIMEOUT   cap around one scripted test (a scenario, a debug session)
  STARTUP_TIMEOUT    compiler version-query cap in seconds (default: 30)
  BUILD_TIMEOUT      compiler rebuild cap in seconds (default: 300)
  KILL_GRACE         seconds after TERM before a cap sends KILL (default: 5)
  BASELINE           baseline path (default: test.baseline; an older
                     acats.baseline is read when it is absent)
  KEEP_WORK          set to 1 to keep every test's working directory
  TURBOADA_TOOLS     a directory of extra tools put on PATH when present
                     (default: tools/bin beside this script): llvm-dwarfdump,
                     ffmpeg, a decoder library, whatever the host lacks
  TAP                set to 1 to also write a TAP stream
  CI_MAX_FAILURES    failures whose logs ci prints (default: all)
  NO_ANIMATE         set to 1 to draw no progress indicators
  NO_COLOUR          set to 1 to draw no colour
  PLAIN              set to 1 for plain ASCII on a terminal too

Gameplay environment (craft test documents each):
  GAME               the game's command (default: bin-<platform>/te1)
  GAMEPLAY_MAPS      the maps directory (default: turboada-example-game-assets/maps)
  GAMEPLAY_FUZZ_SEEDS, GAMEPLAY_FUZZ_SECONDS, GAMEPLAY_FUZZ_BOTS
                     seeds per map (3), game seconds per run (60), bots per run (8)
  GAMEPLAY_FUN_MATCHES, GAMEPLAY_FUN_SECONDS
                     matches per map and mode (24), seconds each (0: the mode's limit)
  GAMEPLAY_SAMPLE_HZ samples a second (8; the movement tier takes all 64)
  GAMEPLAY_SPIKE_US  a tick slower than this is a spike (15625, one tick of real time)
  GAMEPLAY_MIN_SPEEDUP  median times real time a fuzz run must reach (100)

The caps per suite, in seconds; COMPILE_TIMEOUT, TEST_TIMEOUT and
SCENARIO_TIMEOUT replace a column for every suite:
$(printf '%s\n' "suite compile run item" "$TA_TIMEOUT_DEFAULTS" | awk '{ printf "  %-12s %7s %5s %6s\n", $1, $2, $3, $4 }')
(item caps a scripted test, a repro or gameplay scenario or a debug
session, and an ACATS test, whose cap is computed from its compile, link
and run caps.)

Benchmark environment:
  REPEATS            timed repetitions after warmup (default: 7)
  WARMUP             untimed runs before measuring (default: 1)
  CORPUS             files to take from the conformance suite (default: 300)
  ONLY               run only the named programs, space separated
  NO_GNAT            set to 1 to skip GNAT
  SLOWEST            slowest benchmark inputs to name (default: 12)
  THRESHOLD          percent an instruction count may rise above the
                     baseline before counts exits 1 (default: 3)

codegen mode only, where the two compilers are compared directly:
  CODEGEN_REPEATS    timed repetitions of each pair (default: 25)
  CODEGEN_WARMUP     untimed runs of each binary first (default: 3)
  SUITES             whole passes of the suite, to show the ratios hold (default: 2)
  BENCH_CPU          core to pin both binaries to (default: the last one)
  BENCH_CPUS_TASK    cores for the programs with tasks (default: the last two)
  RT                 set to 1 to run at SCHED_FIFO priority 50 as well
  FLOOR              seconds below which a MAD is treated as timer noise (default: 0.002)
  LOAD_MAX           one-minute load average above which the run refuses (default: 2.0)
  FORCE              set to 1 to measure anyway on a busy machine
  TSV_DIR            directory to write suite<N>.tsv into, one row per program
  NO_PIN             set to 1 to measure without taskset, nice or chrt

Each run writes test_results/ID/, where ID is unique to the run, so
concurrent runs do not overwrite one another: results.tsv (suite, name,
verdict, detail), summary.tsv, test_summary.txt, summary.md, results.tap
when TAP=1, logs/ (every
ACATS test's logs, and the logs of every other test that failed) and
acats/ (what the ACATS tests built).
TEXT
}

now_ms(){
    local stamp=${EPOCHREALTIME:-}
    stamp=${stamp/[.,]/}
    if [[ $stamp =~ ^[0-9]{7,}$ ]]; then printf '%s' "${stamp:0:${#stamp}-3}"; return; fi
    stamp=$(date +%s%3N 2>/dev/null)
    [[ $stamp =~ ^[0-9]+$ ]] || stamp=$(( $(date +%s) * 1000 ))
    printf '%s' "$stamp"
}

abspath(){
    case $1 in
        /*|?:[/\\]*) printf '%s\n' "$1" ;;
        *)           printf '%s/%s\n' "$(cd -- "$(dirname -- "$1")" && pwd)" "$(basename -- "$1")" ;;
    esac
}

find_timeout(){
    local candidate found
    for candidate in ${TIMEOUT:+"$TIMEOUT"} timeout gtimeout /usr/bin/timeout; do
        found=$(command -v "$candidate" 2>/dev/null) || continue
        "$found" -k 1 1 true >/dev/null 2>&1 && { printf '%s' "$found"; return 0; }
    done
    return 1
}


host_tool_dirs(){
    local d
    for d in "${LLVM_PATH:-}" "${LLVM_HOME:-}"; do
        [ -n "$d" ] || continue
        printf '%s\n' "$d/bin" "$d"
    done
    case $TA_HOST in
        windows)
            for d in "${ProgramFiles:-C:/Program Files}/LLVM/bin" "C:/LLVM/bin" \
                     "${LOCALAPPDATA:-}/Programs/LLVM/bin" "${ProgramW6432:-}/LLVM/bin"; do
                [ -n "$d" ] && printf '%s\n' "$d"
            done
            d=$(command -v gdb 2>/dev/null) && printf '%s\n' "$(dirname -- "$d")" ;;
        macos)
            printf '%s\n' /opt/homebrew/opt/llvm/bin /usr/local/opt/llvm/bin \
                           /Library/Developer/CommandLineTools/usr/bin ;;
        *)
            for d in /usr/lib/llvm-*/bin /usr/local/llvm/bin /opt/llvm/bin; do
                [ -d "$d" ] && printf '%s\n' "$d"
            done ;;
    esac
}

host_tool(){
    local name found d
    for name; do
        found=$(command -v "$name" 2>/dev/null) && { printf '%s' "$found"; return 0; }
    done
    while IFS= read -r d; do
        [ -n "$d" ] || continue
        for name; do
            for found in "$d/$name" "$d/$name.exe"; do
                [ -x "$found" ] && { printf '%s' "$found"; return 0; }
            done
        done
    done < <(host_tool_dirs)
    return 1
}

tool_version(){
    "$1" --version 2>/dev/null | sed -n 's/.*version \([0-9][0-9]*\).*/\1/p' | head -1 | grep . || echo 0
}
tool_starts(){
    local rc=0
    "$1" --version >/dev/null 2>&1 </dev/null || rc=$?
    [ "$rc" -lt 126 ]
}

host_tool_newest(){
    local name found d best='' best_version=-1 version
    for name; do
        while IFS= read -r found; do
            [ -n "$found" ] && tool_starts "$found" || continue
            version=$(tool_version "$found")
            [ "$version" -gt "$best_version" ] && { best=$found; best_version=$version; }
        done < <(type -aP "$name" 2>/dev/null)
    done
    while IFS= read -r d; do
        [ -n "$d" ] || continue
        for name; do
            for found in "$d/$name" "$d/$name.exe"; do
                [ -x "$found" ] && tool_starts "$found" || continue
                version=$(tool_version "$found")
                [ "$version" -gt "$best_version" ] && { best=$found; best_version=$version; }
            done
        done
    done < <(host_tool_dirs)
    [ -n "$best" ] && { printf '%s' "$best"; return 0; }
    return 1
}

case ${TIMEOUT:-} in
    /*) [ -x "$TIMEOUT" ] || TIMEOUT=$(find_timeout) || TIMEOUT='' ;;
    *)  TIMEOUT=$(find_timeout) || TIMEOUT='' ;;
esac
KILL_GRACE=${KILL_GRACE:-5}

timeout_table(){
    printf '%s\n' "$TA_TIMEOUT_DEFAULTS" |
        awk -v c="${COMPILE_TIMEOUT:-}" -v r="${TEST_TIMEOUT:-}" -v w="${WORKER_TIMEOUT:-}" -v s="${SCENARIO_TIMEOUT:-}" '
            { if (c != "") $2 = c; if (r != "") $3 = r
              if ($1 == "acats") { if (w != "") $4 = w } else if (s != "") $4 = s
              print }'
}

timeout_for(){
    local table suite compile run item found='' fallback=''
    if [ -n "${TA_TIMEOUTS:-}" ]; then table=$TA_TIMEOUTS; else table=$(timeout_table); fi
    while read -r suite compile run item; do
        [ "$suite" = "$1" ] && found="$compile $run $item"
        [ "$suite" = repro ] && fallback="$compile $run $item"
    done <<<"$table"
    set -- "$2" ${found:-$fallback}
    case $1 in
        compile) printf '%s\n' "$2" ;;
        run)     printf '%s\n' "$3" ;;
        item)    printf '%s\n' "$4" ;;
        all)     printf '%s %s %s\n' "$2" "$3" "$4" ;;
        *)       return 1 ;;
    esac
}

crlf_free(){
    local status
    { status=$( { { "$@"; printf '%d' "$?" >&4; } | tr -d '\r' >&3; } 4>&1 ); } 3>&1
    return "${status:-1}"
}

capture(){
    if [ "$TA_HOST" = windows ]; then crlf_free "$@"; else "$@"; fi
}

timed(){
    local secs=$1
    shift
    case $secs in
        compile) secs=${TA_T_COMPILE:-$(timeout_for "${TA_SUITE:-repro}" compile)} ;;
        run)     secs=${TA_T_RUN:-$(timeout_for "${TA_SUITE:-repro}" run)} ;;
        item)    secs=${TA_T_ITEM:-$(timeout_for "${TA_SUITE:-repro}" item)} ;;
    esac
    if [ "$TA_HOST" = windows ] && [ ! -t 1 ]; then
        if [ -n "${TIMEOUT:-}" ]; then crlf_free "$TIMEOUT" -k "${KILL_GRACE:-5}" "$secs" "$@"; else crlf_free "$@"; fi
    elif [ -n "${TIMEOUT:-}" ]; then "$TIMEOUT" -k "${KILL_GRACE:-5}" "$secs" "$@"
    else "$@"
    fi
}

find_c_compiler(){
    local candidate
    for candidate in ${CC:-} cc gcc clang; do
        command -v "$candidate" >/dev/null 2>&1 && { printf '%s\n' "$candidate"; return 0; }
    done
    return 1
}
TA_CC=$(find_c_compiler || true)

export_llvm_library(){
    [ -z "${TURBOADA_LLVM_LIB:-}" ] || return 0
    local dir library
    dir=$(dirname -- "$1")
    for library in "$dir"/LLVM-C.dll "$dir"/libLLVM*.so* "$dir"/libLLVM*.dylib; do
        [ -f "$library" ] || continue
        TURBOADA_LLVM_LIB=$(abspath "$library")
        export TURBOADA_LLVM_LIB
        return 0
    done
    return 0
}

timed_out(){ [ "$1" -eq 124 ] || [ "$1" -eq 137 ]; }

find_compiler(){
    local candidate
    if [ -n "${ADA83:-}" ]; then
        candidate=$ADA83
        [ -x "$candidate" ] || [ ! -x "$candidate.exe" ] || candidate=$candidate.exe
        [ -f "$candidate" ] && [ -x "$candidate" ] || return 1
        abspath "$candidate"
        return 0
    fi
    for candidate in "$TA_ROOT/bin-$TA_HOST/ta" "$TA_ROOT/bin-$TA_HOST/ta.exe" \
                     "$TA_ROOT"/bin-*/ta "$TA_ROOT"/bin-*/ta.exe "$TA_ROOT/ta" "$TA_ROOT/ta.exe"; do
        [ -f "$candidate" ] && [ -x "$candidate" ] && { printf '%s\n' "$candidate"; return 0; }
    done
    return 1
}

export MALLOC_MMAP_THRESHOLD_=${MALLOC_MMAP_THRESHOLD_:-1048576}
export MALLOC_TRIM_THRESHOLD_=${MALLOC_TRIM_THRESHOLD_:-1048576}

TESTS_ZIP_CORPORA='acats/report.adb acats42/SUPPORT acats42-machine-dependent/CE acats42-other-compilers/CXB'

corpus_current(){
    [ -e "$TA_ROOT/$1" ] || return 1
    [ -f "$TA_ROOT/tests.zip" ] || return 0
    [ "$(cat "$TA_ROOT/${1%%/*}/.tests.zip.cksum" 2>/dev/null)" = "$(cksum < "$TA_ROOT/tests.zip")" ]
}

TESTS_ZIP_SUITES='extensions project acats-bonus debug repro fuzz acats42-support testing'
TESTS_ZIP_HOLDS='acats acats42 acats42-machine-dependent acats42-other-compilers extensions project acats-bonus debug repro fuzz acats42-support testing'

corpus_complete(){
    local d
    for d in $TESTS_ZIP_CORPORA $TESTS_ZIP_SUITES; do corpus_current "$d" || return 1; done
    return 0
}

suite_edited(){
    local since=()
    [ -d "$TA_ROOT/$1" ] || return 1
    [ ! -f "$TA_ROOT/$1/.tests.zip.cksum" ] || since=(-newer "$TA_ROOT/$1/.tests.zip.cksum")
    [ -n "$(find "$TA_ROOT/$1" -type f ${since[@]+"${since[@]}"} \
                 ! -name '*.pyc' ! -path '*/__pycache__/*' -print -quit)" ]
}

packed_files(){
    local d
    for d in $TESTS_ZIP_HOLDS; do
        find "$d" -type f ! -name .tests.zip.cksum ! -name '*.pyc' ! -path '*/__pycache__/*'
    done | LC_ALL=C sort
}

archive_contents(){ unzip -v "$1" | awk 'NF >= 8 && $7 ~ /^[0-9a-f]+$/ { print $7, $8 }' | LC_ALL=C sort; }

pack_tests(){
    command -v zip >/dev/null || die "pack needs zip"
    local d fresh="$TA_ROOT/tests.zip.new"
    for d in $TESTS_ZIP_HOLDS; do
        [ -d "$TA_ROOT/$d" ] || die "$d/ is not here to pack; ./test.sh unpack restores it from tests.zip"
    done
    rm -f "$fresh"
    ( cd "$TA_ROOT" && packed_files | zip -q -X -9 -@ "$fresh" ) || die "zip could not write tests.zip"
    if [ -f "$TA_ROOT/tests.zip" ] &&
       [ "$(archive_contents "$fresh")" = "$(archive_contents "$TA_ROOT/tests.zip")" ]; then
        rm -f "$fresh"
        echo "tests.zip already holds these files"
    else
        mv "$fresh" "$TA_ROOT/tests.zip"
        echo "tests.zip packed: $(unzip -Z1 "$TA_ROOT/tests.zip" | wc -l | tr -d ' ') files"
    fi
    for d in $TESTS_ZIP_HOLDS; do cksum < "$TA_ROOT/tests.zip" > "$TA_ROOT/$d/.tests.zip.cksum"; done
}

extract_all(){
    if command -v unzip >/dev/null; then unzip -qo "$1"
    elif command -v powershell.exe >/dev/null; then
        powershell.exe -NoProfile -Command \
            "Expand-Archive -LiteralPath '$1' -DestinationPath '.' -Force"
    else return 1
    fi
}

ensure_corpus(){
    corpus_complete && return 0
    [ -f "$TA_ROOT/tests.zip" ] || { [ -f "$TA_ROOT/acats/report.adb" ] && return 0 || return 1; }
    local fresh rc=0 d corpus
    fresh=$(mktemp -d "$TA_ROOT/.tests-unpack.XXXXXX") || return 1
    ( cd "$fresh" && extract_all "$TA_ROOT/tests.zip" ) || rc=$?
    if [ "$rc" = 0 ]; then
        for d in $TESTS_ZIP_CORPORA; do
            corpus=${d%%/*}
            if ! corpus_current "$d" && [ -e "$fresh/$d" ]; then
                cksum < "$TA_ROOT/tests.zip" > "$fresh/$corpus/.tests.zip.cksum"
                rm -rf "$TA_ROOT/$corpus" && mv "$fresh/$corpus" "$TA_ROOT/$corpus" || rc=1
            fi
        done
        [ -f "$TA_ROOT/acats/report.adb" ] || rc=1
        for d in $TESTS_ZIP_SUITES; do
            corpus_current "$d" && continue
            [ -d "$fresh/$d" ] || continue
            if suite_edited "$d"; then
                echo "test.sh: $d/ has files changed since it was unpacked and tests.zip has" \
                     "changed too; ./test.sh pack keeps yours, removing $d/ takes the archive's" >&2
                rc=1
                continue
            fi
            cksum < "$TA_ROOT/tests.zip" > "$fresh/$d/.tests.zip.cksum"
            rm -rf "$TA_ROOT/$d" && mv "$fresh/$d" "$TA_ROOT/$d" || rc=1
        done
    fi
    rm -rf "$fresh"
    return "$rc"
}

provide_report(){
    local from=${TA_REPORT_DIR:-$TA_ROOT/acats}
    if [ -f "$from/report.adb" ] && [ -f "$from/report.ads" ]; then
        cp "$from/report.ads" "$from/report.adb" "$1/"
    else
        ( cd "$1" && unzip -o -q -j "$TA_ROOT/tests.zip" 'acats/report.*' ) 2>/dev/null
    fi
    [ -f "$1/report.adb" ]
}

crashed(){
    [ "$2" -ge 124 ] && return 0
    grep -v 'warning:' "$1" 2>/dev/null | grep -q -E "$TA_CRASH"
}

clip(){
    local width=$1 text=$2
    text=${text//$'\t'/ }
    text=${text//$'\r'/}
    if ((${#text} > width)); then
        text=${text:0:width}
        [[ $text != *' '* ]] || text=${text% *}
        text+=' ...'
    fi
    printf '%s' "$text"
}

first_problem(){
    clip 160 "$(grep -vE "$TA_SHELL_NOISE" "$1" 2>/dev/null | grep -m1 -E 'error|internal|undefined')"
}

last_line(){ clip "${2:-120}" "$(grep -vE "$TA_SHELL_NOISE" "$1" 2>/dev/null | tail -1)"; }

signal_of(){
    local name
    [ "$1" -gt 128 ] && [ "$1" -lt 193 ] || return 1
    name=$(kill -l $(($1 - 128)) 2>/dev/null) || return 1
    printf 'SIG%s' "${name#SIG}"
}

compile_cause(){
    local log=$1 status=$2 stage=${4:-compile} signal line refusal=rejected
    [ "$stage" != link ] || refusal='link failed'
    if timed_out "$status"; then
        printf 'timeout after %s s: the %s' "${3:-${TA_T_COMPILE:-?}}" "$stage"
        return
    fi
    if signal=$(signal_of "$status"); then printf 'compiler crashed (%s)' "$signal"; return; fi
    line=$(grep -m1 -oE "$TA_SHELL_NOISE" "$log" 2>/dev/null)
    case $line in
        *Segmentation*) printf 'compiler crashed (SIGSEGV)'; return ;;
        *Aborted*)      printf 'compiler crashed (SIGABRT)'; return ;;
        *Bus*)          printf 'compiler crashed (SIGBUS)'; return ;;
        *Illegal*)      printf 'compiler crashed (SIGILL)'; return ;;
        *Floating*)     printf 'compiler crashed (SIGFPE)'; return ;;
        *Killed*)       printf 'compiler crashed (SIGKILL)'; return ;;
    esac
    line=$(grep -v 'warning:' "$log" 2>/dev/null | grep -vE "$TA_SHELL_NOISE" | grep -m1 -E "$TA_CRASH")
    case $line in
        '') ;;
        *.ll:*|*'LLVM ERROR'*|*'PLEASE submit'*)
            printf 'compiler crashed (LLVM refused its IR): %s' "$(clip 140 "$line")"; return ;;
        *'Assertion failed'*)
            printf 'compiler crashed (assertion): %s' "$(clip 140 "$line")"; return ;;
        *)  printf 'compiler crashed (internal error): %s' "$(clip 140 "$line")"; return ;;
    esac
    if [ "$status" -ge 124 ]; then printf 'compiler crashed (exit %s)' "$status"; return; fi
    line=$(first_problem "$log")
    if [ "$stage" = compile ] && ! grep -qE '^[^ :]+:[0-9]+:[0-9]+: error: ' "$log" 2>/dev/null &&
       grep -qE 'undefined (reference|symbol)|ld(\.lld)?: |linker command failed' "$log" 2>/dev/null
    then refusal='link failed'
    fi
    printf '%s: %s' "$refusal" "${line:-$stage exit $status}"
}

run_cause(){
    local signal
    if signal=$(signal_of "$1")
    then printf 'program crashed (%s)' "$signal"
    else printf 'run failed: exit %s' "$1"
    fi
}

refused(){ [[ $J_DETAIL == rejected:* || $J_DETAIL == 'link failed:'* ]]; }

row(){
    local detail=${4:-}
    detail=${detail//$'\t'/ }
    detail=${detail//$'\r'/}
    detail=${detail//$'\n'/ }
    if [ -n "${TA_ROWS:-}" ]
    then printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$detail" >> "$TA_ROWS"
    else printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$detail"
    fi
}

judged(){ J_VERDICT=$1 J_DETAIL=${2:-}; }

headers(){
    awk -v key="$1" '
        /^--/            { if (sub("^-- " key ": *", "")) print; next }
        /^[[:space:]]*$/ { next }
                         { exit }' "$2"
}

ext_header(){ sed -n "s/^-- $2: //p" "$1" | tail -1; }

work_dir(){
    WORK=$(mktemp -d "${TMPDIR:-/tmp}/${1:-turboada}-XXXXXX") || return 1
    trap '[ "${KEEP_WORK:-0}" = 1 ] || rm -rf "$WORK"' EXIT
}

partitions_meet(){ [ "$TA_HOST" != windows ]; }

generates_code_or_unavailable(){
    ! grep -q 'libLLVM found but it was built without' "$1" ||
        { echo "N/A: $(grep -m1 -o 'libLLVM found but it was built without[^(]*' "$1")"; exit 77; }
}

stand_in(){
    local script=$1
    chmod +x "$script"
    [ "$TA_HOST" = windows ] || return 0
    cat > "$script.launcher.c" <<'LAUNCHER'
#include <process.h>
#include <stdlib.h>
#include <string.h>
#include <windows.h>
int main (int argc, char **argv) {
  static char script[4096];
  char      **passed = calloc ((size_t) argc + 3, sizeof *passed);
  DWORD       length = GetModuleFileNameA (NULL, script, sizeof script - 1);
  if (!passed || length < 5 || length >= sizeof script - 1) return 126;
  script[length - 4] = 0;
  for (char *at = script; *at; at++) if (*at == '\\') *at = '/';
  passed[0] = "bash";
  passed[1] = script;
  for (int i = 1; i < argc; i++) {
    char *quoted = argv[i];
    if (!*quoted || strpbrk (quoted, " \t")) {
      quoted = malloc (strlen (argv[i]) + 3);
      if (!quoted) return 126;
      strcat (strcat (strcpy (quoted, "\""), argv[i]), "\"");
    }
    passed[i + 1] = quoted;
  }
  return (int) _spawnvp (_P_WAIT, "bash", (const char *const *) passed);
}
LAUNCHER
    "${TA_CC:-cc}" -O1 -w -o "$script.exe" "$script.launcher.c" ||
        { echo "N/A: no C compiler here builds the program that starts a stand-in script"; exit 77; }
}

stand_in_linker(){
    local script=$1 linker=$2
    cat > "$script" <<STAND_IN
#!/bin/sh
echo "${script##*/} \$*" >> link.log
output=
objects=
while [ \$# -gt 0 ]; do
  case \$1 in
    -o) output=\$2; shift ;;
    *.o) objects="\$objects \$1" ;;
  esac
  shift
done
set -- \$objects
set -- \$(od -An -t u1 -j 18 -N 2 "\$1")
case \$((\$1 + \$2)) in
  62)  emulation=elf_x86_64 ;;
  183) emulation=aarch64elf ;;
  21)  emulation=elf64ppc ;;
  *)   echo "${script##*/}: an object for a machine this stand-in does not link" >&2; exit 1 ;;
esac
exec "$linker" -m \$emulation -r -o "\$output" \$objects
STAND_IN
    stand_in "$script"
}

scenario(){
    [ "${1:-}" != partitions ] || partitions_meet ||
        { echo "N/A: the partitions of a program have nowhere to meet on this system"; exit 78; }
    HERE=$(cd -- "$(dirname -- "${BASH_SOURCE[1]}")" && pwd)
    TA_SUITE=${TA_SUITE:-repro}
    ADA83=$(find_compiler) || ADA83=${ADA83:-$TA_ROOT/bin-$TA_HOST/ta}
    export ADA83 TA_CC
    export_llvm_library "$ADA83"
    work_dir "${HERE##*/}" || exit 2
}

compiled(){
    local dir=$1 rc=0
    shift
    ( cd "$dir" && timed compile "$ADA83" $TA_TARGET_FLAG "$@" ) >"$dir/compile.log" 2>&1 || rc=$?
    if [ "$rc" -ne 0 ] || crashed "$dir/compile.log" "$rc"; then
        judged fail "$(compile_cause "$dir/compile.log" "$rc")"
        return 1
    fi
}

build_program(){
    local dir=$1 exe=$2
    shift 2
    compiled "$dir" "$@" -o "$exe" || return 1
    PROGRAM=$dir/$exe
    [ ! -f "$PROGRAM.exe" ] || PROGRAM=$PROGRAM.exe
    [ -x "$PROGRAM" ] || { judged fail "link failed: the compile exited 0 and wrote no $exe"; return 1; }
    return 0
}

run_program(){
    local dir=$1
    shift
    RUN_RC=0
    ( cd "$dir" && { ulimit -s 8192 2>/dev/null || :; } && timed run $TA_EMULATOR "$@" ) >"$dir/run.log" 2>&1 || RUN_RC=$?
}

run_partitions(){
    local dir=$1 out=$2 name served index rc secs
    local -a pids=() awaited=() names=()
    shift 2
    secs=${TA_T_RUN:-$(timeout_for "${TA_SUITE:-repro}" run)}
    : > "$dir/partitions.status"
    for name; do
        served=${name#\(} served=${served%\)}
        ( cd "$dir" && { ulimit -s 8192 2>/dev/null || :; } &&
          TURBOADA_PARTITIONS=$dir/meeting TURBOADA_PARTITION_WAIT=${TURBOADA_PARTITION_WAIT:-$((secs / 2))} \
              exec ${TIMEOUT:+"$TIMEOUT" -k "${KILL_GRACE:-5}" "$secs"} $TA_EMULATOR "./$out.${served,,}"
        ) >"$dir/$served.log" 2>&1 &
        pids+=($!)
        [ "$served" != "$name" ] || { awaited+=($!); names+=("$served"); }
    done
    for index in "${!awaited[@]}"; do
        rc=0
        wait "${awaited[index]}" || rc=$?
        printf '%s %s\n' "${names[index]}" "$rc" >> "$dir/partitions.status"
    done
    kill "${pids[@]}" 2>/dev/null
    wait "${pids[@]}" 2>/dev/null
    return 0
}

partition_status(){ awk -v name="$2" '$1 == name { print $2 }' "$1/partitions.status"; }

judge_output(){
    local log=$1/run.log line
    if timed_out "$RUN_RC"; then
        judged fail "timeout after ${TA_T_RUN:-?} s: the run"
        return
    fi
    line=$(grep -m1 FAILED "$log")
    [ -z "$line" ] || { judged fail "reported FAILED: $(clip 140 "$line")"; return; }
    line=$(grep -m1 NOT-APPLICABLE "$log")
    [ -z "$line" ] || { judged not-applicable "$(clip 100 "$line")"; return; }
    [ "$RUN_RC" -eq 0 ] || { judged fail "$(run_cause "$RUN_RC"): $(last_line "$log")"; return; }
    grep -q PASSED "$log" && { judged pass PASSED; return; }
    line=$(grep -m1 '^NOT APPLICABLE:' "$log")
    [ -z "$line" ] || { judged not-applicable "$(clip 100 "$line")"; return; }
    judged fail "no verdict: printed neither PASSED nor FAILED: $(last_line "$log")"
}

judge_build_run(){
    local dir=$1 exe=$2
    shift 2
    build_program "$dir" "$exe" "$@" || return 0
    run_program "$dir" "./${PROGRAM##*/}"
    judge_output "$dir"
}

judge_markers(){
    local verdict detail
    IFS=$'\t' read -r verdict detail < <(LC_ALL=C awk -v reported="$1" -v alternates="$2" -v given="$3" '
        function starts(text, prefix) { return substr(text, 1, length(prefix)) == prefix }
        function kind_of(text) {
            if (starts(text, "ERROR:"))          return "ERROR"
            if (starts(text, "OK"))              return "OK"
            if (starts(text, "POSSIBLE ERROR:")) return "POSSIBLE"
            if (starts(text, "OPTIONAL ERROR:")) return "OPTIONAL"
            if (starts(text, "OPTIONAL ERR MESSAGE") && substr(text, 21, 1) ~ /[:.]/)
                                                 return "OPTIONAL"
            if (starts(toupper(text), "OPTIONAL ERROR")) return "OPTIONAL"
            if (starts(text, "N/A => ERROR."))   return "N/A => ERROR"
            if (starts(text, "ANX-C RQMT"))      return "ANX-C RQMT"
            return ""
        }
        function offset(text) { return text ~ /^ *-?[0-9]+ *$/ ? text + 0 : "" }
        function tag(text, inner,   kind, opening, closing, indicator, semicolon, part, colon, value) {
            kind = kind_of(text)
            if (kind == "") {
                if (!inner || !(opening = index(text, "--"))) return
                text = substr(text, opening + 2)
                sub(/^ +/, "", text)
                tag(text, 0)
                return
            }
            tags++; file_tags[base]++
            tag_file[tags] = base; tag_kind[tags] = kind; tag_line[tags] = FNR
            tag_low[tags]  = FNR;  tag_high[tags] = FNR
            if (text ~ /NEXT LINE/) { tag_low[tags] = FNR + 1; tag_high[tags] = FNR + 1 }
            else if (kind != "OK" && !index(text, "{") && statement_file == base && statement_low && statement_low < FNR)
                tag_low[tags] = statement_low
            if (kind == "POSSIBLE") {
                opening = index(text, "["); closing = index(text, "]")
                tag_set[tags] = opening && closing > opening ? substr(text, opening + 1, closing - opening - 1) : "?"
            }
            opening = index(text, "{"); closing = index(text, "}")
            if (!opening || closing < opening) return
            indicator = substr(text, opening + 1, closing - opening - 1)
            semicolon = index(indicator, ";")
            part = semicolon ? substr(indicator, 1, semicolon - 1) : indicator
            if ((colon = index(part, ":")) && (value = offset(substr(part, 1, colon - 1))) != "")
                tag_low[tags] = FNR - value
            part = semicolon ? substr(indicator, semicolon + 1) : ""
            if ((colon = index(part, ":")) && (value = offset(substr(part, 1, colon - 1))) != "")
                tag_high[tags] = FNR - value
        }
        function word(token) {
            words++
            if (statement_file != base || statement_ended) { statement_file = base; statement_low = FNR; statement_ended = 0 }
            if (token ~ /^(;|BEGIN|THEN|LOOP|ELSE|DO|DECLARE|EXCEPTION|PRIVATE|RECORD|SELECT)$/ && (!parens || token != ";"))
                statement_ended = 1
            if (base in units_in && !(base in scanned)) return
            scanned[base] = 1
            if (ending) {
                ending = 0
                if (depth && token !~ /^(IF|CASE|LOOP|RETURN|SELECT|RECORD)$/) depth--
            }
            if (opened) {
                opened = 0
                if (token == "NEW") { if (opener ~ /^(TASK|PROTECTED)$/) block[++depth] = "IS" }
                else if (token !~ /^(SEPARATE|ABSTRACT|NULL|<>|[(])$/) block[++depth] = "IS"
            }
            if (!in_unit) {
                units++; unit_file[units] = base; unit_low[units] = FNR; units_in[base]++
                in_unit = 1; complete = generic = context = 0
            }
            unit_high[units] = FNR
            if (token == "(") parens++
            else if (token == ")") { if (parens) parens-- }
            else if (parens) ;
            else if (token == ";") {
                header = ""; accepting = 0
                if (!depth && complete) in_unit = 0
            } else {
                if (depth) ;
                else if (token == "WITH") { context = 1; context_line[base, FNR] = 1 }
                else if (token == "GENERIC") generic = 1
                else if (token == "SEPARATE") complete = 1
                else if (token == "PRAGMA") { if (!context && !generic) complete = 1 }
                else if (token ~ /^(PACKAGE|PROCEDURE|FUNCTION)$/ && previous_token !~ /^(WITH|ACCESS|PROTECTED)$/)
                    { complete = 1; generic = 0 }
                if (token ~ /^(PACKAGE|PROCEDURE|FUNCTION|TASK|PROTECTED|ENTRY)$/) {
                    if (previous_token == "WITH") header = "FORMAL"
                    else if (previous_token != "ACCESS" && previous_token != "PROTECTED") header = token
                }
                else if (token ~ /^(TYPE|SUBTYPE)$/) { if (previous_token !~ /^(TASK|PROTECTED)$/) header = "TYPE" }
                else if (token == "CASE") header = "CASE"
                else if (token == "IS") {
                    if (header ~ /^(PACKAGE|PROCEDURE|FUNCTION|TASK|PROTECTED|ENTRY)$/) { opened = 1; opener = header }
                    header = ""
                }
                else if (token == "ACCEPT") accepting = 1
                else if (token == "DO") { if (accepting) block[++depth] = "END"; accepting = 0 }
                else if (token == "DECLARE") block[++depth] = "IS"
                else if (token == "BEGIN") { if (depth && block[depth] == "IS") block[depth] = "END"; else block[++depth] = "END" }
                else if (token == "END") ending = 1
            }
            previous_token = token
        }
        function sole_set(unit, set,   k) {
            for (k = 1; k <= unit_tags[unit]; k++)
                if (tag_kind[unit_tag[unit, k]] != "POSSIBLE" || tag_set[unit_tag[unit, k]] != set) return 0
            return 1
        }
        function sole_requirement(unit,   k, kind, required) {
            for (k = 1; k <= unit_tags[unit]; k++) {
                kind = tag_kind[unit_tag[unit, k]]
                if (kind == "ERROR" || kind == "POSSIBLE") required++
                else if (kind != "OPTIONAL") return 0
            }
            return required == 1
        }
        function only_ok(unit, first, last,   k) {
            for (k = first; k <= last; k++) if (tag_kind[unit_tag[unit, k]] != "OK") return 0
            return 1
        }
        function stand_in(l,   i, k, lines) {
            if (!(l in alternate)) return 0
            k = split(alternate[l], lines, " ")
            for (i = 1; i <= k; i++) if (!reported_at(first_source, lines[i] + 0)) return 0
            for (i = 1; i <= k; i++) claim_at(first_source, lines[i] + 0)
            return 1
        }
        function reported_at(file, l,   i) {
            for (i = 1; i <= errors; i++) if (error_file[i] == file && error_line[i] == l) return 1
            return 0
        }
        function claim_at(file, l,   i) {
            for (i = 1; i <= errors; i++) if (error_file[i] == file && error_line[i] == l) claimed[i] = 1
        }
        BEGIN {
            while ((getline entry < reported) > 0)
                if (match(entry, /^[^ :]+:[0-9]+:[0-9]+: error:/)) {
                    split(entry, part, ":")
                    sub(/.*\//, "", part[1])
                    errors++; error_file[errors] = part[1]; error_line[errors] = part[2] + 0
                } else if (errors && !(errors in error_also) && match(entry, /^[^ :]+:[0-9]+:[0-9]+: note:/)) {
                    split(entry, part, ":")
                    sub(/.*\//, "", part[1])
                    if (part[1] == error_file[errors]) error_also[errors] = part[2] + 0
                }
            while (alternates != "" && (getline entry < alternates) > 0) {
                sub(/#.*/, "", entry)
                if (split(entry, field, " ") < 2) continue
                alternate[field[1] + 0] = substr(entry, index(entry, field[2]))
            }
            while (given != "" && (getline entry < given) > 0)
                if (split(entry, field, " ") == 3) {
                    units++; unit_file[units] = field[1]; units_in[field[1]]++
                    unit_low[units] = field[2] + 0; unit_high[units] = field[3] + 0
                }
        }
        FNR == 1 {
            base = FILENAME; sub(/.*\//, "", base)
            source[base] = 1
            if (first_source == "") first_source = base
            in_unit = depth = parens = opened = ending = accepting = 0; header = previous_token = ""
        }
        {
            line = $0; sub(/\r$/, "", line)
            words = comment = 0; previous = ""
            for (i = 1; i <= length(line); i = after) {
                c = substr(line, i, 1); after = i + 1
                if (c == " " || c == "\t") continue
                if (c == "-" && substr(line, after, 1) == "-") { comment = i; break }
                if (c ~ /[A-Za-z0-9_]/) {
                    while (after <= length(line) && substr(line, after, 1) ~ /[A-Za-z0-9_.#]/) after++
                    word(toupper(substr(line, i, after - i)))
                } else if (c == "\"" || c == "%") {
                    while (after <= length(line) && (substr(line, after, 1) != c || substr(line, after + 1, 1) == c))
                        after += substr(line, after, 1) == c ? 2 : 1
                    unclosed = after > length(line)
                    after++
                    word("STRING")
                    if (unclosed) {
                        if (rest = index(substr(line, i + 1), "--")) comment = i + rest
                        break
                    }
                } else if (c == "\047" && substr(line, i + 2, 1) == "\047" && previous !~ /[A-Za-z0-9_)]/) {
                    after = i + 3
                    word("CHARACTER")
                } else if (c == "<" && substr(line, after, 1) == ">") {
                    after++
                    word("<>")
                } else if (c != "\047") word(c)
                previous = substr(line, after - 1, 1)
            }
            if (comment) {
                text = substr(line, comment + 2)
                sub(/^ +/, "", text)
                tag(text, words > 0)
            }
        }
        END {
            for (t = 1; t <= tags; t++) {
                owner = 0
                for (u = 1; u <= units; u++) if (unit_file[u] == tag_file[t] && unit_low[u] <= tag_low[t]) owner = u
                if (!owner) continue
                for (k = ++unit_tags[owner]; k > 1 && tag_low[unit_tag[owner, k - 1]] > tag_low[t]; k--)
                    unit_tag[owner, k] = unit_tag[owner, k - 1]
                unit_tag[owner, k] = t
            }
            for (u = 1; u <= units; u++) {
                count = unit_tags[u]; alone = units_in[unit_file[u]] == 1
                for (k = 1; k <= count; k++) {
                    t = unit_tag[u, k]; kind = tag_kind[t]
                    low = tag_low[t]; high = tag_high[t]
                    if (kind == "POSSIBLE") last_of_set[tag_set[t]] = t
                    if (kind == "OK") ;
                    else if (count == 1) { low = alone ? 0 : unit_low[u]; high = unit_high[u] + (alone ? 2 : 0) }
                    else if (kind == "POSSIBLE" && sole_set(u, tag_set[t]) || sole_requirement(u)) {
                        if (kind == "OPTIONAL") { low = 1; high = 0 }
                        else { low = alone ? 0 : unit_low[u]; high = unit_high[u] + alone }
                    }
                    else if (k == count && only_ok(u, 1, k - 1)) { low = tag_high[unit_tag[u, k - 1]]; high = unit_high[u] + alone }
                    else if (k == 1 && only_ok(u, 2, count)) { low = alone ? 0 : unit_low[u]; high = tag_low[unit_tag[u, 2]] }
                    range_low[t] = low; range_high[t] = high
                }
            }
            for (u = 1; u <= units; u++)
                for (k = 1; k <= unit_tags[u]; k++) {
                    t = unit_tag[u, k]; kind = tag_kind[t]
                    found = 0
                    for (e = 1; e <= errors; e++) {
                        if (claimed[e] || error_file[e] != tag_file[t]) continue
                        if ((error_line[e] < range_low[t] || error_line[e] > range_high[t]) &&
                            (kind == "OK" || !(e in error_also) ||
                             error_also[e] < range_low[t] || error_also[e] > range_high[t])) continue
                        if (kind == "OK") {
                            if (at_ok == "") at_ok = " " error_file[e] ":" error_line[e]
                            continue
                        }
                        claimed[e] = found = 1
                        if (kind == "POSSIBLE") seen[tag_set[t]] = 1
                        if (kind ~ /^(N\/A|ANX)/) {
                            if (refusal == "") refusal = kind " line " tag_line[t]
                            for (later = e + 1; later <= errors; later++) claimed[later] = 1
                        }
                    }
                    if (kind == "ERROR") {
                        wanted++
                        if (found || tag_file[t] == first_source && stand_in(tag_line[t])) hit++
                        else if (refusal == "") missed = missed " " tag_line[t]
                    } else if (kind == "POSSIBLE" && last_of_set[tag_set[t]] == t) {
                        wanted++
                        if (seen[tag_set[t]]) hit++
                        else if (refusal == "") missed = missed " [" tag_set[t] "]"
                    }
                }
            for (e = 1; e <= errors; e++) {
                if (hit && !file_tags[error_file[e]] && (error_file[e], error_line[e]) in context_line) claimed[e] = 1
                if (error_file[e] in source) got++
                if (!claimed[e] && unexpected == "") unexpected = " " error_file[e] ":" error_line[e]
            }
            if (missed != "")
                printf "fail\terror missed at line%s%s: %d of %d marked lines diagnosed, %d errors\n",
                       (split(missed, several, " ") > 1 ? "s" : ""), missed, hit, wanted, got
            else if (at_ok != "")
                printf "fail\tunexpected error: in the range of an OK tag:%s\n", at_ok
            else if (unexpected != "")
                printf "fail\tunexpected error: no tag expects it:%s\n", unexpected
            else if (refusal != "")
                printf "not-applicable\tan error in the range of the %s\n", refusal
            else
                printf "pass\tREJECTED: %d marked lines, all diagnosed\n", wanted
        }' "${@:4}")
    judged "${verdict:-fail}" "${detail:-harness: the marker judge printed nothing}"
}

judge_illegal(){
    local dir=$1 name=$2 alternates=$3 rc=0
    shift 3
    ( cd "$dir" && timed compile "$ADA83" $TA_TARGET_FLAG --ir "$@" -o "$name.ll" ) >"$dir/compile.log" 2>&1 || rc=$?
    if crashed "$dir/compile.log" "$rc"; then
        judged fail "$(compile_cause "$dir/compile.log" "$rc")"
        return
    fi
    [ "$rc" -ne 0 ] || { judged fail "accepted: compiled, and it must be rejected"; return; }
    judge_markers "$dir/compile.log" "$alternates" '' "$dir/$name.ada"
}

judge_headers(){
    local name=$1 here=$2 dir=$3 src=$2/$1.ada flags with inputs f rc=0 exe expect line
    cp "$src" "$dir/"
    flags=$(headers FLAGS "$src")
    with=$(headers WITH "$src")
    inputs=$name.ada
    for f in $with; do
        [ -f "$here/$f" ] || { judged fail "harness: WITH names a missing file: $f"; return; }
        cp "$here/$f" "$dir/"
        inputs="$inputs $f"
    done
    expect=$(headers EXPECT "$src")
    local hosts
    hosts=$(headers HOSTS "$src")
    if [ -n "$hosts" ]; then
        case " $hosts " in
            *" $TA_HOST "*) ;;
            *) judged not-applicable "judged only on: $hosts"; return ;;
        esac
    fi

    ( cd "$dir" && timed compile "$ADA83" $TA_TARGET_FLAG $flags $inputs -o "$name" ) >"$dir/compile.log" 2>&1 || rc=$?
    if crashed "$dir/compile.log" "$rc"; then
        judged fail "$(compile_cause "$dir/compile.log" "$rc")"
        return
    fi

    if printf '%s\n' "$expect" | grep -qE '^errors? '; then
        if [ "$rc" -eq 0 ]; then
            judged fail "accepted: compiled, and the test expects: $(printf '%s\n' "$expect" | grep -E '^errors? ' | head -1)"
            return
        fi
        while IFS= read -r line; do
            [ -n "$line" ] || continue
            grep -F -- "$line" "$dir/compile.log" | grep -q 'error:' ||
                { judged fail "diagnostics differ: no error line contains: $line"; return; }
        done < <(printf '%s\n' "$expect" | sed -n 's/^error //p')
        while IFS= read -r line; do
            [ -n "$line" ] || continue
            grep -F -- "$line" "$dir/compile.log" | grep -q 'note:' ||
                { judged fail "diagnostics differ: no note line contains: $line"; return; }
        done < <(printf '%s\n' "$expect" | sed -n 's/^note //p')
        line=$(printf '%s\n' "$expect" | sed -n 's/^errors //p' | tail -1)
        if [ -n "$line" ]; then
            local errors
            errors=$(grep -cE '^[^ ]+:[0-9]+:[0-9]+: error: ' "$dir/compile.log")
            [ "$errors" -eq "$line" ] ||
                { judged fail "diagnostics differ: expected $line errors, got $errors: $(clip 140 "$(grep -E ': error: ' "$dir/compile.log" | sed -n 2p)")"; return; }
        fi
        judged pass ''
        return
    fi

    if [ "$rc" -ne 0 ]; then
        judged fail "$(compile_cause "$dir/compile.log" "$rc")"
        return
    fi
    while IFS= read -r line; do
        [ -n "$line" ] || continue
        grep -F -- "$line" "$dir/compile.log" | grep -q 'warning:' ||
            { judged fail "diagnostics differ: no warning line contains: $line"; return; }
    done < <(printf '%s\n' "$expect" | sed -n 's/^warning //p')
    if printf '%s\n' "$expect" | grep -qx 'no-warning'; then
        line=$(grep -m1 'warning:' "$dir/compile.log")
        [ -z "$line" ] || { judged fail "diagnostics differ: expected no warning, got: $(clip 140 "$line")"; return; }
    fi

    exe=$dir/$name
    [ -f "$exe.exe" ] && exe=$exe.exe
    run_program "$dir" "$exe"

    line=$(printf '%s\n' "$expect" | sed -n 's/^raise //p' | head -1)
    if [ -n "$line" ]; then
        [ "$RUN_RC" -ne 0 ] || { judged fail "output differs: ran to exit 0, and the test expects $line raised"; return; }
        grep -q "Unhandled exception: $line" "$dir/run.log" ||
            { judged fail "output differs: expected $line raised, got: $(last_line "$dir/run.log")"; return; }
    else
        ! timed_out "$RUN_RC" || { judged fail "timeout after ${TA_T_RUN:-?} s: the run"; return; }
        [ "$RUN_RC" -eq 0 ] || { judged fail "$(run_cause "$RUN_RC"): $(last_line "$dir/run.log")"; return; }
        line=$(grep -m1 '^NOT APPLICABLE:' "$dir/run.log")
        [ -z "$line" ] || { judged not-applicable "$(clip 100 "$line")"; return; }
        line=$(grep -m1 -E '^(FAIL|WRONG)|WRONG$' "$dir/run.log")
        [ -z "$line" ] || { judged fail "reported FAILED: $(clip 140 "$line")"; return; }
    fi
    while IFS= read -r line; do
        [ -n "$line" ] || continue
        grep -qxF -- "$line" "$dir/run.log" || { judged fail "output differs: no line reads: $line"; return; }
    done < <(printf '%s\n' "$expect" | sed -n 's/^print //p')
    judged pass ''
}

judge_extension(){
    local name=$1 dir=$ITEM_DIR src=$TA_ROOT/extensions/$1.ada linked symbol symbol_not symbols args nm_tool
    local -a fragments=() argv=()
    linked=$(ext_header "$src" LINK)
    if [ -n "$linked" ]; then
        if ( cd "$dir" && timed compile "$ADA83" $TA_TARGET_FLAG --ir "$TA_ROOT/extensions/$linked" -o "$dir/linked.ll" ) \
               >"$dir/support.log" 2>&1; then
            fragments+=("$dir/linked.ll")
        else
            judged fail "rejected: support unit $linked: $(first_problem "$dir/support.log")"
            return
        fi
    fi
    symbol=$(ext_header "$src" SYMBOL)
    symbol_not=$(ext_header "$src" SYMBOL-NOT)
    [ -z "$symbol$symbol_not" ] || fragments+=(-g)
    build_program "$dir" "$name" "$src" ${fragments[@]+"${fragments[@]}"} || return 0

    if [ -n "$symbol$symbol_not" ]; then
        nm_tool=$(host_tool nm llvm-nm llvm-nm-20 llvm-nm-19 llvm-nm-18 llvm-nm-17 llvm-nm-16 llvm-nm-15 llvm-nm-14 || true)
        [ -n "$nm_tool" ] || { judged unavailable "the symbol check needs nm or llvm-nm, and the host has neither"; return; }
        symbols=$("$nm_tool" "$PROGRAM" 2>/dev/null) || symbols=""
        grep -qE '[[:alnum:]]' <<<"$symbols" ||
            { judged unavailable "the symbol check needs an unstripped binary; the linker kept no symbol table"; return; }
        if [ -n "$symbol" ] && ! grep -qE "[[:space:]]_?$symbol\$" <<<"$symbols"; then
            judged fail "output differs: symbol $symbol missing from the executable"
            return
        fi
        if [ -n "$symbol_not" ] && grep -qE "[[:space:]]_?$symbol_not\$" <<<"$symbols"; then
            judged fail "output differs: symbol $symbol_not present in the executable"
            return
        fi
    fi

    args=$(ext_header "$src" ARGS)
    [ -z "$args" ] || eval "argv=($args)"
    run_program "$dir" "$PROGRAM" ${argv[@]+"${argv[@]}"}
    judge_output "$dir"
}

judge_project(){
    local kind=${1%%/*} case=${1#*/} dir=$ITEM_DIR cases project expected cwd status=0 exe run_status=0 tag=exit
    cases=$TA_ROOT/project/$kind
    if [ -f "$cases/$case.gpr" ]; then project=$case.gpr; else project=$case.gpj; fi
    expected=$cases/$case.expected
    if [ ! -f "$expected" ] && [ "${TA_ACCEPT:-0}" != 1 ]; then
        judged fail "harness: no $case.expected; --accept writes one"
        return
    fi
    set -- -P "$project"
    [ "$kind" = build ] || set -- "$@" -n
    if [ -f "$cases/$case.args" ]; then
        set -- "$@" $(cat "$cases/$case.args")
    fi
    cwd=$cases
    if [ "$kind" = build ]; then
        cp -R "$cases/." "$dir/cases" || { judged fail "harness: could not copy $kind/ to a scratch directory"; return; }
        cwd=$dir/cases tag='build exit'
    fi
    ( cd "$cwd" && { [ "$kind" != build ] || unset CC CXX; } && timed compile "$ADA83" "$@" ) \
        >"$dir/out" 2>"$dir/err" || status=$?
    if grep -q "the .gpr reader is not built yet" "$dir/err"; then
        judged pending "the .gpr reader is not built yet"
        return
    fi
    { cat "$dir/out" "$dir/err"; echo "$tag $status"; } > "$dir/actual"
    if [ "$kind" = build ] && [ "$status" -eq 0 ]; then
        exe=$(sed -n "s/^Linked '\(.*\)'\$/\1/p" "$dir/err" | head -1)
        if [ -z "$exe" ]; then
            echo "no main linked" >> "$dir/actual"
        else
            case $exe in /*) ;; *) exe=./$exe ;; esac
            ( cd "$cwd" && timed run "$exe" ) >"$dir/run" 2>&1 || run_status=$?
            { cat "$dir/run"; echo "exit $run_status"; } >> "$dir/actual"
        fi
    fi
    if [ "$TA_HOST" = windows ]; then
        sed -i "s/^\(Linked '.*\)\.exe'\$/\1'/; s/^\(Compiled '.*' -> '.*\)\.exe'\$/\1'/" "$dir/actual"
    fi
    if [ "${TA_ACCEPT:-0}" = 1 ]; then
        if [ "$kind" = build ] && [ -f "$cases/$case.known" ]; then
            judged open "$case.known: kept (a .known case's expected file is the proposal)"
        else
            cp "$dir/actual" "$expected"
            judged pass "ACCEPTED: wrote $case.expected"
        fi
        return
    fi
    if diff -u "$expected" "$dir/actual" > "$dir/diff.log"; then
        if [ -f "$cases/$case.known" ]
        then judged fail "still listed: passes now; delete $case.known and the entry it cites"
        else judged pass ''
        fi
    elif [ -f "$cases/$case.known" ]; then
        judged open "$case.known: $(clip 140 "$(head -1 "$cases/$case.known")")"
    else
        judged fail "output differs: from $case.expected: $(clip 140 "$(grep -m1 -E '^[-+][^-+]' "$dir/diff.log")")"
    fi
}

judge_scenario(){
    local log=$ITEM_DIR/scenario.log rc=0 said
    mkdir -p "$ITEM_DIR/tmp"
    ( cd "$1" && ADA83=$ADA83 TMPDIR=$ITEM_DIR/tmp timed item bash ./run.sh ) >"$log" 2>&1 || rc=$?
    if [ "$rc" -eq 0 ]; then
        judged pass ''
    elif [ "$rc" -eq 77 ] || [ "$rc" -eq 78 ]; then
        said=$(last_line "$log" 140)
        said=${said#N/A: } said=${said#SKIP: }
        if [ "$rc" -eq 77 ]; then judged unavailable "$said"; else judged not-applicable "$said"; fi
    elif timed_out "$rc"; then
        judged fail "timeout after ${TA_T_ITEM:-?} s: run.sh: $(last_line "$log" 140)"
    else
        judged fail "scenario failed: run.sh exit $rc: $(last_line "$log" 140)"
    fi
}

ir_assertions(){
    local dir=$1 name=$2 ir=$3 kind text
    shift 3
    [ -f "$ir" ] || return 0
    ( cd "$dir" && timed compile "$ADA83" $TA_TARGET_FLAG --ir "$name.ada" "$@" report.adb ) >"$dir/ir.log" 2>&1
    [ -s "$dir/$name.ll" ] || { judged fail "IR differs: no $name.ll produced"; return; }
    while read -r kind text; do
        case $kind in
            present) grep -qF -- "$text" "$dir/$name.ll" || { judged fail "IR differs: '$text' missing"; return; } ;;
            absent)  ! grep -qF -- "$text" "$dir/$name.ll" || { judged fail "IR differs: '$text' present"; return; } ;;
        esac
    done < "$ir"
}

fuzz_class(){
    local class
    class=$(sed -n '1s/^-- *CLASS: *\([ABCabc]\).*/\1/p' "$1" | tr abc ABC)
    [ -n "$class" ] || class=$(basename -- "$1" | cut -c1 | tr abc ABC)
    printf '%s' "$class"
}

item_acats(){
    local out class verdict name detail
    out=$(run_one_timed "acats/$1.ada") || true
    [ -n "$out" ] || return 0
    read -r class verdict name detail <<<"$out"
    row acats "$name" "$verdict" "$detail"
}

item_fuzz(){
    local name=$1 base=${1##*/} dir=$ITEM_DIR
    cp "$TA_ROOT/fuzz/$name.ada" "$dir/" && provide_report "$dir" || { row fuzz "$name" fail "harness: cannot stage the test"; return; }
    local flags
    flags=$(headers FLAGS "$dir/$base.ada")
    if [ "$(fuzz_class "$dir/$base.ada")" = B ]
    then judge_illegal "$dir" "$base" '' $flags "$base.ada"
    else judge_build_run "$dir" "$base.bin" $flags "$base.ada"
    fi
    row fuzz "$name" "$J_VERDICT" "$J_DETAIL"
}

item_bonus(){
    local name=$1 slug=${1%%/*} base=${1##*/} dir=$ITEM_DIR
    local -a extra=()
    cp "$TA_ROOT/acats-bonus/$name.ada" "$dir/" && provide_report "$dir" || { row bonus "$name" fail "harness: cannot stage the test"; return; }
    [ ! -f "$TA_ROOT/acats-bonus/support/impdef.ada" ] || cp "$TA_ROOT/acats-bonus/support/impdef.ada" "$dir/"
    grep -qi '^[[:space:]]*with[[:space:]][[:space:]]*ImpDef' "$dir/$base.ada" && extra=(impdef.ada)
    case $base in
        b*) judge_illegal "$dir" "$base" "$TA_ROOT/acats-bonus/$slug/$base.errlines" "$base.ada" ;;
        *)  judge_build_run "$dir" "$base.bin" "$base.ada" ${extra[@]+"${extra[@]}"} report.adb
            [ "$J_VERDICT" != pass ] ||
                ir_assertions "$dir" "$base" "$TA_ROOT/acats-bonus/$slug/$base.ir" ${extra[@]+"${extra[@]}"} ;;
    esac
    row bonus "$name" "$J_VERDICT" "$J_DETAIL"
}

item_repro(){
    if [ -f "$TA_ROOT/repro/$1/run.sh" ]
    then judge_scenario "$TA_ROOT/repro/$1"
    else judge_headers "$1" "$TA_ROOT/repro" "$ITEM_DIR"
    fi
    row repro "$1" "$J_VERDICT" "$J_DETAIL"
}

item_extensions(){
    judge_extension "$1"
    row extensions "$1" "$J_VERDICT" "$J_DETAIL"
}

item_project(){
    judge_project "$1"
    row project "$1" "$J_VERDICT" "$J_DETAIL"
}

item_gameplay(){
    local rc=0
    [ -f "$TA_ROOT/craft" ] || { row gameplay "$1" unavailable "craft is not in the tree"; return; }
    command -v python3 >/dev/null 2>&1 || { row gameplay "$1" unavailable "python3 is not on PATH"; return; }
    ( cd "$TA_ROOT" && timed item ./craft test item "$1" --work "$ITEM_DIR" ) \
        >"$ITEM_DIR/harness.log" 2>&1 || rc=$?
    if timed_out "$rc"; then
        row gameplay "$1" fail "timeout after ${TA_T_ITEM:-?} s: the item"
    elif [ "$rc" -ne 0 ] && [ ! -s "$TA_ROWS" ]; then
        row gameplay "$1" fail "harness: craft test exit $rc: $(last_line "$ITEM_DIR/harness.log" 140)"
    fi
}

item_debug(){
    local rc=0
    local -a accept=()
    [ "${TA_ACCEPT:-0}" != 1 ] || accept=(--accept)
    ( cd "$ITEM_DIR" && TMPDIR=$ITEM_DIR timed item bash "$TA_ROOT/debug/run.sh" ${accept[@]+"${accept[@]}"} "$1" ) || rc=$?
    if timed_out "$rc"; then
        row debug "$1-session" fail "timeout after ${TA_T_ITEM:-?} s: the session"
    elif [ "$rc" -ne 0 ]; then
        row debug "$1-session" fail "harness: debug/run.sh exit $rc"
    fi
}

ACATS42_UNCLAIMED_ANNEXES=$(partitions_meet || echo E)
ACATS42_LEGACY_MAINS='AD7001C0 AD7001D0 B38103C3 B38103E0 B63009C3 B73004B0 B83003B0
B83004B0 B83004C2 B83004D0 B83024F0 B83E01E0 B83E01F0 B86001A1 B95020B2 BA1001A0 BA1010A0
BA1010B0 BA1010C0 BA1010D0 BA1010E0 BA1010F0 BA1010G0 BA1010H0 BA1010I0 BA1010J0 BA1010K0
BA1010L0 BA1010M0 BA1010N0 BA1010P0 BA1010Q0 BA1011B0 BA1011C0 BA1020A0 BA1020B6 BA1020C0
BA1020F2 BA1101B0 BA1101C2 BA1109A2 BA1110A1 BA2001F0 BA2003B0 BA2011A1 BA3001A0 BA3001B0
BA3001C0 BA3001E0 BA3001F0 BA3006A6 BA3006B4 C38108C1 C38108D0 C39006C0 C39006F3 C64005D0
C83022G0 C83024E1 C83F01C2 C83F01D0 C83F03C2 C83F03D0 C86004B2 C86004C2 CA1011A6 CA1012A4
CA1012B4 CA1013A6 CA1014A0 CA1020E3 CA1022A6 CA1102A2 CA2001H3 CA2002A0 CA2003A0 CA2004A0
CA2007A0 CA2008A0 CA2009C0 CA2009F0 CA3011A4 CA5003A6 CA5003B5 CA5004B2 CC3019B2 CC3019C2
LA5001A7 LA5007A1 LA5007B1 LA5007C1 LA5007D1 LA5007E1 LA5007F1 LA5007G1 LA5008A1 LA5008B1
LA5008C1 LA5008D1 LA5008E1 LA5008F1 LA5008G1'

acats42_corpus(){
    ACATS42=${TA_ACATS42:-$TA_ROOT/acats42}
    [ ! -d "$ACATS42/acats42/SUPPORT" ] || ACATS42=$ACATS42/acats42
    [ -d "$ACATS42/SUPPORT" ] || return 1
    A42_TESTS=${A42_TESTS:-$ACATS42}
}

ACATS42_MACHINE=$TA_ROOT/acats42-machine-dependent
item_machine(){ A42_SUITE=machine A42_TESTS=$ACATS42_MACHINE item_acats42 "$@"; }

ACATS42_OTHER_COMPILERS=$TA_ROOT/acats42-other-compilers
item_foreign(){
    local extension language variable tool rest path
    while IFS=: read -r extension language variable tool rest; do
        [ -n "$extension" ] || continue
        for path in "$ACATS42_OTHER_COMPILERS/${1%%/*}/${1##*/}"*."$extension"; do
            [ -f "$path" ] || continue
            command -v "${!variable:-$tool}" >/dev/null 2>&1 && continue
            printf '%s is not available\n' "${!variable:-$tool}"
            row foreign "$1" unavailable "${!variable:-$tool} is not available"
            return
        done
    done <<< "$ACATS42_FOREIGN"
    A42_SUITE=foreign A42_TESTS=$ACATS42_OTHER_COMPILERS item_acats42 "$@"
}

acats42_discover(){
    local suite=${2:-acats42}
    acats42_corpus || { printf '3\t%s:corpus\n' "$suite"; return 0; }
    ( cd "${3:-$ACATS42}" && find . -mindepth 2 -maxdepth 2 -type f ) | LC_ALL=C sort |
        LC_ALL=C awk -F/ -v filter="$1" -v suite="$suite" '
            BEGIN { want = toupper(filter) }
            $2 == "DOCS" || $2 == "SUPPORT" { next }
            {
                n = split($3, part, ".")
                if (n < 2 || toupper(part[n]) !~ /^(ADA|A|AM|AU|DEP|TST|C|FTN|CBL)$/) next
                name = toupper(substr($3, 1, 7))
                if (name in seen) next
                seen[name] = 1
                if (want == "" || index(name, want) == 1 || $2 == want || $2 "/" name == filter)
                    printf "3\t%s:%s/%s\n", suite, $2, name
            }'
}

acats42_text(){
    LC_ALL=C awk -v expand="$3" '
        function repeat(text, count,   out) { out = ""; while (count-- > 0) out = out text; return out }
        BEGIN {
            line_length = 60
            half        = int((line_length + 1) / 2)
            macro["MAX_IN_LEN"]                  = line_length
            macro["MAX_STRING_LITERAL"]          = "\"" repeat("A", line_length - 2) "\""
            macro["BIG_ID1"]                     = repeat("A", line_length - 1) "1"
            macro["BIG_ID2"]                     = repeat("A", line_length - 1) "2"
            macro["BIG_ID3"]                     = repeat("A", half) "3" repeat("A", line_length - half - 1)
            macro["BIG_ID4"]                     = repeat("A", half) "4" repeat("A", line_length - half - 1)
            macro["BIG_STRING1"]                 = "\"" repeat("A", half) "\""
            macro["BIG_STRING2"]                 = "\"" repeat("A", line_length - half - 1) "1\""
            macro["BLANKS"]                      = repeat(" ", line_length - 20)
            macro["ACC_SIZE"]                    = "128"
            macro["ALIGNMENT"]                   = "4"
            macro["COUNT_LAST"]                  = "32_767"
            macro["ENTRY_ADDRESS"]               = "FCNDECL.ENT_1'"'"'ADDRESS"
            macro["ENTRY_ADDRESS1"]              = "FCNDECL.ENT_2'"'"'ADDRESS"
            macro["ENTRY_ADDRESS2"]              = "FCNDECL.ENT_3'"'"'ADDRESS"
            macro["FIELD_LAST"]                  = "2_147_483_647"
            macro["FORM_STRING"]                 = "\"MAXIMUM_LINE_LENGTH=132,MAXIMUM_PAGE_LENGTH=66\""
            macro["FORM_STRING2"]                = "\"CAPACITY=4096\""
            macro["GREATER_THAN_DURATION"]       = "75_000.0"
            macro["ILLEGAL_EXTERNAL_FILE_NAME1"] = "/nodirectory/filename"
            macro["ILLEGAL_EXTERNAL_FILE_NAME2"] = "/nodirectory/" repeat("x", 300)
            macro["INAPPROPRIATE_LINE_LENGTH"]   = "133"
            macro["INAPPROPRIATE_PAGE_LENGTH"]   = "67"
            macro["INTEGER_FIRST"]               = "-2147483648"
            macro["INTEGER_LAST"]                = "2147483647"
            macro["LESS_THAN_DURATION"]          = "-75_000.0"
            macro["MACHINE_CODE_STATEMENT"]      = "ASM_INSN'"'"'(ASM (\"nop\"));"
            macro["MAX_INT"]                     = "9223372036854775807"
            macro["MIN_INT"]                     = "-9223372036854775808"
            macro["NAME"]                        = "SHORT_SHORT_INTEGER"
            macro["OPTIONAL_DISC"]               = ""
            macro["RECORD_DEFINITION"]           = "RECORD NULL; END RECORD;"
            macro["RECORD_NAME"]                 = "ASM_INSN"
            macro["TASK_SIZE"]                   = "64"
            macro["TASK_STORAGE_SIZE"]           = "1_048_576"
            macro["VARIABLE_ADDRESS"]            = "FCNDECL.VAR_1'"'"'ADDRESS"
            macro["VARIABLE_ADDRESS1"]           = "FCNDECL.VAR_2'"'"'ADDRESS"
            macro["VARIABLE_ADDRESS2"]           = "FCNDECL.VAR_3'"'"'ADDRESS"
        }
        { sub(/\r$/, ""); gsub(/\r/, "\n") }
        expand {
            line = $0; $0 = ""
            while (match(line, /\$[A-Z][A-Z0-9_]*/)) {
                name = substr(line, RSTART + 1, RLENGTH - 1)
                $0 = $0 substr(line, 1, RSTART - 1) ((name in macro) ? macro[name] : "$" name)
                line = substr(line, RSTART + RLENGTH)
            }
            $0 = $0 line
        }
        { print }' "$1" > "$2"
}

acats42_foundations(){
    local support=$ACATS42/SUPPORT
    local -a units=()
    mapfile -t units < <(cd "$support" && ls | LC_ALL=C sort |
                         LC_ALL=C awk '{ u = toupper($0) }
                                       u ~ /^F/ && u !~ /^FCNDECL/ && u ~ /\.(A|ADA)$/')
    LC_ALL=C awk -v foundations="${#units[@]}" '
        function root(name,   dot) { dot = index(name, "."); return dot ? substr(name, 1, dot - 1) : name }
        function note_dependence(file, name) {
            if (name != "" && !((file, name) in withed)) {
                withed[file, name] = 1
                withs[file] = withs[file] (withs[file] == "" ? "" : SUBSEP) name
            }
        }
        function close_clause(file,   names, n, i, name) {
            n = split(substr(clause, 1, index(clause, ";") - 1), names, ",")
            for (i = 1; i <= n; i++) {
                name = names[i]; gsub(/^[ \t]+|[ \t]+$/, "", name)
                if (name != "" && !((file, name) in withed)) {
                    withed[file, name] = 1
                    withs[file] = withs[file] (withs[file] == "" ? "" : SUBSEP) name
                }
            }
            collecting = 0
        }
        function sorted_withs(file, list,   n, i, j, held) {
            n = withs[file] == "" ? 0 : split(withs[file], list, SUBSEP)
            for (i = 2; i <= n; i++) {
                held = list[i]
                for (j = i - 1; j >= 1 && list[j] > held; j--) list[j + 1] = list[j]
                list[j + 1] = held
            }
            return n
        }
        function reach(file,   list, n, i) {
            n = sorted_withs(file, list)
            for (i = 1; i <= n; i++)
                if (list[i] in unit) visit(unit[list[i]])
                else if (root(list[i]) in unit) visit(unit[root(list[i])])
        }
        function visit(base) {
            if (base in seen) return
            seen[base] = 1
            reach(file_of[base])
            order[++ordered] = base
        }
        FNR == 1 {
            file++; collecting = 0
            base = FILENAME; sub(/.*\//, "", base); sub(/\.[^.]*$/, "", base); base = toupper(base)
            if (file <= foundations) { file_of[base] = file; path[base] = FILENAME; name_of[file] = base }
        }
        { text = $0; sub(/\r$/, "", text); sub(/--.*/, "", text); text = toupper(text) }
        collecting { clause = clause " " text; if (index(clause, ";")) close_clause(file); next }
        text ~ /^[ \t]*((LIMITED|PRIVATE)[ \t]+)*WITH([ \t]|$)/ {
            clause = text
            sub(/^[ \t]*((LIMITED|PRIVATE)[ \t]+)*WITH/, "", clause)
            collecting = 1
            if (index(clause, ";")) close_clause(file)
            next
        }
        file > foundations && match(text, /^[ \t]*/) && RLENGTH <= 3 {
            named = substr(text, RLENGTH + 1)
            if (sub(/^SEPARATE[ \t]*\(/, "", named)) {
                if (match(named, /^[A-Z][A-Z0-9_.]*/))
                    note_dependence(file, root(substr(named, 1, RLENGTH)))
                next
            }
            sub(/^PRIVATE[ \t]+/, "", named)
            if (!sub(/^(PACKAGE|PROCEDURE|FUNCTION)[ \t]+/, "", named)) next
            sub(/^BODY[ \t]+/, "", named)
            if (!match(named, /^[A-Z][A-Z0-9_.]*/)) next
            named = substr(named, 1, RLENGTH)
            if (index(named, ".")) note_dependence(file, root(named))
            next
        }
        file <= foundations && match(text, /^[ \t]*/) && RLENGTH <= 3 {
            declared = substr(text, RLENGTH + 1)
            sub(/^PRIVATE[ \t]+/, "", declared)
            if (!sub(/^(PACKAGE|PROCEDURE|FUNCTION)[ \t]+/, "", declared)) next
            sub(/^BODY[ \t]+/, "", declared)
            if (!match(declared, /^[A-Z][A-Z0-9_.]*/)) next
            declared = substr(declared, 1, RLENGTH)
            if (index(declared, substr(base, 1, 7)) != 1) next
            if (!(declared in unit)) unit[declared] = base
            if (!(root(declared) in unit)) unit[root(declared)] = base
        }
        END {
            for (test = foundations + 1; test <= file; test++) reach(test)
            for (i = 1; i <= ordered; i++) printf "%s\t%s\n", order[i], path[order[i]]
        }' ${units[@]+"${units[@]/#/$support/}"} "$@"
}

acats42_stage(){
    local chapter=$1 test=$2 dir=$3 key path base extension staged
    A42_SOURCES=() A42_FOUNDATIONS=() A42_OBJECTS=() A42_MAIN='' A42_SKIP='' A42_CHAPTER=$chapter
    A42_UNBUILT=''
    if [[ ${test:1:1} == X && " $ACATS42_UNCLAIMED_ANNEXES " == *" ${test:2:1} "* ]]; then
        A42_SKIP="Annex ${test:2:1} is not claimed, and an annex's tests apply only where it is"
        return 0
    fi
    cp "$TA_ROOT"/acats42-support/*.ada "$dir/"
    for key in $ACATS42_UNCLAIMED_ANNEXES; do
        staged=$(sed "s/^\( *Validating_Annex_$key *: *constant Boolean *:= *\)True/\1False/" "$dir/impdef.ada") &&
            printf '%s\n' "$staged" > "$dir/impdef.ada"
    done
    while IFS=$'\t' read -r key path; do
        base=${path##*/} extension=${path##*.}
        base=${base%.*} extension=${extension^^}
        base=${base^^}
        case $extension in
            FTN|CBL) acats42_foreign "$path" "$dir" "$base" "$extension" ;;
            C)       acats42_text "$path" "$dir/${base,,}.c" 0
                     ( cd "$dir" && "${TA_CC:-cc}" -c -w "${base,,}.c" -o "${base,,}.o" ) \
                         >"$dir/cc-$base.log" 2>&1 && A42_OBJECTS+=("${base,,}.o") ;;
            *)       staged=${base,,}.ada
                     acats42_text "$path" "$dir/$staged" "$([ "$extension" = TST ] && echo 1 || echo 0)"
                     A42_SOURCES+=("$staged")
                     if [ "$extension" = AM ] || [[ " ${ACATS42_LEGACY_MAINS//$'\n'/ } " == *" $base "* ]]
                     then A42_MAIN=$staged
                     fi ;;
        esac
    done < <(shopt -s nullglob nocaseglob
             for path in "$A42_TESTS/$chapter/$test"*; do
                 base=${path##*/} extension=${path##*.}
                 base=${base%.*}
                 case ${extension^^} in ADA|A|AM|AU|DEP|TST|C|FTN|CBL) ;; *) continue ;; esac
                 key=${base:7}
                 printf '%s\t%s\n' "${key:- }" "$path"
             done | LC_ALL=C sort -s -t$'\t' -k1,1)
    [ -n "$A42_SKIP" ] && return 0
    ((${#A42_SOURCES[@]})) || { A42_SKIP='only foreign-language files'; return 0; }
    [ -n "$A42_MAIN" ] || A42_MAIN=${A42_SOURCES[${#A42_SOURCES[@]} - 1]}
    while IFS=$'\t' read -r base path; do
        acats42_text "$path" "$dir/${base,,}.ada" 0
        A42_FOUNDATIONS+=("${base,,}.ada")
    done < <(cd "$dir" && acats42_foundations "${A42_SOURCES[@]}")
}

ACATS42_FOREIGN='FTN:Fortran:TA_FORTRAN:gfortran:f:-c -w -ffixed-form:-lgfortran -lm:
CBL:COBOL:TA_COBOL:cobc:cob:-c -w -fimplicit-init -fbinary-byteorder=native:-lcob:s/PIC S9999 /PIC S9(9) /'
acats42_foreign(){
    local path=$1 dir=$2 base=$3 extension=$4 kind language variable tool suffix flags libraries alteration compiler
    while IFS=: read -r kind language variable tool suffix flags libraries alteration; do
        [ "$kind" = "$extension" ] || continue
        compiler=${!variable:-$tool}
        if ! command -v "$compiler" >/dev/null 2>&1; then
            A42_UNBUILT="its $language part needs a $language compiler ($tool on PATH, or $variable naming one)"
            return 0
        fi
        acats42_text "$path" "$dir/${base,,}.$suffix" 0
        [ -z "$alteration" ] || { sed "$alteration" "$dir/${base,,}.$suffix" >"$dir/${base,,}.altered" &&
                                  mv "$dir/${base,,}.altered" "$dir/${base,,}.$suffix"; }
        ( cd "$dir" && "$compiler" $flags "${base,,}.$suffix" -o "${base,,}.o" ) >"$dir/cc-$base.log" 2>&1 &&
            A42_OBJECTS+=("${base,,}.o" $libraries)
    done <<< "$ACATS42_FOREIGN"
}

acats42_compile(){
    ( cd "$1" && timed compile "$ADA83" $TA_TARGET_FLAG -ada22 -w --ir "$2" -o "${2%.ada}.ll" ) \
        >"$1/c-$2.log" 2>&1
}

acats42_build(){
    local dir=$1
    local -a order=(${A42_FOUNDATIONS[@]+"${A42_FOUNDATIONS[@]}"} "${A42_SOURCES[@]}")
    if ((${#A42_OBJECTS[@]}))
    then build_program "$dir" program -ada22 --gnat -w "${order[@]}" -largs "${A42_OBJECTS[@]}" -cargs
    else build_program "$dir" program -ada22 -w "${order[@]}"
    fi
}

acats42_library_build(){
    local dir=$1 file added
    local -a files=(${A42_FOUNDATIONS[@]+"${A42_FOUNDATIONS[@]}"} "${A42_SOURCES[@]}") named=() current=()
    for file in "${files[@]}"; do acats42_compile "$dir" "$file" || return 1; done
    ( cd "$dir" && LC_ALL=C awk '/^U / && ++compiled[toupper($2)] > 1 { again = 1 } END { exit !again }' \
          "${files[@]/%.ada/.ali}" ) || return 1
    while :; do
        mapfile -t named < <(cd "$dir" && LC_ALL=C awk '
            /^U / { split($2, unit, "%"); provided[tolower(unit[1])] = 1 }
            /^W / { split($2, unit, "%"); withed[tolower(unit[1])] = 1 }
            END {
                for (name in withed)
                    if (!(name in provided)) { gsub(/\./, "-", name); print name ".ada" }
            }' "${files[@]/%.ada/.ali}")
        added=0
        for file in ${named[@]+"${named[@]}"}; do
            [ -f "$dir/$file" ] || continue
            acats42_compile "$dir" "$file" || return 1
            files+=("$file") added=1
        done
        ((added)) || break
    done
    mapfile -t current < <(cd "$dir" && LC_ALL=C awk '
        FNR == 1 { file++; fragment[file] = FILENAME; sub(/\.ali$/, ".ll", fragment[file]) }
        /^U / {
            unit = toupper($2)
            provider[unit] = file
            units[file] = units[file] " " unit
            if ($0 ~ / SB( |$)/) subunit[unit] = 1
        }
        function replaced(unit, file,   parent) {
            if (provider[unit] > file) return 1
            if (!(unit in subunit)) return 0
            parent = unit
            sub(/%.*/, "", parent)
            if (!sub(/\.[^.]*$/, "%B", parent)) return 0
            return replaced(parent, file)
        }
        END {
            for (file = 1; file in fragment; file++) {
                count = split(units[file], list, " ")
                kept = count == 0
                for (i = 1; i <= count; i++) if (!replaced(list[i], file)) kept = 1
                if (kept) print fragment[file]
            }
        }' "${files[@]/%.ada/.ali}")
    if ((${#A42_OBJECTS[@]}))
    then ( cd "$dir" && timed compile "$ADA83" $TA_TARGET_FLAG -ada22 --gnat -w "${current[@]}" \
               -largs "${A42_OBJECTS[@]}" -cargs -o program ) >"$dir/link.log" 2>&1 || return 1
    else ( cd "$dir" && timed compile "$ADA83" $TA_TARGET_FLAG -ada22 -w "${current[@]}" -o program ) \
             >"$dir/link.log" 2>&1 || return 1
    fi
    PROGRAM=$dir/program
    [ ! -f "$PROGRAM.exe" ] || PROGRAM=$PROGRAM.exe
    [ -x "$PROGRAM" ]
}

acats42_companions(){
    local dir=$1 test=$2 writer
    for writer in $(cat "${A42_SOURCES[@]/#/$dir/}" |
                    grep -oiE 'legal_file_name[ ]*\([^)]*"[a-z][a-z0-9]{6}"' |
                    grep -oiE '"[a-z0-9]+"' | tr -d '"' | tr '[:lower:]' '[:upper:]' | sort -u); do
        [ "$writer" != "$test" ] && compgen -G "$A42_TESTS/$A42_CHAPTER/$writer*" >/dev/null || continue
        mkdir -p "$dir/$writer"
        ( acats42_stage "$A42_CHAPTER" "$writer" "$dir/$writer" && [ -z "$A42_SKIP" ] &&
              acats42_build "$dir/$writer" && cd "$dir" && timed run $TA_EMULATOR "$PROGRAM" ) \
            >"$dir/$writer.log" 2>&1 || :
    done
}

acats42_judge_illegal(){
    local dir=$1 file rc rejected=''
    for file in ${A42_FOUNDATIONS[@]+"${A42_FOUNDATIONS[@]}"}; do
        rc=0
        acats42_compile "$dir" "$file" || rc=$?
        crashed "$dir/c-$file.log" "$rc" || continue
        judged fail "$(compile_cause "$dir/c-$file.log" "$rc") [foundation $file]"
        return
    done
    : > "$dir/compile.log"
    for file in "${A42_SOURCES[@]}"; do
        rc=0
        acats42_compile "$dir" "$file" || rc=$?
        cat "$dir/c-$file.log" >> "$dir/compile.log"
        if crashed "$dir/c-$file.log" "$rc"; then
            judged fail "$(compile_cause "$dir/c-$file.log" "$rc") [$file]"
            return
        fi
        [ "$rc" -eq 0 ] || rejected=yes
    done
    [ -n "$rejected" ] || { judged fail "accepted: compiled, and it must be rejected"; return; }
    acats42_special_units > "$dir/units"
    judge_markers "$dir/compile.log" '' "$dir/units" "${A42_SOURCES[@]/#/$dir/}"
}

acats42_special_units(){
    [ -f "$ACATS42/SUPPORT/SPECIAL.A" ] || return 0
    LC_ALL=C awk '
        /Source_Name *=>/ { name = $0; sub(/^[^"]*"/, "", name); sub(/[. ].*/, "", name); name = tolower(name) ".ada" }
        /Start_Line *=>/  { first = $0; gsub(/[^0-9]/, "", first) }
        /End_Line *=>/    { last = $0; gsub(/[^0-9]/, "", last); print name, first, last }' "$ACATS42/SUPPORT/SPECIAL.A"
}

acats42_errors_only_at(){
    local dir=$1 marks=$2
    shift 2
    LC_ALL=C awk -v reported="$dir/compile.log" -v marks="$marks" '
           BEGIN {
               while ((getline entry < reported) > 0)
                   if (match(entry, /^[^ :]+:[0-9]+:[0-9]+: error:/)) {
                       split(entry, part, ":"); sub(/.*\//, "", part[1])
                       errors++; error_file[errors] = part[1]; error_line[errors] = part[2] + 0
                   }
           }
           FNR == 1 { base = FILENAME; sub(/.*\//, "", base) }
           { upper = toupper($0) }
           upper ~ /^[ \t]*--/ { next }
           upper ~ marks { marked[base, FNR] = 1; found++ }
           END {
               if (!errors || !found) exit 1
               for (i = 1; i <= errors; i++)
                   if (!((error_file[i], error_line[i]) in marked) &&
                       !((error_file[i], error_line[i] - 1) in marked) &&
                       !((error_file[i], error_line[i] + 1) in marked)) exit 1
           }' "$@"
}

acats42_refused(){
    local dir=$1 test=$2 sources
    sources=("${A42_SOURCES[@]/#/$dir/}")
    if acats42_errors_only_at "$dir" 'N/A[ \t]*=>[ \t]*ERROR|ANX-C[ \t]+RQMT' "${sources[@]}"; then
        judged not-applicable "refused only at an N/A => ERROR or ANX-C RQMT line: $(first_problem "$dir/compile.log")"
    elif acats42_errors_only_at "$dir" 'PRAGMA[ \t]+(IMPORT|EXPORT|CONVENTION)[ \t]*\([ \t]*(FORTRAN|COBOL)[ \t]*,' \
             "${sources[@]}"; then
        judged not-applicable "refused only where a pragma names convention Fortran or COBOL: $(first_problem "$dir/compile.log")"
    elif [ -n "$A42_UNBUILT" ] && ! grep -qE '^[^ :]+:[0-9]+:[0-9]+: error:' "$dir/compile.log"; then
        judged unavailable "$A42_UNBUILT"
    elif acats42_errors_only_at "$dir" '--[ \t]*OPTIONAL[ \t]+ERROR' "${sources[@]}"; then
        judged pass "OPTIONAL_REJECT: refused only at an OPTIONAL ERROR line: $(first_problem "$dir/compile.log")"
    elif [[ $test == E* ]] && cat "${sources[@]}" |
             grep -qE 'PASSED => ERROR|IN THIS CASE RECOMPILATION IS|SHOULD NOT BE LINKABLE'; then
        judged pass "COMPILE_REJECT documented: $(first_problem "$dir/compile.log")"
    elif [[ $test == E* ]] && cat "${sources[@]}" |
             grep -qE 'N/A => ERROR|NON-APPLICABLE IF THE INSTANTIATION'; then
        judged not-applicable "the test sanctions the rejection: $(first_problem "$dir/compile.log")"
    elif ! grep -qE '^[^ :]+:[0-9]+:[0-9]+: error:' "$dir/compile.log"; then
        judged fail "link failed: $(first_problem "$dir/compile.log")"
    fi
}

acats42_run_setting(){
    LC_ALL=C awk -v test="$A42_CHAPTER/$1" -v setting="$2" \
        '$1 == test && $2 == setting { print $3; exit }' "$TA_ROOT/acats42-support/run-environment"
}

acats42_judge_program(){
    local dir=$1 test=$2 line bound
    if ! acats42_build "$dir"; then
        refused || return
        if ! acats42_library_build "$dir"; then
            acats42_refused "$dir" "$test"
            return
        fi
    fi
    acats42_companions "$dir" "$test"
    bound=$(acats42_run_setting "$test" address-space)
    if [ -n "$bound" ] && [ -z "$TA_EMULATOR" ]
    then run_program "$dir" sh -c "ulimit -v $bound 2>/dev/null; exec ./${PROGRAM##*/}"
    else run_program "$dir" "./${PROGRAM##*/}"
    fi
    if timed_out "$RUN_RC"; then
        judged fail "timeout after ${TA_T_RUN:-?} s: the run"
    elif [[ $test == E* ]]; then
        if grep -q 'TENTATIVELY PASSED' "$dir/run.log"; then judged pass 'INSPECT: TENTATIVELY PASSED'
        elif grep -q PASSED "$dir/run.log" && ! grep -q FAILED "$dir/run.log"; then judged pass PASSED
        elif grep -q FAILED "$dir/run.log"; then judged fail "reported FAILED: $(clip 140 "$(grep -m1 FAILED "$dir/run.log")")"
        else judged fail "no verdict: exit $RUN_RC: $(last_line "$dir/run.log")"
        fi
    elif [[ $test == CZ* ]] && acats42_annex_c "$dir/run.log" "$test"; then
        :
    elif [[ $test == CZ* ]]; then
        line=$(grep -E "^(====|\\*\\*\\*\\*|\\+\\+\\+\\+|!!!!) $test " "$dir/run.log" | tail -1 | cut -c1-120)
        case $line in
            *PASSED*)         judged pass "$line" ;;
            *NOT-APPLICABLE*) judged not-applicable "$line" ;;
            *)                judged fail "output differs: CZ final result: ${line:-$(last_line "$dir/run.log")}" ;;
        esac
    else
        judge_output "$dir"
        [[ $test != A* || $J_DETAIL != 'no verdict:'* ]] || judged pass 'RAN to exit 0'
    fi
}

acats42_annex_c(){
    local log=$1 test=$2 verdict detail
    local -a samples=()
    shopt -s nullglob nocaseglob
    samples=("$ACATS42"/DOCS/UG-C*.HTM)
    shopt -u nullglob nocaseglob
    ((${#samples[@]})) || return 1
    IFS=$'\t' read -r verdict detail < <(LC_ALL=C awk -v run_file=$((${#samples[@]} + 1)) -v test="$test" \
                                              -v unclaimed="$ACATS42_UNCLAIMED_ANNEXES" '
        function decode(text) {
            gsub(/<[^>]*>/, "", text)
            gsub(/&nbsp;/, " ", text); gsub(/&lt;/, "<", text); gsub(/&gt;/, ">", text)
            gsub(/&quot;/, "\"", text); gsub(/&amp;/, "\\&", text)
            return text
        }
        function kind_of(line) {
            if (line ~ /^(,\.,\.|----|====|\*\*\*\*|\+\+\+\+|!!!!) /) return substr(line, 1, 4)
            if (line ~ /^   [-*+!] /) return substr(line, 4, 1)
            return ""
        }
        function add(side, line,   kind) {
            sub(/[ \t\r]+$/, "", line)
            if (line == "") return
            kind = kind_of(line)
            if (kind == "" && count[side]) { text[side, count[side]] = text[side, count[side]] " " line; return }
            count[side]++; kinds[side, count[side]] = kind; text[side, count[side]] = line
        }
        function exact(kind) { return kind ~ /^(\*|\*\*\*\*|====|\+\+\+\+|!!!!)$/ }
        function annex_status(line) { return match(line, /Annex [C-H] validation:/) ? substr(line, RSTART, 7) : "" }
        function plain(line) { gsub(/ +/, " ", line); sub(/^ /, "", line); return line }
        function claim(sample, i,   line, annex) {
            line = plain(text[sample, i])
            if (kinds[sample, i] != "+" || !match(line, / Annex [A-Z] not supported\.$/)) return
            annex = substr(line, RSTART + 7, 1)
            if (index(unclaimed, annex)) return
            kinds[sample, i] = "*"; text[sample, i] = "*" substr(line, 2, RSTART - 2) "."
        }
        function compare(sample, run,   i) {
            if (count[sample] != count[run]) { why = "it reports " count[run] " messages, the sample " count[sample]; return 0 }
            for (i = 1; i <= count[run]; i++) {
                claim(sample, i)
                if (kinds[sample, i] != kinds[run, i]) { why = "message " i " is \"" plain(text[run, i]) "\" where the sample has \"" plain(text[sample, i]) "\""; return 0 }
                if (kinds[run, i] == ",.,." ) {
                    split(plain(text[run, i]), a, " "); split(plain(text[sample, i]), b, " ")
                    if (a[2] != b[2]) { why = "message " i " names " a[2] " where the sample names " b[2]; return 0 }
                } else if (exact(kinds[run, i]) && plain(text[run, i]) != plain(text[sample, i])) {
                    why = "message " i " is \"" plain(text[run, i]) "\" where the sample has \"" plain(text[sample, i]) "\""; return 0
                }
            }
            return 1
        }
        FNR == 1 { file++; inside = 0; held = "" }
        file < run_file {
            line = $0; sub(/\r$/, "", line)
            if (!inside) {
                at = index(line, "<div class=\"Examples\">")
                if (!at) next
                inside = 1; line = substr(line, at)
            }
            closing = index(line, "</div>")
            if (closing) line = substr(line, 1, closing - 1)
            held = held line
            if (closing) inside = 0
            n = split(held, parts, /<BR>/)
            for (i = 1; i < n || (i == n && !inside); i++) add("s" file, decode(parts[i]))
            held = inside ? parts[n] : ""
            next
        }
        { add("run", $0) }
        END {
            for (f = 1; f < run_file; f++) {
                named = 0
                for (i = 1; i <= count["s" f]; i++) if (index(text["s" f, i], " " test " ")) named = 1
                if (!named) continue
                samples++
                if (compare("s" f, "run")) { print "pass\tAnnex C: the output matches its sample in the user guide"; exit }
                reason = why
            }
            if (!samples) print "none"
            else print "fail\toutput differs: Annex C: " reason
        }
        ' "${samples[@]}" "$log")
    [ "$verdict" = pass ] || [ "$verdict" = fail ] || return 1
    judged "$verdict" "$detail"
}

acats42_judge_unlinkable(){
    local dir=$1 file rc unit bound=''
    for file in ${A42_FOUNDATIONS[@]+"${A42_FOUNDATIONS[@]}"} "${A42_SOURCES[@]}"; do
        rc=0
        acats42_compile "$dir" "$file" || rc=$?
        if crashed "$dir/c-$file.log" "$rc"; then
            judged fail "$(compile_cause "$dir/c-$file.log" "$rc") [$file]"
            return
        fi
        [ "$rc" -eq 0 ] || { judged pass "COMPILE_REJECT $file: $(first_problem "$dir/c-$file.log")"; return; }
    done
    unit=${A42_MAIN%.ada}
    for unit in $([[ ${unit:6:1} == [[:alpha:]] ]] && echo "${unit}m") "$unit"; do
        rc=0
        ( cd "$dir" && timed compile "$ADA83" -ada22 --bind . "$unit" ) >"$dir/bind.log" 2>&1 || rc=$?
        grep -qiE 'no unit|not found' "$dir/bind.log" && continue
        bound=$unit
        break
    done
    if [ -n "$bound" ] && [ "$rc" -ne 0 ] && ! crashed "$dir/bind.log" "$rc"; then
        judged pass "BIND_REJECT: $(first_problem "$dir/bind.log")"
        return
    fi
    if ! acats42_build "$dir"; then
        ! refused || judged pass "LINK_REJECT: ${J_DETAIL#*: }"
        return
    fi
    run_program "$dir" "./${PROGRAM##*/}"
    if [ "$RUN_RC" -eq 0 ]; then judged fail "ran: linked and ran to exit 0, and it must not: $(last_line "$dir/run.log")"
    elif timed_out "$RUN_RC"; then judged fail "ran: linked and ran until the ${TA_T_RUN:-run} s cap, and it must not"
    else judged pass "EXEC_BLOCKED: exit $RUN_RC: $(last_line "$dir/run.log")"
    fi
}

acats42_partitions(){
    [ ! -f "$TA_ROOT/acats42-support/partitions" ] ||
        awk -v test="$1" '$1 == test { for (i = 2; i <= NF; i++) print $i; exit }' \
            "$TA_ROOT/acats42-support/partitions"
}

acats42_partition_report(){
    if grep -q FAILED "$1"; then echo failed
    elif grep -q 'TENTATIVELY PASSED' "$1"; then echo tentative
    elif grep -q 'NOT-APPLICABLE' "$1"; then echo inapplicable
    elif grep -q PASSED "$1"; then echo passed
    elif grep -q 'Unhandled exception: PROGRAM_ERROR' "$1"; then echo raised
    else echo silent
    fi
}

acats42_judge_partitions(){
    local dir=$1 test=$2 word name file report rc index=0 all='' distinct
    shift 2
    local -a named=() only=() built=() started=() reporting=()
    local -a foundations=(${A42_FOUNDATIONS[@]+"${A42_FOUNDATIONS[@]}"})
    for word; do
        if [[ $word == seconds=* ]]; then
            local TA_T_RUN=${word#seconds=}
            continue
        elif [[ $word == \(*\) ]]; then
            word=${word:1:${#word}-2}
        else
            name=${word%%=*}
            built+=("$name") only+=(--only-partition "$name")
            if [[ $word == *=:* ]]; then started+=("($name)"); else started+=("$name") reporting+=("$name"); fi
        fi
        named+=(--partition "$word")
    done
    if [[ $test == L* ]]; then
        for file in "${A42_SOURCES[@]}"; do
            name=${built[index]}
            index=$((index + 1))
            compiled "$dir" -ada22 -w "${foundations[@]}" "$file" "${named[@]}" \
                     --only-partition "$name" -o program && continue
            ! refused || ((index == 1)) ||
                judged pass "INCONSISTENT: partition $name is not created: ${J_DETAIL#*: }"
            return
        done
    else
        ((${#built[@]} * 2 < ${#named[@]})) || only=()
        compiled "$dir" -ada22 -w "${foundations[@]}" "${A42_SOURCES[@]}" "${named[@]}" \
                 "${only[@]}" -o program || return
    fi
    for name in "${built[@]}"; do
        [ -x "$dir/program.${name,,}" ] ||
            { judged fail "link failed: the compile exited 0 and wrote no program.${name,,}"; return; }
    done
    run_partitions "$dir" program "${started[@]}"
    for name in "${reporting[@]}"; do
        rc=$(partition_status "$dir" "$name")
        report=$(acats42_partition_report "$dir/$name.log")
        if timed_out "${rc:-0}"; then
            judged fail "timeout after ${TA_T_RUN:-?} s: partition $name"
            return
        elif [ "$report" = failed ]; then
            judged fail "reported FAILED: partition $name: $(clip 140 "$(grep -m1 FAILED "$dir/$name.log")")"
            return
        fi
        all+=" $report"
    done
    distinct=$(for name in "${reporting[@]}"; do
                   sed -n 's/^ *! .*[Pp]artition is: *\(-\{0,1\}[0-9][0-9]*\).*/\1/p' "$dir/$name.log"
               done | sort -u | wc -l)
    case $test:$all in
        L*:*raised*)
            if [[ $all == *silent* || $all == *inapplicable* ]]
            then judged fail "output differs: INCONSISTENT in one partition only, and another reports nothing:$all"
            else judged pass "PROGRAM_ERROR at elaboration:$all"
            fi ;;
        *silent*|*raised*)
            judged fail "no verdict:$all: $(last_line "$dir/${reporting[0]}.log")" ;;
        *inapplicable*)
            judged not-applicable "${all# }" ;;
        L*:*tentative*)
            judged fail "error missed: the inconsistency is not detected:$all" ;;
        *tentative*)
            if [ "$distinct" -eq "${#reporting[@]}" ]
            then judged pass "TENTATIVELY PASSED, and the $distinct numbers left to compare differ"
            else judged fail "output differs: the ${#reporting[@]} partitions leave $distinct numbers to compare, not one each"
            fi ;;
        *)  judged pass "PASSED by every partition:$all" ;;
    esac
}

item_acats42(){
    local test=${1##*/} dir=$ITEM_DIR
    local -a partitions=()
    if ! acats42_corpus; then
        row "${A42_SUITE:-acats42}" corpus unavailable "no ACATS 4.2A corpus here; restore tests.zip, set TA_ACATS42 or pass --acats42 DIR"
        return
    fi
    if [ ! -f "$TA_ROOT/acats42-support/report.ada" ]; then
        row "${A42_SUITE:-acats42}" support unavailable "acats42-support/ is not here; tests.zip holds it, and ./test.sh unpack restores it"
        return
    fi
    acats42_stage "${1%%/*}" "$test" "$dir"
    mapfile -t partitions < <(acats42_partitions "$test")
    if [ -n "$A42_SKIP" ]; then
        judged not-applicable "$A42_SKIP"
    elif ((${#partitions[@]})); then
        acats42_judge_partitions "$dir" "$test" "${partitions[@]}"
    else
        case $test in
            B*) acats42_judge_illegal "$dir" ;;
            L*) acats42_judge_unlinkable "$dir" ;;
            *)  acats42_judge_program "$dir" "$test" ;;
        esac
    fi
    row "${A42_SUITE:-acats42}" "$1" "$J_VERDICT" "$J_DETAIL"
}

scripted(){
    case $1 in
        debug|project|gameplay) return 0 ;;
        repro)                  [ -f "$TA_ROOT/repro/$2/run.sh" ] ;;
        *)                      return 1 ;;
    esac
}

save_logs(){
    local suite=$1 dir=$2 name target f
    while IFS=$'\t' read -r _ name _ _; do
        target=$TA_LOGS/$suite/$name.log
        mkdir -p "$(dirname -- "$target")"
        for f in "$dir.log" "$dir"/*.log; do
            [ -s "$f" ] || continue
            printf '==> %s <==\n' "${f##*/}"
            tail -n 400 "$f"
        done > "$target"
    done < <(awk -F'\t' '$3 == "fail" || $3 == "open"' "$dir.rows")
}

work_leaf(){
    if [ ${#1} -le 64 ]
    then printf '%s\n' "$1"
    else printf '%s-%s\n' "${1:0:48}" "$(printf '%s' "$1" | cksum | cut -d' ' -f1)"
    fi
}

run_item(){
    local suite=${1%%:*} name=${1#*:} started rc=0 rows
    started=$(now_ms)
    ITEM_DIR=$TA_WORK/$suite/$(work_leaf "$name") TA_SUITE=$suite
    TA_ROWS=$ITEM_DIR.rows
    export ITEM_DIR TA_SUITE TA_ROWS
    read -r TA_T_COMPILE TA_T_RUN TA_T_ITEM <<<"$(timeout_for "$suite" all)"
    export TA_T_COMPILE TA_T_RUN TA_T_ITEM
    rm -rf "$ITEM_DIR"
    mkdir -p "$ITEM_DIR"
    : > "$TA_ROWS"
    if [ -n "$TA_EMULATOR" ] && scripted "$suite" "$name"
    then row "$suite" "$name" not-applicable "a scripted test runs on the host, not on $TA_TARGET"
    elif declare -F "item_$suite" >/dev/null
    then "item_$suite" "$name" >"$ITEM_DIR.log" 2>&1 || rc=$?
    else row "$suite" "$name" fail "harness: no suite named $suite"
    fi
    [ -s "$TA_ROWS" ] || [ "$suite" = acats ] ||
        row "$suite" "$name" fail "harness: no verdict (the item exited $rc)"
    rows=$(<"$TA_ROWS")
    [ -z "$rows" ] || printf '%s\n' "$rows"
    [ "$suite" = acats ] || [ -z "${TA_LOGS:-}" ] || save_logs "$suite" "$ITEM_DIR"
    [ "${KEEP_WORK:-0}" = 1 ] || rm -rf "$ITEM_DIR" "$ITEM_DIR.rows" "$ITEM_DIR.log"
    [ -z "${TA_PROGRESS:-}" ] || printf '%s\t%s/%s\n' "$(( $(now_ms) - started ))" "$suite" "$name" >> "$TA_PROGRESS"
    return 0
}


[ "${BASH_SOURCE[0]}" = "$0" ] || return 0

[ -z "${ADA83:-}" ] || ADA83=$(abspath "$ADA83")
[ -z "${BASELINE:-}" ] || BASELINE=$(abspath "$BASELINE")
[ -z "${TSV_DIR:-}" ] || TSV_DIR=$(abspath "$TSV_DIR")
cd "$HERE"

NO_ANIMATE=${NO_ANIMATE:-0} NO_COLOUR=${NO_COLOUR:-0} KEEP_WORK=${KEEP_WORK:-0}
SLOWEST=${SLOWEST:-12}

animated=0; [ -t 2 ] && [ "$NO_ANIMATE" != 1 ] && animated=1
if [ $animated = 1 ] && exec 9>/dev/tty 2>/dev/null; then :; else exec 9>/dev/null; animated=0; fi
if [ -t 1 ] && [ "$NO_COLOUR" != 1 ]
then BOLD=$'\033[1m' DIM=$'\033[2m' GOOD=$'\033[32m' BAD=$'\033[31m' OFF=$'\033[0m'
else BOLD='' DIM='' GOOD='' BAD='' OFF=''
fi
if [ -t 1 ] && [ "${PLAIN:-0}" != 1 ]
then TEXT_MODE=text BAR_FULL='█' BAR_EMPTY='·' RULE_GLYPH='─' DASH='—'
else TEXT_MODE=plain BAR_FULL='#' BAR_EMPTY='.' RULE_GLYPH='-' DASH='--'
fi

hide_cursor(){ [ $animated = 1 ] && printf '\033[?25l' >&9; return 0; }
show_cursor(){ [ $animated = 1 ] && printf '\033[?25h' >&9; return 0; }

BLOCKS=("" "▏" "▎" "▍" "▌" "▋" "▊" "▉")

bar(){
    local fill=$1 width=$2 out='' whole part i
    whole=${fill%.*}
    part=$(awk -v f="$fill" -v w="$whole" 'BEGIN{printf "%d",(f-w)*8}')
    for ((i = 0; i < whole && i < width; i++)); do out+=$BAR_FULL; done
    [ "$TEXT_MODE" = text ] && [ "$whole" -lt "$width" ] && [ "$part" -gt 0 ] &&
        { out+=${BLOCKS[$part]}; whole=$((whole+1)); }
    for ((i = whole; i < width; i++)); do out+=$BAR_EMPTY; done
    printf '%s' "$out"
}

scaled(){ awk -v v="$1" -v m="$2" -v w="$3" 'BEGIN{printf "%.3f",(m>0?v/m:0)*w}'; }

progress(){
    [ $animated = 1 ] || return 0
    printf '\r\033[2K  %s%s%s %3d%%  %s%s%s' "$DIM" "$(bar "$(scaled "$1" "$2" 32)" 32)" "$OFF" \
        "$(awk -v d="$1" -v t="$2" 'BEGIN{printf "%d",(t>0?d*100/t:0)}')" "$DIM" "$3" "$OFF" >&9
}

clear_line(){ [ $animated = 1 ] && printf '\r\033[2K' >&9; return 0; }

PULSE=''
PULSE_FRAMES=('◦' '◌' '◍' '◎')
pulse(){
    [ $animated = 1 ] || return 0
    ( i=0; while :; do
        printf '\r\033[2K  %s%s %s%s' "$DIM" "${PULSE_FRAMES[(i/2)%4]}" "$1" "$OFF" >&9
        i=$((i+1)); sleep 0.12
      done ) & PULSE=$!
}
reap(){ kill "$1" 2>/dev/null || true; wait "$1" 2>/dev/null || true; }

pulse_stop(){ [ -n "$PULSE" ] && { reap "$PULSE"; PULSE=''; clear_line; }; return 0; }

heading(){
    printf '\n  %s%s%s\n' "$BOLD" "$1" "$OFF"
    [ $# -gt 1 ] && printf '  %s%s%s\n' "$DIM" "$2" "$OFF"
    printf '\n'
}
rule(){
    local line='' i
    for ((i = 0; i < ${1:-64}; i++)); do line+=$RULE_GLYPH; done
    printf '  %s%s%s\n' "$DIM" "$line" "$OFF"
}
die(){ pulse_stop; show_cursor; echo "$SELF: $*" >&2; exit 1; }

pct(){ ((${2:-0}>0)) && printf %d "$((100*$1/$2))" || printf 0; }

pm(){ case $1 in x) printf '%14s' 'x' ;; *) printf '%8s ±%-5s' "$1" "$2" ;; esac; }
spread(){ case $1 in x|'') printf '%6s' '' ;; *) awk -v r="$1" 'BEGIN{printf (r>=5)?"  !%3.0f%%":"  ±%3.0f%%", r}' ;; esac; }
ratio(){ case "$1$2" in *x*) printf '%7s' '-' ;; *) awk -v a="$1" -v b="$2" 'BEGIN{if(b+0==0)printf "%7s","-";else printf "%7.2f",a/b}' ;; esac; }
change(){ case "$1$2" in *x*) printf '%9s' '-' ;; *) awk -v n="$1" -v o="$2" 'BEGIN{if(o+0==0)printf "%9s","-";else printf "%+8.1f%%",(n-o)*100/o}' ;; esac; }

verdict(){
    case "$1$2" in *x*) return ;; esac
    local w; w=$(awk -v n="$1" -v o="$2" -v a="$3" -v b="$4" 'BEGIN{
        c=(n-o)*100/o; e=(a>b?a:b); print (c<-e)?"faster":((c>e)?"slower":"level") }')
    case $w in faster) printf '%sfaster%s' "$GOOD" "$OFF" ;;
               slower) printf '%sslower%s' "$BAD" "$OFF" ;;
               *)      printf '%slevel%s'  "$DIM" "$OFF" ;; esac
}

speedup(){ awk -v a="$1" -v g="$2" 'BEGIN{
    if (a+0<=0||g+0<=0) exit
    if (g>a) printf "%.1fx faster", g/a; else if (a>g) printf "%.1fx slower", a/g; else printf "level" }'; }

stats(){
    awk '{ v[++n] = $1 + 0 }
         END{ if (n == 0) { printf "x x 0"; exit }
              for (i = 1; i <= n; i++)
                  for (j = i + 1; j <= n; j++)
                      if (v[j] < v[i]) { h = v[i]; v[i] = v[j]; v[j] = h }
              med = (n % 2) ? v[(n + 1) / 2] : (v[n / 2] + v[n / 2 + 1]) / 2
              for (i = 1; i <= n; i++) { d[i] = v[i] - med; if (d[i] < 0) d[i] = -d[i] }
              for (i = 1; i <= n; i++)
                  for (j = i + 1; j <= n; j++)
                      if (d[j] < d[i]) { h = d[i]; d[i] = d[j]; d[j] = h }
              mad = (n % 2) ? d[(n + 1) / 2] : (d[n / 2] + d[n / 2 + 1]) / 2
              printf "%.3f %.3f %d", med, mad, n }' "$1"
}

loadavg(){
    if [ -r /proc/loadavg ]
    then cut -d' ' -f1 </proc/loadavg
    else uptime 2>/dev/null | sed 's/.*average[s]*: *//;s/[, ].*//'; fi
}

LOAD_PEAK=0 LOAD_LAST=0 LOAD_WATCHED=0 LOAD_SAMPLES=''
load_watch_start(){
    [ -n "$LOAD_SAMPLES" ] || return 0
    ( while :; do loadavg; sleep 2; done > "$LOAD_SAMPLES" 2>/dev/null ) &
    LOAD_WATCH=$!
}
load_watch_stop(){
    local pk
    LOAD_LAST=0
    [ -n "${LOAD_WATCH:-}" ] || return 0
    reap "$LOAD_WATCH"; LOAD_WATCH=''
    pk=$(sort -g "$LOAD_SAMPLES" 2>/dev/null | tail -1); [ -n "$pk" ] || pk=0
    LOAD_LAST=$pk LOAD_WATCHED=1
    awk -v p="$pk" -v m="$LOAD_PEAK" 'BEGIN{exit !(p+0 > m+0)}' && LOAD_PEAK=$pk
    return 0
}

cleanup(){
    pulse_stop
    show_cursor
    if [ -n "${TA_WORK:-}" ]; then
        if [ "$KEEP_WORK" = 1 ]
        then printf '  %swork kept in %s%s\n' "$DIM" "$TA_WORK" "$OFF" >&2
        else rm -rf "$TA_WORK"
        fi
    fi
    [ -n "${ITEMS:-}" ] && rm -f "$ITEMS"
    [ -n "${BENCH_WORK:-}" ] && [ "$KEEP_WORK" != 1 ] && rm -rf "$BENCH_WORK"
    return 0
}
trap cleanup EXIT
trap 'show_cursor; exit 130' INT

elapsed(){
    local ms=$(( $(now_ms) - START_MS ))
    printf '%d.%03d' $((ms / 1000)) $((ms % 1000))
}

build_compiler(){
    if [[ $TA_HOST == windows ]] && [[ -f make.bat ]] && command -v cmd.exe >/dev/null; then
        timed "$BUILD_TIMEOUT" cmd.exe //c .\\make.bat
    elif command -v make >/dev/null; then
        timed "$BUILD_TIMEOUT" make -s ta
    else
        echo "$SELF: no 'make' to build the compiler with" >&2
        echo "         Windows: run make.bat, then start this script again" >&2
        return 1
    fi
}

gather_files(){
    local f=$1 n=$2
    COMPILE_FILES=("$f")
    if [[ $n =~ ^(.*[a-z])([0-9])m$ ]]; then
        local base=${BASH_REMATCH[1]} g
        local -a family=()
        for g in "acats/$base"[0-9].ada "acats/$base"[0-9]m.ada "acats/$base"[a-z].ada; do
            [[ -f $g ]] && family+=("$g")
        done
        if ((${#family[@]} > 1)); then
            mapfile -t family < <(printf '%s\n' "${family[@]}" | sort)
            COMPILE_FILES=("${family[@]}")
        fi
    fi
}

compile_set(){
    local n=$1 part pn
    local lib=$RESULTS_DIR/$n.lib
    mkdir -p "$lib"
    MAIN_LL=""
    LINK_FRAGMENTS=()
    COMPILE_FAILED="" COMPILE_RC=0
    for part in "${COMPILE_FILES[@]}"; do
        pn=$(basename "$part" .ada)
        COMPILE_RC=0
        timed "$COMPILE_TIMEOUT" "$ADA83" $TA_TARGET_FLAG -ada83 --ir "$part" -o "$lib/$pn.ll" \
            >/dev/null 2>"$LOGS_DIR/$n.err" || COMPILE_RC=$?
        if ((COMPILE_RC != 0)); then
            if [[ $pn == "$n" ]]; then
                COMPILE_FAILED=$pn
                return 1
            fi
            continue
        fi
        if [[ $pn == "$n" ]]; then
            MAIN_LL=$lib/$pn.ll
        else
            LINK_FRAGMENTS+=("$lib/$pn.ll")
        fi
    done
    [[ -n $MAIN_LL ]] || MAIN_LL=$lib/$(basename "${COMPILE_FILES[-1]}" .ada).ll

    if ((${#LINK_FRAGMENTS[@]})); then
        local kept=() frag unit i p anc u_current
        local -a frag_units=() units=()
        local -A last_provider=()
        for ((i = 0; i < ${#LINK_FRAGMENTS[@]}; i++)); do
            frag=${LINK_FRAGMENTS[i]}
            frag_units[i]=$(grep '^U ' "${frag%.ll}.ali" 2>/dev/null \
                            | awk '{print $2}' | sed 's/%.*//' | tr '[:upper:]' '[:lower:]')
            mapfile -t units <<<"${frag_units[i]}"
            for unit in "${units[@]}"; do [[ -n $unit ]] && last_provider[$unit]=$i; done
        done
        for ((i = 0; i < ${#LINK_FRAGMENTS[@]}; i++)); do
            frag=${LINK_FRAGMENTS[i]}
            local in_main=0 current=0
            [[ -n ${frag_units[i]//[$' \n']} ]] || current=1
            mapfile -t units <<<"${frag_units[i]}"
            for unit in "${units[@]}"; do
                [[ -n $unit ]] || continue
                u_current=1
                anc=$unit
                while :; do
                    p=${last_provider[$anc]:-$i}
                    ((p > i)) && u_current=0
                    [[ $anc == *.* ]] || break
                    anc=${anc%.*}
                done
                ((u_current)) && current=1
                grep -Eq "^define.*@(_ada_)?${unit//./__}(\(|__)" "$MAIN_LL" && in_main=1
            done
            ((in_main)) && continue
            ((current)) || continue
            kept+=("$frag")
        done
        LINK_FRAGMENTS=(${kept[@]+"${kept[@]}"})
    fi

    BIND_FAILED=""
    if ! timed "$COMPILE_TIMEOUT" "$ADA83" --bind "$lib" "$n" 2>"$LOGS_DIR/$n.bind"; then
        BIND_FAILED=$n
    fi
}

compile_failure(){ compile_cause "$LOGS_DIR/$1.err" "$COMPILE_RC" "$COMPILE_TIMEOUT"; }

bind_failure(){
    local line
    line=$(grep -vE "$TA_SHELL_NOISE" "$LOGS_DIR/$1.bind" 2>/dev/null | head -1)
    printf 'binder refused: %s' "$(clip 140 "${line//$RESULTS_DIR\//}")"
}

run_in_lib(){
    local secs=$1 n=$2; shift 2
    ( cd "$RESULTS_DIR/$n.lib" 2>/dev/null || exit 127
      timed "$secs" $TA_EMULATOR "$ROOT/$PROGRAM" "$@" )
}

link_program(){
    local n=$1 rc=0
    PROGRAM=$RESULTS_DIR/$n.bin
    timed "$LINK_TIMEOUT" "$ADA83" $TA_TARGET_FLAG "$OPT" "$MAIN_LL" \
        ${LINK_FRAGMENTS[@]+"${LINK_FRAGMENTS[@]}"} "$REPORT_LL" \
        -o "$PROGRAM" >/dev/null 2>"$LOGS_DIR/$n.link" || rc=$?
    LINK_RC=$rc
    [[ ! -x $PROGRAM.exe ]] || PROGRAM=$PROGRAM.exe
    case $rc in
        0)       LINK_STATUS=ok ;;
        124|137) LINK_STATUS=timeout ;;
        *)       LINK_STATUS=unresolved ;;
    esac
    return $rc
}

report_link_failure(){
    local q=$1 n=$2
    echo "$q fail $n $(compile_cause "$LOGS_DIR/$n.link" "$LINK_RC" "$LINK_TIMEOUT" link)"
}

run_continuity_creators(){
    local reader=$1 lib=$2 self=${1,,} c
    for c in $(grep -oiE 'legal_file_name[ ]*\([^)]*"ce[0-9a-z]+"' "acats/$reader.ada" 2>/dev/null \
               | grep -oiE '"ce[0-9a-z]+"' | tr -d '"' | tr '[:upper:]' '[:lower:]' | sort -u); do
        [[ $c == "$self" || ! -f acats/$c.ada ]] && continue
        timed "$COMPILE_TIMEOUT" "$ADA83" $TA_TARGET_FLAG -ada83 --ir "acats/$c.ada" -o "$lib/$c.ll" \
            >/dev/null 2>&1 || continue
        timed "$LINK_TIMEOUT" "$ADA83" $TA_TARGET_FLAG "$OPT" "$lib/$c.ll" "$REPORT_LL" \
            -o "$lib/$c.bin" >/dev/null 2>&1 || continue
        ( cd "$lib" && timed "$TEST_TIMEOUT" $TA_EMULATOR "./$c.bin" ) >/dev/null 2>&1 || true
    done
}

stands_in(){
    local part=$1 line=$2 marked lines l
    local named=$ROOT/testing/acats-errlines/${part%.ada}.errlines
    shift 2
    [[ -f $named ]] || return 1
    while read -r marked lines; do
        [[ $marked == "$line" ]] || continue
        lines=${lines%%#*}
        [[ -n ${lines// /} ]] || return 1
        for l in $lines; do
            [[ " $* " == *" $part:$l "* ]] || return 1
        done
        return 0
    done < "$named"
    return 1
}

run_one(){
    local f=$1 n q=${1##*/}
    n=$(basename "$1" .ada); q=${q:0:1}
    [[ $n =~ [0-9]$ && ! $n =~ m$ ]] && return
    if [[ $n =~ ^(.*[a-z])[a-z]$ ]]; then
        compgen -G "acats/${BASH_REMATCH[1]}[0-9]m.ada" >/dev/null && return
    fi
    [[ $n == *_* ]] && return
    local COMPILE_FILES MAIN_LL LINK_FRAGMENTS COMPILE_FAILED BIND_FAILED PROGRAM
    gather_files "$f" "$n"

    case ${q,,} in
    c)
        if ! compile_set "$n"; then
            echo "c fail $n $(compile_failure "$n")"
            return
        fi
        if [[ -n $BIND_FAILED ]]; then
            echo "c fail $n $(bind_failure "$n")"
            return
        fi
        if ! link_program "$n"; then
            report_link_failure c "$n"
            return
        fi
        run_continuity_creators "$n" "$RESULTS_DIR/$n.lib"
        local rc=0
        run_in_lib "$TEST_TIMEOUT" "$n" > "$LOGS_DIR/$n.out" 2>&1 || rc=$?
        if ((rc==124 || rc==137)); then
            echo "c fail $n timeout after $TEST_TIMEOUT s: the run"
            return
        fi
        if ((rc==0)); then
            if grep -q PASSED "$LOGS_DIR/$n.out" 2>/dev/null; then
                echo "c pass $n PASSED"
            elif grep -q '^NOT APPLICABLE:' "$LOGS_DIR/$n.out" 2>/dev/null; then
                echo "c not-applicable $n $(clip 100 "$(grep -m1 '^NOT APPLICABLE:' "$LOGS_DIR/$n.out")")"
            elif grep -q FAILED "$LOGS_DIR/$n.out" 2>/dev/null; then
                echo "c fail $n reported FAILED: $(clip 140 "$(grep -m1 FAILED "$LOGS_DIR/$n.out")")"
            else
                echo "c fail $n no verdict: printed neither PASSED nor FAILED: $(last_line "$LOGS_DIR/$n.out")"
            fi
        else
            echo "c fail $n $(run_cause "$rc"): $(last_line "$LOGS_DIR/$n.out")"
        fi
        ;;
    a)
        if ! compile_set "$n"; then
            echo "a fail $n $(compile_failure "$n")"; return; fi
        if [[ -n $BIND_FAILED ]]; then
            echo "a fail $n $(bind_failure "$n")"; return; fi
        if ! link_program "$n"; then
            report_link_failure a "$n"
            return; fi
        local rc=0
        run_in_lib "$TEST_TIMEOUT" "$n" > "$LOGS_DIR/$n.out" 2>&1 || rc=$?
        if ((rc==124 || rc==137)); then
            echo "a fail $n timeout after $TEST_TIMEOUT s: the run"
        elif ((rc==0)); then
            echo "a pass $n PASSED"
        else
            echo "a fail $n $(run_cause "$rc"): $(last_line "$LOGS_DIR/$n.out")"
        fi
        ;;
    b)
        local -a expected=() actual=()
        local part pn i hits=0 rejected="" e v l m _ part_rc missed=""
        local lib=$RESULTS_DIR/$n.lib
        mkdir -p "$lib"
        for part in "${COMPILE_FILES[@]}"; do
            pn=$(basename "$part")
            i=0
            while IFS= read -r l; do
                ((++i))
                if [[ $l =~ --[[:space:]]+ERROR[[:space:]]*[:\;.] ]]; then
                    if [[ $l =~ ^[[:space:]]*-- ]]; then
                        expected+=("$pn:$i:3")
                    else
                        expected+=("$pn:$i:1")
                    fi
                fi
            done < "$part"
            part_rc=0
            timed "$COMPILE_TIMEOUT" "$ADA83" $TA_TARGET_FLAG -ada83 --ir "$part" -o "$lib/${pn%.ada}.ll" \
                >/dev/null 2>"$LOGS_DIR/$n.$pn.err" || part_rc=$?
            if crashed "$LOGS_DIR/$n.$pn.err" "$part_rc"; then
                echo "b fail $n $(compile_cause "$LOGS_DIR/$n.$pn.err" "$part_rc" "$COMPILE_TIMEOUT") [$pn]"
                return
            fi
            ((part_rc == 0)) || rejected=yes
            while IFS=: read -r file m _; do
                actual+=("$(basename "$file"):$m")
            done < <(grep "^[^:]*:[0-9]*:[0-9]*: error: " "$LOGS_DIR/$n.$pn.err")
        done
        if [[ -z $rejected ]]; then
            echo "b fail $n accepted: compiled, and it must be rejected"
        else
            local ef el ew vf vl xe p found
            for e in ${expected[@]+"${expected[@]}"}; do
                ew=${e##*:}; ef=${e%%:*}
                el=${e#*:}; el=${el%%:*}
                found=
                for v in ${actual[@]+"${actual[@]}"}; do
                    vf=${v%:*}; vl=${v##*:}
                    [[ $vf == "$ef" ]] && ((vl>=el-ew&&vl<=el+ew)) && { found=yes; break; }
                done
                [[ -n $found ]] || ! stands_in "$ef" "$el" ${actual[@]+"${actual[@]}"} || found=yes
                if [[ -n $found ]]; then ((++hits)); else missed+=" $el"; fi
            done
            xe=${#expected[@]}
            p=$(pct $hits "$xe")
            if ((p >= 90)); then
                echo "b pass $n REJECTED: $hits of $xe marked lines diagnosed"
            else
                [[ $missed != *' '*' '* ]] || missed="s$missed"
                echo "b fail $n error missed at line$(clip 60 "$missed"): $hits of $xe marked lines diagnosed"
            fi
        fi
        ;;
    d)
        if ! compile_set "$n"; then
            echo "d fail $n $(compile_failure "$n")"; return; fi
        if [[ -n $BIND_FAILED ]]; then
            echo "d fail $n $(bind_failure "$n")"; return; fi
        if ! link_program "$n"; then
            report_link_failure d "$n"
            return; fi
        if run_in_lib "$TEST_TIMEOUT" "$n" > "$LOGS_DIR/$n.out" 2>&1 && grep -q PASSED "$LOGS_DIR/$n.out"; then
            echo "d pass $n PASSED"
        else
            echo "d fail $n no verdict: the exact arithmetic check did not print PASSED: $(last_line "$LOGS_DIR/$n.out")"
        fi
        ;;
    e)
        e_reject(){
            local n=$1 stage=$2 detail=$3
            if [[ $detail == 'compiler crashed'* || $detail == timeout* ]]; then
                echo "e fail $n $detail"
            elif grep -q "PASSED => ERROR\|IN THIS CASE RECOMPILATION IS\|SHOULD NOT BE LINKABLE" "$f"; then
                echo "e pass $n ${stage}_REJECT_DOCUMENTED_PASS"
            elif grep -q "N/A => ERROR\|NON-APPLICABLE IF THE INSTANTIATION" "$f"; then
                echo "e not-applicable $n the test sanctions the rejection: $detail"
            else
                echo "e fail $n $detail"
            fi
        }
        if ! compile_set "$n"; then
            e_reject "$n" COMPILE "$(compile_failure "$n")"; return; fi
        if [[ -n $BIND_FAILED ]]; then
            e_reject "$n" BIND "$(bind_failure "$n")"; return; fi
        if ! link_program "$n"; then
            report_link_failure e "$n"
            return; fi
        run_in_lib "$TEST_TIMEOUT" "$n" > "$LOGS_DIR/$n.out" 2>&1 || true
        if grep -q "TENTATIVELY PASSED" "$LOGS_DIR/$n.out" 2>/dev/null; then
            echo "e pass $n INSPECT:requires_manual_verification"
        elif grep -q PASSED "$LOGS_DIR/$n.out" 2>/dev/null; then
            echo "e pass $n PASSED"
        else
            echo "e fail $n no verdict: printed neither PASSED nor TENTATIVELY PASSED: $(last_line "$LOGS_DIR/$n.out")"
        fi
        ;;
    l)
        if compile_set "$n"; then
            if [[ -n $BIND_FAILED ]]; then
                echo "l pass $n BIND_REJECT:$(head -1 "$LOGS_DIR/$n.bind" 2>/dev/null|cut -c1-40)"
                return
            fi
            if link_program "$n"; then
                if run_in_lib 1 "$n" > "$LOGS_DIR/$n.out" 2>&1; then
                    if grep -q '^NOT APPLICABLE' "$LOGS_DIR/$n.out" &&
                       grep -q 'PASSED' "$LOGS_DIR/$n.out"; then
                        echo "l pass $n N/A_AT_RUN:$(grep -o '^NOT APPLICABLE.*' "$LOGS_DIR/$n.out"|head -1|cut -c1-40)"
                    else
                        echo "l fail $n ran: linked and ran, and it must not"
                    fi
                else
                    echo "l pass $n BIND_REJECT:execution_blocked"
                fi
            elif [[ $LINK_STATUS == timeout ]]; then
                echo "l fail $n timeout after $LINK_TIMEOUT s: the link"
            else
                echo "l pass $n LINK_REJECT:binding_failed_as_expected"
            fi
        else
            echo "l pass $n COMPILE_REJECT:$(head -1 "$LOGS_DIR/$n.err" 2>/dev/null|cut -c1-40)"
        fi
        ;;
    f) ;;
    *) echo "? fail $n harness: the name says no class" ;;
    esac
}

run_one_timed(){
    local f=$1 n q started
    n=$(basename "$1" .ada)
    q=${f##*/}; q=${q:0:1}; q=${q,,}
    local out rc=0 graded=1
    started=$(now_ms)
    out=$(timed "$WORKER_TIMEOUT" bash -c "run_one \"\$1\"" _ "$f" 2>/dev/null) || rc=$?
    if ((rc==124 || rc==137)); then
        echo "$q fail $n timeout after $WORKER_TIMEOUT s: the whole test"
    elif ((rc != 0)); then
        echo "$q fail $n harness: the worker exited $rc"
    elif [[ -n $out ]]; then
        echo "$out"
    else
        graded=0
    fi
    if [[ -n ${PROGRESS_FILE:-} ]]; then
        printf '%s\t%s\t%s\n' "$(( $(now_ms) - started ))" "$graded" "$n" >> "$PROGRESS_FILE"
    fi
    return 0
}

SUITES='acats acats42 extensions project bonus debug repro fuzz'
DORMANT_SUITES='gameplay machine foreign'

ONLY_SUITES=${TA_ONLY:-}
TA_TARGET=${TA_TARGET:-}
SKIP_SUITES=${TA_SKIP:-}

suite_enabled(){
    local s=$1 list
    if [ -n "$ONLY_SUITES" ]; then
        list=${ONLY_SUITES//,/ }
        case " $list " in *" $s "*) ;; *) return 1 ;; esac
    fi
    if [ -n "$SKIP_SUITES" ]; then
        list=${SKIP_SUITES//,/ }
        case " $list " in *" $s "*) return 1 ;; esac
    fi
    return 0
}

CLASS_ROWS=(a "A  acceptance"  b "B  illegality"  c "C  executable"
            d "D  numerics"    e "E  inspection"  l "L  post-compilation")

suite_label(){ case $1 in
    extensions) echo "Extensions" ;;
    project)    echo "Project files" ;;
    bonus)      echo "Bonus (post-83)" ;;
    debug)      echo "Debugging" ;;
    repro)      echo "Reproducers" ;;
    fuzz)       echo "Fuzz" ;;
    gameplay)   echo "Gameplay" ;;
    acats)      echo "ACATS 1.11" ;;
    acats42)    echo "ACATS 4.2A" ;;
    machine)    echo "4.2A machine-dependent" ;;
    foreign)    echo "4.2A other compilers" ;;
    *)          echo "$1" ;;
esac; }

is_suite(){ case " $SUITES $DORMANT_SUITES " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }

engine_setup(){
    local user_worker=${WORKER_TIMEOUT:-}
    JOBS=${JOBS_OPTION:-${JOBS:-${NPROC:-$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)}}}
    STARTUP_TIMEOUT=${STARTUP_TIMEOUT:-30}
    BUILD_TIMEOUT=${BUILD_TIMEOUT:-300}
    LINK_TIMEOUT=${LINK_TIMEOUT:-20}
    BASELINE=${BASELINE:-test${TA_TARGET:+.$TA_TARGET}.baseline}
    OPT=${OPT:--O2}

    [ -n "$TIMEOUT" ] || {
        echo "$SELF: no usable 'timeout' command found" >&2
        echo "         macOS:   brew install coreutils" >&2
        echo "         Windows: run this under the bash that comes with Git for" >&2
        echo "                  Windows, whose /usr/bin/timeout comes first on PATH" >&2
        exit 1
    }
    TA_TIMEOUTS=$(timeout_table)
    read -r COMPILE_TIMEOUT TEST_TIMEOUT WORKER_TIMEOUT <<<"$(timeout_for acats all)"
    [ -n "$user_worker" ] ||
        WORKER_TIMEOUT=$((8 * COMPILE_TIMEOUT + 4 * LINK_TIMEOUT + 2 * TEST_TIMEOUT + 30))
    TA_TIMEOUTS=$(printf '%s\n' "$TA_TIMEOUTS" | awk -v w="$WORKER_TIMEOUT" '$1 == "acats" { $4 = w } { print }')
    START_MS=$(now_ms)

    if ! corpus_complete; then
        pulse "unpacking the test corpus from tests.zip"
        ensure_corpus || { pulse_stop; die "the test corpus is missing and tests.zip cannot be unpacked; restore tests.zip (git checkout -- tests.zip)"; }
        pulse_stop
    fi

    if [ -n "${ADA83:-}" ]; then
        local named=$ADA83
        ADA83=$(find_compiler) || die "ADA83 names no executable compiler: $named"
    else
        ADA83=$(find_compiler) || ADA83=""
        if [[ -z $ADA83 ]] || [[ turboada.c -nt $ADA83 || turboada.h -nt $ADA83 ]]; then
            printf '  %srebuilding ta%s\n' "$DIM" "$OFF"
            build_compiler || die "compiler build failed"
            ADA83=$(find_compiler) || die "no ta executable after building"
        fi
    fi
    export_llvm_library "$ADA83"

    TA_WORK=$(mktemp -d "${TMPDIR:-/tmp}/turboada-run-XXXXXX") || die "cannot make a work directory"
    TA_REPORT_DIR=$TA_WORK/report
    mkdir -p "$TA_REPORT_DIR"
    cp acats/report.ads acats/report.adb "$TA_REPORT_DIR/" || die "acats/ carries no report package"
    ROOT=$PWD
    cross_setup

    export ADA83 TIMEOUT KILL_GRACE TA_TIMEOUTS TA_WORK TA_REPORT_DIR ROOT START_MS OPT \
           COMPILE_TIMEOUT TEST_TIMEOUT LINK_TIMEOUT WORKER_TIMEOUT
    export TA_ACCEPT=${ACCEPT_OPTION:-0}
    export TA_CRASH TA_SHELL_NOISE
    export -f run_one run_one_timed gather_files compile_set run_in_lib link_program \
              report_link_failure run_continuity_creators stands_in pct now_ms timed \
              clip first_problem last_line signal_of timed_out crashed compile_cause run_cause \
              compile_failure bind_failure
}

cross_setup(){
    local triple='' emulator linker library probe=$TA_WORK/probe
    [ -n "$TA_TARGET" ] || return 0
    while read -r triple emulator linker; do
        [ "$triple" != "$TA_TARGET" ] || break
    done <<<"$TA_CROSS_TARGETS"
    [ "$triple" = "$TA_TARGET" ] ||
        die "no cross target $TA_TARGET (the targets: $(awk '{ printf "%s%s", (NR > 1 ? " " : ""), $1 }' <<<"$TA_CROSS_TARGETS"))"
    command -v "$emulator" >/dev/null 2>&1 || die "$TA_TARGET runs under $emulator, which is not installed"
    command -v "$linker" >/dev/null 2>&1 || die "$TA_TARGET links through $linker, which is not installed"
    library=$("$linker" -print-file-name=libc.so.6 2>/dev/null) || library=''
    case $library in /*) [ ! -f "$library" ] || export QEMU_LD_PREFIX=${library%/*/*} ;; esac
    TA_TARGET_FLAG=--target=$TA_TARGET TA_EMULATOR=$emulator
    export TA_TARGET TA_TARGET_FLAG TA_EMULATOR
    mkdir -p "$probe"
    printf '%s\n' 'with Text_IO;' 'procedure Probe is' 'begin' '   Text_IO.Put_Line ("PASSED");' 'end Probe;' > "$probe/probe.ada"
    pulse "building a probe program for $TA_TARGET"
    ( cd "$probe" && timed "$BUILD_TIMEOUT" "$ADA83" $TA_TARGET_FLAG probe.ada -o probe ) > "$probe/build.log" 2>&1 ||
        { pulse_stop; die "cannot build a program for $TA_TARGET: $(first_problem "$probe/build.log")"; }
    ( cd "$probe" && timed "$TEST_TIMEOUT" $TA_EMULATOR ./probe ) > "$probe/run.log" 2>&1 &&
        grep -qx PASSED "$probe/run.log" ||
        { pulse_stop; die "$emulator does not run a program built for $TA_TARGET: $(last_line "$probe/run.log")"; }
    pulse_stop
}

discover_suite(){
    local suite=$1 filter=${2:-} f name d owner
    local -A linked=() owner_of=()
    case $suite in
        acats)
            for f in acats/"${filter,,}"*.ada; do
                [[ -f $f ]] && printf '2\tacats:%s\n' "$(basename "$f" .ada)"
            done ;;
        fuzz)
            for f in fuzz/*/*.ada; do
                [[ -f $f ]] || continue
                name=${f#fuzz/}; name=${name%.ada}
                matches "$name" "$filter" && printf '3\tfuzz:%s\n' "$name"
            done ;;
        bonus)
            for f in acats-bonus/*/*.ada; do
                [[ -f $f ]] || continue
                name=${f#acats-bonus/}; name=${name%.ada}
                [[ $name == support/* ]] && continue
                matches "$name" "$filter" && printf '3\tbonus:%s\n' "$name"
            done ;;
        extensions)
            while read -r f; do [[ -n $f ]] && linked[$f]=1; done < <(sed -n 's/^-- LINK: //p' extensions/*.ada 2>/dev/null)
            for f in extensions/*.ada; do
                [[ -f $f ]] || continue
                name=$(basename "$f" .ada)
                [[ -n ${linked[$name.ada]:-} ]] && continue
                matches "$name" "$filter" && printf '3\textensions:%s\n' "$name"
            done ;;
        project)
            for f in project/gpr/g*.gpr project/gpj/t*.gpj project/build/b*.gpr project/build/b*.gpj; do
                [[ -f $f ]] || continue
                name=${f#project/}; name=${name%.*}
                matches "$name" "$filter" && printf '3\tproject:%s\n' "$name"
            done ;;
        debug)
            [[ -f debug/run.sh ]] || return 0
            for name in $(bash debug/run.sh --list $([[ ${ACCEPT_OPTION:-0} == 1 ]] && echo --accept)); do
                matches "$name" "$filter" && printf '0\tdebug:%s\n' "$name"
            done ;;
        repro)
            [[ -d repro ]] || return 0
            while IFS=$'\t' read -r owner f; do owner_of[$f]=$owner; done < <(repro_support)
            owner=${owner_of[$filter.ada]:-}
            if [[ -n $filter && -n $owner ]]; then
                printf '  %s%s.ada is support for %s, not a test on its own; running %s%s\n' \
                    "$DIM" "$filter" "$owner" "$owner" "$OFF" >&2
                filter=$owner
            fi
            for d in repro/*/; do
                d=${d%/}
                [[ -f $d/run.sh ]] || continue
                name=${d#repro/}
                matches "$name" "$filter" && printf '1\trepro:%s\n' "$name"
            done
            for f in repro/*.ada; do
                [[ -f $f ]] || continue
                name=$(basename "$f" .ada)
                [[ -n ${owner_of[$name.ada]:-} ]] && continue
                matches "$name" "$filter" && printf '3\trepro:%s\n' "$name"
            done ;;
        gameplay)
            if [[ -f craft ]] && command -v python3 >/dev/null 2>&1; then
                ./craft test list "$filter"
            fi ;;
        acats42)
            acats42_discover "$filter" ;;
        machine)
            acats42_discover "$filter" machine "$ACATS42_MACHINE" ;;
        foreign)
            acats42_discover "$filter" foreign "$ACATS42_OTHER_COMPILERS" ;;
    esac
    return 0
}

repro_support(){
    awk 'FNR == 1 { done = 0 }
         done { next }
         /^--/ { if (sub(/^-- WITH: */, "")) { n = split($0, w, /[ \t]+/)
                     for (i = 1; i <= n; i++) if (w[i] != "") { f = FILENAME; sub(/.*\//, "", f); sub(/\.ada$/, "", f); print f "\t" w[i] } }
                 next }
         /^[[:space:]]*$/ { next }
         { done = 1 }' repro/*.ada
}

matches(){
    [[ -z $2 ]] && return 0
    [[ $1 == $2 || $1 == $2/* ]]
}

discover(){
    local sel suite
    for sel; do
        case $sel in
            all)  for suite in $SUITES; do suite_enabled "$suite" && discover_suite "$suite"; done ;;
            */*)  suite=${sel%%/*}
                  is_suite "$suite" || die "no suite named '$suite' (the suites: $SUITES)"
                  suite_enabled "$suite" && discover_suite "$suite" "${sel#*/}" ;;
            a|b|c|d|e|l|A|B|C|D|E|L) suite_enabled acats && discover_suite acats "$sel" ;;
            *)    if is_suite "$sel"; then suite_enabled "$sel" && discover_suite "$sel"
                  else suite_enabled acats && discover_suite acats "$sel"; fi ;;
        esac
    done | awk -F'\t' '!seen[$2]++' | sort -s -t$'\t' -k1,1n | cut -f2-
}

run_label(){
    local label=${1:-all}
    (($# < 2)) || label+="+$(($# - 1))"
    label=${label//\//_}
    label=${label//[^A-Za-z0-9_.+-]/_}
    printf '%s' "${label:0:64}"
}

run_pool(){
    local items=$1 title=$2 total
    total=$(wc -l < "$items")
    ((total > 0)) || die "the selection matched no tests"

    RUN_ID="${TA_TARGET:+$TA_TARGET-}$(run_label "${SELECTION[@]}")-$(date +%Y%m%d-%H%M%S)-$$"
    RUN_DIR=test_results/$RUN_ID
    RESULTS_TSV=$RUN_DIR/results.tsv
    export RESULTS_DIR=$RUN_DIR/acats LOGS_DIR=$RUN_DIR/logs/acats
    export TA_LOGS=$PWD/$RUN_DIR/logs
    mkdir -p "$RUN_DIR" "$RESULTS_DIR" "$LOGS_DIR"

    if grep -q '^acats:' "$items"; then
        export REPORT_LL="$TA_WORK/report.ll"
        timed "$COMPILE_TIMEOUT" "$ADA83" $TA_TARGET_FLAG -ada83 --ir acats/report.adb -o "$REPORT_LL" >/dev/null 2>&1 ||
            die "cannot compile acats/report.adb"
    fi

    export TA_RUN_DIR=$PWD/$RUN_DIR
    grep -q '^gameplay:' "$items" && gameplay_setup

    local version
    version=$(timed "$STARTUP_TIMEOUT" "$ADA83" --version 2>&1) || version="version query failed or timed out"
    version=${version%%$'\n'*}

    local counts
    counts=$(cut -d: -f1 "$items" | sort | uniq -c | awk '{ printf "%s%s %s", (NR > 1 ? ", " : ""), $2, $1 }')
    RUN_TITLE=$title
    run_facts "$total" "$counts" "$version" > "$RUN_DIR/summary.tsv"
    render_summary "$TEXT_MODE" facts

    export TA_PROGRESS; TA_PROGRESS=$(mktemp)
    LOAD_SAMPLES=$(mktemp); LOAD_PEAK=0
    hide_cursor
    load_watch_start
    local rows; rows=$(mktemp)
    local worker_errors=$RUN_DIR/logs/harness.err
    local runner_status; runner_status=$(mktemp)
    : > "$worker_errors"
    (
        set +e
        tr '\n' '\0' < "$items" |
            xargs -0 -P "$JOBS" -I{} bash -c '. "$1" && run_item "$2"' _ "$TA_LIB" {} \
            >> "$rows" 2>"$worker_errors"
        rc=$?
        printf '%d\n' "$rc" > "$runner_status"
        exit "$rc"
    ) &
    local runner=$!
    if [ $animated = 1 ]; then
        local done_n last
        while [[ ! -s $runner_status ]] && kill -0 "$runner" 2>/dev/null; do
            done_n=$(wc -l < "$TA_PROGRESS" 2>/dev/null) || done_n=0
            last=$(tail -1 "$TA_PROGRESS" 2>/dev/null | cut -f2) || last=''
            progress "${done_n:-0}" "$total" "${last:-running the suite}"
            sleep 0.15
        done
    fi
    local runner_rc=0
    wait "$runner" || runner_rc=$?
    load_watch_stop
    clear_line; show_cursor
    if ((runner_rc != 0)); then
        printf '  %swarning:%s worker launcher exited with status %d; see %s\n' \
            "$BAD" "$OFF" "$runner_rc" "$worker_errors" >&2
    fi
    cut -f2 "$TA_PROGRESS" | sort > "$TA_PROGRESS.done"
    tr ':' '/' < "$items" | sort | comm -23 - "$TA_PROGRESS.done" | while IFS= read -r lost; do
        printf '%s\t%s\tfail\tharness: the worker never finished this test\n' "${lost%%/*}" "${lost#*/}"
    done >> "$rows"
    tally "$rows"
    gameplay_reports
    rm -f "$rows" "$TA_PROGRESS" "$TA_PROGRESS.done" "$runner_status" "$LOAD_SAMPLES"
    LOAD_SAMPLES=''
}

gameplay_setup(){
    local src=turboada-example-game.ada bin=bin-$TA_HOST/te1
    TA_GAME='' TA_GAME_WHY=''
    if [[ ! -f craft ]]; then
        TA_GAME_WHY='craft is not in the tree'
        export TA_GAME TA_GAME_WHY
        return 0
    fi
    if ! command -v python3 >/dev/null 2>&1; then
        TA_GAME_WHY='python3 is not on PATH'
    elif [[ -n ${GAME:-} ]]; then
        TA_GAME=$GAME
    elif [[ -f $src ]]; then
        if [[ ! -x $bin || $src -nt $bin || $ADA83 -nt $bin ]]; then
            pulse "building the game"
            mkdir -p "${bin%/*}"
            timed "$BUILD_TIMEOUT" "$ADA83" "$OPT" "$src" -o "$bin" >"$TA_WORK/game-build.log" 2>&1 ||
                TA_GAME_WHY="BUILD: the game does not build: $(first_problem "$TA_WORK/game-build.log")"
            pulse_stop
        fi
        [[ -n $TA_GAME_WHY ]] || TA_GAME=$PWD/$bin
    fi
    if [[ -n $TA_GAME ]] && ! TA_GAME=$TA_GAME ./craft test probe >/dev/null 2>&1; then
        TA_GAME=''
    fi
    [[ -n $TA_GAME || -n $TA_GAME_WHY ]] || TA_GAME_WHY='the game has no --simulate yet'
    export TA_GAME TA_GAME_WHY
}

gameplay_reports(){
    local d
    [[ -f craft ]] || return 0
    for d in "$RUN_DIR"/gameplay/*/; do
        [[ -s $d/runs.tsv ]] || continue
        ./craft test report "$d" 2>&1 | sed 's/^/  /'
    done
    return 0
}

normalise_rows(){
    awk -F'\t' -v OFS='\t' -v open_list="$ACATS42_OPEN" -v words="$TA_VERDICTS" '
        BEGIN { while ((getline line < open_list) > 0) if (line ~ /^[A-Z]/) open[line]
                n = split(words, w, " "); for (i = 1; i <= n; i++) word[w[i]] }
        NF < 3 { next }
        $3 == "skip" {
            if ($4 ~ /^PENDING/)    { $3 = "pending"; sub(/^PENDING:? */, "", $4) }
            else if ($4 ~ /^KNOWN/) { $3 = "open"; sub(/^KNOWN:? */, "", $4) }
            else if ($4 ~ /not installed|not on PATH|not in the tree|no game|--simulate/) $3 = "unavailable"
            else { $3 = "not-applicable"; sub(/^N\/A:? */, "", $4) }
        }
        !($3 in word) { $4 = "harness: no verdict is called " $3 ": " $4; $3 = "fail" }
        $1 == "acats42" && ($2 in open) {
            if ($3 == "fail") $3 = "open"
            else if ($3 == "pass") {
                $3 = "fail"; $4 = "still listed: passes, and acats42-support/open-tests lists it" }
        }
        { print $1, $2, $3, $4 }' "$1"
}

TA_CAUSES='compiler crashed|compiler crashed
timeout|timeout
rejected|rejected by the compiler
binder refused|refused by the binder
link failed|link failed
accepted|accepted, and it must be rejected
error missed|error missed
unexpected error|error where none belongs
diagnostics differ|diagnostics differ
program crashed|program crashed
run failed|run failed
reported FAILED|the test reported FAILED
no verdict|printed no verdict
output differs|output differs
IR differs|generated code differs
ran:|ran, and it must not
scenario failed|scenario failed
still listed|passes, and is still listed as open
harness|harness'

commit_fact(){
    local id
    if [[ -n ${GITHUB_SHA:-} ]]; then printf '%s' "$GITHUB_SHA"; return 0; fi
    [[ -e $TA_ROOT/.git ]] && command -v git >/dev/null 2>&1 || return 1
    id=$(git -C "$TA_ROOT" rev-parse --short=12 HEAD 2>/dev/null) || return 1
    git -C "$TA_ROOT" diff --quiet HEAD -- 2>/dev/null || id+=', with uncommitted changes'
    printf '%s' "$id"
}

build_configuration(){
    [[ -n ${ADA83_BUILD_FLAGS:-} ]] && { printf '%s' "$ADA83_BUILD_FLAGS"; return; }
    head -1 "$(dirname -- "$1")/.configuration" 2>/dev/null || printf 'unrecorded'
}

corpora_fact(){
    local zip='' list=''
    [[ ! -f tests.zip ]] || zip=", from tests.zip (cksum $(cksum < tests.zip | cut -d' ' -f1))"
    [[ ! -f acats/report.adb ]] || list='ACATS 1.11 in acats/'
    if [[ -n ${TA_ACATS42:-} ]]; then list+="${list:+, }ACATS 4.2A in $TA_ACATS42"
    elif [[ -d acats42/SUPPORT ]]; then list+="${list:+, }ACATS 4.2A in acats42/"
    fi
    printf '%s%s' "${list:-none}" "$zip"
}

run_facts(){
    local total=$1 counts=$2 version=$3 commit compiler=${ADA83#"$PWD"/} model
    fact(){ printf 'run\t%s\t%s\n' "$1" "$2"; }
    fact run "$RUN_TITLE"
    ! commit=$(commit_fact) || fact commit "$commit"
    fact compiler "$version"
    fact built "$(build_configuration "$ADA83"), $compiler"
    model=$(cpu_model)
    fact host "$(uname -s) $(uname -m), $(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo '?') processors${model:+, $model}"
    [[ -z $TA_EMULATOR ]] || fact target "$TA_TARGET, run under $TA_EMULATOR"
    fact corpora "$(corpora_fact)"
    fact tests "$total: $counts"
    fact workers "$JOBS"
    fact started "$(date '+%Y-%m-%d %H:%M:%S')"
    fact results "$RUN_DIR"
}

previous_run(){
    local prefix d best=''
    prefix=test_results/${TA_TARGET:+$TA_TARGET-}$(run_label "${SELECTION[@]}")
    for d in "$prefix"-[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9]-*/; do
        d=${d%/}
        [[ $d != "$RUN_DIR" && -s $d/results.tsv ]] || continue
        [[ -n $best && ! $d/results.tsv -nt $best/results.tsv ]] || best=$d
    done
    [[ -n $best ]] && printf '%s' "$best"
}

summarise(){
    local labels='' suite i previous
    for suite in $SUITES $DORMANT_SUITES; do labels+="$suite=$(suite_label "$suite")|"; done
    for ((i = 0; i < ${#CLASS_ROWS[@]}; i += 2)); do labels+=".${CLASS_ROWS[i]}=${CLASS_ROWS[i+1]}|"; done
    printf 'run\tfinished\t%s\n' "$(date '+%Y-%m-%d %H:%M:%S')"
    printf 'run\telapsed\t%s s\n' "$(elapsed)"
    [[ $LOAD_WATCHED != 1 ]] ||
        printf 'run\tload\t%s at the end, %s at its worst while running\n' "$(loadavg)" "$LOAD_PEAK"
    awk -F'\t' -v order="$SUITES $DORMANT_SUITES" -v words="$TA_VERDICTS" -v labels="$labels" \
        -v causes="${TA_CAUSES//$'\n'/;}" -v logs="$RUN_DIR/logs" '
        function add(k, v) { if (!(k in t)) seen[++keys] = k; t[k]++; c[k, v]++ }
        function emit(k, text,    i) {
            if (!t[k]) return
            printf "count\t%s\t%s", k, (text == "" ? k : text)
            for (i = 1; i <= nv; i++) printf "\t%d", c[k, w[i]]
            printf "\t%d\n", t[k]
            done[k] = 1
        }
        function cause_of(detail,    i) {
            for (i = 1; i <= nc; i++) if (index(detail, prefix[i]) == 1) return title[i]
            return "other"
        }
        BEGIN {
            no = split(order, o, " "); nv = split(words, w, " ")
            n = split(labels, pair, "|")
            for (i = 1; i <= n; i++) if (split(pair[i], kv, "=") == 2) label[kv[1]] = kv[2]
            nc = split(causes, line, ";")
            for (i = 1; i <= nc; i++) { split(line[i], kv, "|"); prefix[i] = kv[1]; title[i] = kv[2] }
            nk = split("a b c d e l", class, " ")
        }
        {
            add($1, $3); add("total", $3)
            name = $2; sub(/.*\//, "", name)
            if ($1 == "acats" || ($1 == "acats42" && $2 ~ /\//)) add($1 "." tolower(substr(name, 1, 1)), $3)
            if ($3 == "fail" || $3 == "open") {
                log_path = logs "/" $1 "/" $2 ($1 == "acats" ? ".*" : ".log")
                failure[++nf] = ($3 == "open" ? "open: listed as known" : cause_of($4)) \
                                "\t" $1 "/" $2 "\t" $3 "\t" $4 "\t" log_path
            }
        }
        END {
            for (i = 1; i <= no; i++) {
                emit(o[i], label[o[i]])
                if (o[i] == "acats" || o[i] == "acats42")
                    for (k = 1; k <= nk; k++) emit(o[i] "." class[k], "  " label["." class[k]])
            }
            for (i = 1; i <= keys; i++) if (!(seen[i] in done) && seen[i] !~ /\./ && seen[i] != "total") emit(seen[i], "")
            emit("total", "Total")
            for (i = 1; i <= nf; i++) print "failure\t" failure[i]
        }' "$RESULTS_TSV"
    previous=$(previous_run) || return 0
    printf 'previous\t%s\n' "$previous"
    awk -F'\t' '
        FNR == NR { was[$1 "/" $2] = $3; next }
        {
            k = $1 "/" $2; now[k] = 1
            if (!(k in was)) { if ($3 == "fail") print "change\tnewly failing\t" k "\tnew\t" $4; else added++ }
            else if (was[k] == $3) ;
            else if ($3 == "fail") print "change\tnewly failing\t" k "\t" was[k] "\t" $4
            else if ($3 == "pass") print "change\tnewly passing\t" k "\t" was[k] "\t"
            else other++
        }
        END {
            for (k in was) if (!(k in now)) gone++
            printf "changes\t%d\t%d\t%d\n", other, added, gone
        }' "$previous/results.tsv" "$RESULTS_TSV" | sort -t$'\t' -k1,1 -k2,2 -k3,3
}

render_summary(){
    local mode=$1 sections=$2 file=${3:-$RUN_DIR/summary.tsv}
    local bold=$BOLD dim=$DIM good=$GOOD bad=$BAD off=$OFF full=$BAR_FULL empty=$BAR_EMPTY line=$RULE_GLYPH
    [[ $mode == text ]] || bold='' dim='' good='' bad='' off='' full='#' empty='.' line='-'
    awk -F'\t' -v mode="$mode" -v sections="$sections" -v words="$TA_VERDICTS" \
        -v bold="$bold" -v dim="$dim" -v good="$good" -v bad="$bad" -v off="$off" \
        -v full="$full" -v empty="$empty" -v line="$line" '
        function want(section) { return index(" " sections " ", " " section " ") > 0 }
        function repeat(text, times,    i, out) { out = ""; for (i = 0; i < times; i++) out = out text; return out }
        function rate(r,    ran) { ran = cell[r, 1] + cell[r, 2] + cell[r, 3]; return ran ? int(100 * cell[r, 1] / ran) : 0 }
        function heading(text) { printf "\n  %s%s%s\n\n", bold, text, off }
        function plural(count, one, many) { return count " " (count == 1 ? one : many) }
        function result_line(    r, parts) {
            r = total_row
            if (!r) return "no test reported"
            parts = plural(cell[r, 2], "failure", "failures")
            if (cell[r, 3]) parts = parts ", " cell[r, 3] " open"
            return cell[r, 1] " of " (cell[r, 1] + cell[r, 2] + cell[r, 3]) " that ran passed, " parts \
                   (cell[r, 4] + cell[r, 5] + cell[r, 6] ? ", " (cell[r, 4] + cell[r, 5] + cell[r, 6]) " did not run" : "")
        }
        function text(    i, r, v, fill, colour, c) {
            if (want("facts")) {
                heading(fact["run"])
                for (i = 1; i <= facts; i++)
                    if (fact_key[i] != "run") printf "  %s%-9s%s %s\n", bold, fact_key[i], off, fact[fact_key[i]]
            }
            if (want("table")) {
                heading("RESULTS")
                printf "  %-22s %7s %7s %7s %7s %7s %7s %7s  %s\n", "suite", "pass", "fail", "open", "n/a",
                       "unavail", "pending", "total", "rate"
                printf "  %s%s%s\n", dim, repeat(line, 96), off
                for (r = 1; r <= rows; r++) {
                    if (r == total_row) printf "  %s%s%s\n", dim, repeat(line, 96), off
                    colour = cell[r, 2] ? bad : good
                    fill = int(rate(r) * 12 / 100)
                    printf "  %s%-22s", (r == total_row ? bold : ""), label[r]
                    for (v = 1; v <= nv; v++) printf " %7d", cell[r, v]
                    printf " %7d%s  %s%s%s%s %3d%%\n", total[r], off, colour, repeat(full, fill),
                           repeat(empty, 12 - fill), off, rate(r)
                }
                printf "\n  %sresult%s    %s\n", bold, off, result_line()
                if ("elapsed" in fact) printf "  %selapsed%s   %s with %s workers, finished %s\n", dim, off,
                                              fact["elapsed"], fact["workers"], fact["finished"]
                if ("load" in fact) printf "  %sload%s      %s\n", dim, off, fact["load"]
            }
            if (want("failures") && failures) {
                heading("FAILURES")
                for (c = 1; c <= causes; c++) {
                    printf "  %s%s (%d)%s\n", (cause[c] ~ /^open/ ? dim : bad), cause[c], per[cause[c]], off
                    for (i = 1; i <= failures; i++)
                        if (f_cause[i] == cause[c])
                            printf "    %s  %s%s%s  %s%s%s\n", f_test[i], off, f_detail[i], off, dim, f_log[i], off
                    printf "\n"
                }
            }
            if (want("changes")) {
                heading("SINCE THE LAST RUN")
                if (previous == "") { printf "  %sno earlier run of this selection in test_results/%s\n", dim, off; return }
                printf "  %scompared with %s%s\n", dim, previous, off
                for (c = 1; c <= 2; c++) {
                    if (!kinds[kind_name[c]]) continue
                    printf "\n  %s%s (%d)%s\n", (c == 1 ? bad : good), kind_name[c], kinds[kind_name[c]], off
                    for (i = 1; i <= changes; i++)
                        if (ch_kind[i] == kind_name[c])
                            printf "    %s  %swas %s%s%s\n", ch_test[i], dim, ch_was[i], off,
                                   (ch_detail[i] == "" ? "" : "  " ch_detail[i])
                }
                if (!changes) printf "  no test is newly failing, none newly passing\n"
                if (other + added + gone)
                    printf "\n  %s%d other verdicts changed, %d tests are new, %d no longer run%s\n",
                           dim, other, added, gone, off
            }
        }
        function markdown(    i, r, v, c, name) {
            if (want("facts")) {
                printf "### %s\n\n| | |\n|---|---|\n", fact["run"]
                for (i = 1; i <= facts; i++)
                    if (fact_key[i] != "run") printf "| %s | %s |\n", fact_key[i], fact[fact_key[i]]
                printf "\n"
            }
            if (want("table")) {
                printf "| suite | pass | fail | open | not applicable | unavailable | pending | total |\n"
                printf "|---|--:|--:|--:|--:|--:|--:|--:|\n"
                for (r = 1; r <= rows; r++) {
                    name = label[r]
                    if (sub(/^  /, "", name)) name = "&nbsp;&nbsp;&nbsp;" name
                    else name = "**" name "**"
                    printf "| %s", name
                    for (v = 1; v <= nv; v++) printf " | %d", cell[r, v]
                    printf " | %d |\n", total[r]
                }
                printf "\n**%s**\n\n", result_line()
            }
            if (want("failures") && failures) {
                printf "<details><summary>Failures, by cause</summary>\n\n"
                for (c = 1; c <= causes; c++) {
                    printf "**%s (%d)**\n\n", cause[c], per[cause[c]]
                    for (i = 1; i <= failures; i++)
                        if (f_cause[i] == cause[c]) printf "- `%s`: %s (`%s`)\n", f_test[i], f_detail[i], f_log[i]
                    printf "\n"
                }
                printf "</details>\n\n"
            }
            if (want("changes") && previous != "") {
                printf "Since the last run (`%s`): %d newly failing, %d newly passing.\n\n", previous,
                       kinds[kind_name[1]], kinds[kind_name[2]]
                for (i = 1; i <= changes; i++)
                    printf "- %s: `%s`, was %s%s\n", ch_kind[i], ch_test[i], ch_was[i],
                           (ch_detail[i] == "" ? "" : ": " ch_detail[i])
                if (changes) printf "\n"
            }
        }
        BEGIN { nv = split(words, w, " "); kind_name[1] = "newly failing"; kind_name[2] = "newly passing" }
        $1 == "run"      { if (!($2 in fact)) fact_key[++facts] = $2; fact[$2] = $3; next }
        $1 == "count"    { rows++; label[rows] = $3; for (i = 1; i <= nv; i++) cell[rows, i] = $(3 + i)
                           total[rows] = $(4 + nv); if ($2 == "total") total_row = rows; next }
        $1 == "failure"  { failures++; f_cause[failures] = $2; f_test[failures] = $3; f_detail[failures] = $5
                           f_log[failures] = $6; if (!($2 in per)) cause[++causes] = $2; per[$2]++; next }
        $1 == "previous" { previous = $2; next }
        $1 == "change"   { changes++; ch_kind[changes] = $2; ch_test[changes] = $3; ch_was[changes] = $4
                           ch_detail[changes] = $5; kinds[$2]++; next }
        $1 == "changes"  { other = $2; added = $3; gone = $4; next }
        END { if (mode == "markdown") markdown(); else text() }' "$file"
}

tally(){
    normalise_rows "$1" |
        awk -F'\t' -v order="$SUITES $DORMANT_SUITES" '
            BEGIN { n = split(order, o, " "); for (i = 1; i <= n; i++) rank[o[i]] = i }
            { printf "%02d\t%s\n", (rank[$1] ? rank[$1] : 99), $0 }' |
        sort -t$'\t' -k1,1 -k3,3 | cut -f2- > "$RESULTS_TSV"

    summarise >> "$RUN_DIR/summary.tsv"
    render_summary "$TEXT_MODE" 'table failures changes'
    render_summary plain 'facts table failures changes' > "$RUN_DIR/test_summary.txt"
    render_summary markdown 'facts table failures changes' > "$RUN_DIR/summary.md"

    if [[ ${TAP:-0} == 1 ]]; then
        { echo "TAP version 13"; local j=0 suite name result detail
          while IFS=$'\t' read -r suite name result detail; do ((++j))
            case $result in
              pass) echo "ok $j $suite/$name" ;;
              fail) echo "not ok $j $suite/$name # ${detail}" ;;
              open) echo "not ok $j $suite/$name # TODO ${detail}" ;;
              *)    echo "ok $j $suite/$name # SKIP $result: ${detail}" ;;
            esac
          done < "$RESULTS_TSV"
          echo "1..$j"; } > "$RUN_DIR/results.tap"
    fi
}

baseline_source(){
    if [[ -f $BASELINE ]]; then printf '%s' "$BASELINE"
    elif [[ $BASELINE == test.baseline && -f acats.baseline ]]; then printf 'acats.baseline'
    fi
}

baseline_rows(){
    local file
    file=$(baseline_source)
    [[ -n $file ]] || return 0
    awk -F'\t' 'NF == 2 { print "acats\t" $1 "\t" $2; next } NF >= 3 { print $1 "\t" $2 "\t" $3 }' "$file"
}

compare_to_baseline(){
    REGRESSIONS=0
    local source
    source=$(baseline_source)
    [[ -n $source ]] ||
        printf '\n  %sno baseline at %s -- run %s to create one; every failure counts as a regression%s\n' \
            "$DIM" "$BASELINE" "\`$SELF bless\`" "$OFF"
    local -A BL RES
    local suite name status _d
    while IFS=$'\t' read -r suite name status; do [[ -n $name ]] && BL[$suite/$name]=$status; done < <(baseline_rows)
    while IFS=$'\t' read -r suite name status _d; do [[ -n $name ]] && RES[$suite/$name]=$status; done < "$RESULTS_TSV"

    local -a regr=() prog=() chg=() new=() miss=()
    local k b r shared=0 was=0 now=0
    for k in "${!RES[@]}"; do
        b=${BL[$k]:-__absent__}; r=${RES[$k]}
        if [[ $b != __absent__ ]]; then
            shared=$((shared + 1))
            [[ $b == pass ]] && was=$((was + 1))
            [[ $r == pass ]] && now=$((now + 1))
        fi
        if   [[ $b == __absent__ && $r == fail ]]; then regr+=("$k new->fail")
        elif [[ $b == __absent__ ]]; then new+=("$k $r")
        elif [[ $b == "$r" ]];      then :
        elif [[ $b == pass ]];      then regr+=("$k $b->$r")
        elif [[ $r == pass ]];      then prog+=("$k $b->$r")
        else                             chg+=("$k $b->$r"); fi
    done
    local -A SELECTED_SUITES=()
    for k in "${!RES[@]}"; do SELECTED_SUITES[${k%%/*}]=1; done
    for k in "${!BL[@]}"; do
        [[ -n ${SELECTED_SUITES[${k%%/*}]:-} && -z ${RES[$k]:-} ]] && miss+=("$k ${BL[$k]}")
    done
    REGRESSIONS=${#regr[@]}

    heading "BASELINE DIFF" "${source:-none}"
    emit_group(){ local tag=$1 colour=$2; shift 2; (($#)) || return 0
                  printf '  %s%s (%d)%s\n' "$colour" "$tag" "$#" "$OFF"
                  printf '    %s\n' "$@" | sort; printf '\n'; }
    emit_group "REGRESSIONS"  "$BAD"  ${regr[@]+"${regr[@]}"}
    emit_group "PROGRESSIONS" "$GOOD" ${prog[@]+"${prog[@]}"}
    emit_group "CHANGED"      "$BOLD" ${chg[@]+"${chg[@]}"}
    emit_group "NEW"          "$BOLD" ${new[@]+"${new[@]}"}
    emit_group "MISSING"      "$BOLD" ${miss[@]+"${miss[@]}"}
    ((shared > 0)) && printf '  %spassing%s  %d of %d shared, was %d, %s\n' \
        "$DIM" "$OFF" "$now" "$shared" "$was" "$(change "$now" "$was")"
    printf '  %s%d regression(s), %d progression(s), %d changed, %d new, %d missing%s\n' \
        "$DIM" ${#regr[@]} ${#prog[@]} ${#chg[@]} ${#new[@]} ${#miss[@]} "$OFF"
    ((REGRESSIONS==0)) && printf '  %sOK -- no regressions vs baseline%s\n' "$GOOD" "$OFF" \
                       || printf '  %sREGRESSED -- %d test(s) that passed in the baseline, or are new, now fail%s\n' \
                              "$BAD" "$REGRESSIONS" "$OFF"
}

write_baseline(){
    local tmp; tmp=$(mktemp)
    baseline_rows > "$tmp"
    local -A NEW
    local suite name status _d
    while IFS=$'\t' read -r suite name status _d; do [[ -n $name ]] && NEW[$suite$'\t'$name]=$status; done < "$RESULTS_TSV"
    { while IFS=$'\t' read -r suite name status; do
          [[ -n $name && -z ${NEW[$suite$'\t'$name]:-} ]] && printf '%s\t%s\t%s\n' "$suite" "$name" "$status"
      done < "$tmp"
      for name in "${!NEW[@]}"; do printf '%s\t%s\n' "$name" "${NEW[$name]}"; done
    } | sort -t$'\t' -k1,1 -k2,2 > "$BASELINE.new"
    mv "$BASELINE.new" "$BASELINE"
    rm -f "$tmp"
    printf '\n  %sbaseline%s written to %s, %d tests recorded\n' \
        "$BOLD" "$OFF" "$BASELINE" "$(wc -l < "$BASELINE")"
}

select_items(){
    ITEMS=$(mktemp)
    discover "$@" > "$ITEMS"
}

refuse_unanswered_selectors(){
    local sel
    for sel; do
        [[ $sel == all ]] || is_suite "$sel" || [[ -n $(discover "$sel") ]] ||
            die "no test answers to '$sel'; one test of a suite is SUITE/NAME, as in repro/$sel"
    done
}

ALL_PROGRAMS="sieve matmul lu recurse strings numerics checks exceptions memory tasking taskflood taskselect taskelse indirect monitor finalizer wraparound"

describe(){ case $1 in
    sieve)      echo "integer arrays, index checks" ;;
    matmul)     echo "dense float, nested loops" ;;
    lu)         echo "LU decomposition, float division" ;;
    recurse)    echo "call and return" ;;
    strings)    echo "slices and character work" ;;
    numerics)   echo "fixed point and 12-digit float" ;;
    checks)     echo "range and index checks in a hot loop" ;;
    exceptions) echo "raise, propagate, handle" ;;
    memory)     echo "allocation and deallocation" ;;
    tasking)    echo "rendezvous throughput" ;;
    taskflood)  echo "task creation and termination" ;;
    indirect)   echo "a call through an access-to-subprogram" ;;
    monitor)    echo "protected procedure, function and entry, uncontended" ;;
    finalizer)  echo "Initialize, Adjust and Finalize driven by the compiler" ;;
    wraparound) echo "modular arithmetic, a power of two and a modulus that is not" ;;
    taskselect) echo "selective wait with an else part (UNMEASURABLE — see taskelse)" ;;
    taskelse)   echo "selective wait with an else part, fixed poll count" ;;
esac; }

comparable(){ case $1 in numerics) return 1 ;; *) return 0 ;; esac; }

concurrent(){ case $1 in tasking|taskflood|taskselect|taskelse) return 0 ;; *) return 1 ;; esac; }

extended(){ case $1 in indirect|monitor|finalizer|wraparound) return 0 ;; *) return 1 ;; esac; }

measure(){
    local out='' t i
    for ((i = 0; i < WARMUP; i++)); do "$@" <"$seed" >/dev/null 2>&1; done
    for ((i = 0; i < REPEATS; i++)); do
        TIMEFORMAT=%R; t=$( { time "$@" <"$seed" >/dev/null 2>&1; } 2>&1 )
        case $t in ''|*[!0-9.]*) continue ;; esac
        out+=$t$'\n'
    done
    [ -n "$out" ] || { printf 'x 0'; return; }
    printf '%s' "$out" | awk '{v[NR]=$1; s+=$1}
        END{ n = NR
             if (n == 0) { printf "x 0"; exit }
             mean = s / n
             for (i = 1; i <= n; i++)
                 for (j = i + 1; j <= n; j++)
                     if (v[j] < v[i]) { hold = v[i]; v[i] = v[j]; v[j] = hold }
             mid = (n % 2) ? v[(n + 1) / 2] : (v[n / 2] + v[n / 2 + 1]) / 2
             for (i = 1; i <= n; i++) spread += (v[i] - mean) * (v[i] - mean)
             sd = (n > 1) ? sqrt(spread / (n - 1)) : 0
             printf "%.3f %.1f", mid, ((mean > 0) ? sd * 100 / mean : 0) }'
}

med(){ local -a v=(); read -r -a v <<<"$1"; printf '%s' "${v[0]:-x}"; }
rsd(){ local -a v=(); read -r -a v <<<"$1"; printf '%s' "${v[1]:-0}"; }

allowed_cpus(){
    local list part a b i
    list=$(taskset -pc $$ 2>/dev/null | sed 's/.*: *//')
    if [ -z "$list" ]; then
        for ((i = 0; i < ncpu; i++)); do printf '%s\n' "$i"; done
        return
    fi
    local -a parts=()
    IFS=',' read -r -a parts <<<"$list"
    for part in ${parts[@]+"${parts[@]}"}; do
        case $part in
            *-*) a=${part%%-*}; b=${part##*-}
                 for ((i = a; i <= b; i++)); do printf '%s\n' "$i"; done ;;
            *)   printf '%s\n' "$part" ;;
        esac
    done
}

pinset(){
    if [ "$NO_PIN" != 1 ] && command -v taskset >/dev/null 2>&1 && taskset -c "$1" true 2>/dev/null
    then printf 'taskset\n-c\n%s\n' "$1"; fi
}

bench_pinning(){
    ncpu=$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 1)
    CPUS=(); mapfile -t CPUS < <(allowed_cpus)
    [ ${#CPUS[@]} -gt 0 ] || CPUS=(0)
    BENCH_CPU=${BENCH_CPU:-${CPUS[${#CPUS[@]}-1]}}
    BENCH_CPUS_TASK=${BENCH_CPUS_TASK:-}
    if [ -z "$BENCH_CPUS_TASK" ]; then
        if [ ${#CPUS[@]} -ge 2 ]
        then BENCH_CPUS_TASK="${CPUS[${#CPUS[@]}-2]},${CPUS[${#CPUS[@]}-1]}"
        else BENCH_CPUS_TASK=$BENCH_CPU; fi
    fi

    PRIO=() PRIO_WHY=''
    if [ "$NO_PIN" != 1 ]; then
        if [ "$RT" = 1 ] && command -v chrt >/dev/null 2>&1 && chrt -f 50 true 2>/dev/null; then
            PRIO=(chrt -f 50); PRIO_WHY=', SCHED_FIFO 50'
        elif command -v nice >/dev/null 2>&1 && nice -n -5 true 2>/dev/null; then
            PRIO=(nice -n -5); PRIO_WHY=', nice -5'
        fi
    fi

    PIN_ONE=(); mapfile -t PIN_ONE < <(pinset "$BENCH_CPU")
    PIN_MANY=(); mapfile -t PIN_MANY < <(pinset "$BENCH_CPUS_TASK")
    PIN_ONE+=(${PRIO[@]+"${PRIO[@]}"}); PIN_MANY+=(${PRIO[@]+"${PRIO[@]}"})
    PIN=(${PIN_ONE[@]+"${PIN_ONE[@]}"})

    if [ ${#PIN_ONE[@]} -eq 0 ]; then PIN_WHY='unpinned'
    else PIN_WHY="pinned to cpu $BENCH_CPU, or cpus $BENCH_CPUS_TASK where the program has tasks${PRIO_WHY}"; fi
}

load_gate(){
    local l; l=$(loadavg); [ -n "$l" ] || return 0
    awk -v l="$l" -v m="$LOAD_MAX" 'BEGIN{exit !(l+0 > m+0)}' || return 0
    if [ "$FORCE" = 1 ]
    then printf '  %sload average is %s, above %s: measuring anyway (FORCE=1)%s\n' "$BAD" "$l" "$LOAD_MAX" "$OFF"
    else die "load average is $l, above LOAD_MAX=$LOAD_MAX; wait for the machine to settle or set FORCE=1"; fi
}

timed_run(){
    local t
    TIMEFORMAT=%R
    t=$( { time ${PIN[@]+"${PIN[@]}"} "$@" <"$seed" >/dev/null 2>&1; } 2>&1 )
    case $t in ''|*[!0-9.]*) return 1 ;; esac
    printf '%s\n' "$t"
}

measure_pair(){
    local a=$1 b=$2 i t
    : > "$BENCH_WORK/samples.a"; : > "$BENCH_WORK/samples.b"
    for ((i = 0; i < CODEGEN_WARMUP; i++)); do
        ${PIN[@]+"${PIN[@]}"} "$a" <"$seed" >/dev/null 2>&1
        [ -n "$b" ] && ${PIN[@]+"${PIN[@]}"} "$b" <"$seed" >/dev/null 2>&1
    done
    for ((i = 0; i < CODEGEN_REPEATS; i++)); do
        if [ -z "$b" ]; then
            t=$(timed_run "$a") && printf '%s\n' "$t" >> "$BENCH_WORK/samples.a"
        elif [ $((i % 2)) -eq 0 ]; then
            t=$(timed_run "$a") && printf '%s\n' "$t" >> "$BENCH_WORK/samples.a"
            t=$(timed_run "$b") && printf '%s\n' "$t" >> "$BENCH_WORK/samples.b"
        else
            t=$(timed_run "$b") && printf '%s\n' "$t" >> "$BENCH_WORK/samples.b"
            t=$(timed_run "$a") && printf '%s\n' "$t" >> "$BENCH_WORK/samples.a"
        fi
    done
    return 0
}

distinguishable(){
    awk -v a="$1" -v am="$2" -v g="$3" -v gm="$4" -v f="$FLOOR" 'BEGIN{
        if (a == "x" || g == "x") exit 1
        if (am + 0 < f + 0) am = f
        if (gm + 0 < f + 0) gm = f
        d = a - g; if (d < 0) d = -d
        exit !(d > am + gm) }'
}

peak_rss(){
    local o
    if o=$(/usr/bin/time -v "$@" <"$seed" 2>&1 >/dev/null); then
        printf '%s' "$o" | awk '/Maximum resident set size/{printf "%.1f", $NF/1024}'
    elif o=$(/usr/bin/time -l "$@" <"$seed" 2>&1 >/dev/null); then
        printf '%s' "$o" | awk '/maximum resident set size/{printf "%.1f", $1/1048576}'
    else printf 'x'; fi
}

install_gnat(){
    if [ "$TA_HOST" = windows ]; then
        gnat_note="no GNAT; get one with Alire (https://alire.ada.dev): alr toolchain --select"
        return 1
    fi
    local s='' c='' try; [ "$(id -u)" -eq 0 ] || s=sudo
    for try in "apt-get:$s apt-get install -y --no-install-recommends gnat" \
               "dnf:$s dnf install -y gcc-gnat" "pacman:$s pacman -S --noconfirm gcc-ada" \
               "zypper:$s zypper install -y gcc-ada" "apk:$s apk add gcc-gnat" "brew:brew install gnat"; do
        command -v "${try%%:*}" >/dev/null 2>&1 && { c=${try#*:}; break; }
    done
    if [ -z "$c" ]; then
        gnat_note="no GNAT, and no package manager (apt-get/dnf/pacman/zypper/apk/brew) to install it with"
        return 1
    fi
    pulse "installing GNAT to compare against"; eval "$c" >/dev/null 2>&1; pulse_stop
    command -v gnatmake >/dev/null 2>&1 && return 0
    gnat_note="tried '${c#* }' but gnatmake is still not on PATH"
    return 1
}

have_gnat(){
    [ "$NO_GNAT" = 1 ] && return 1
    command -v gnatmake >/dev/null 2>&1 || install_gnat
}

corpus_ready(){ ensure_corpus; }

corpus_files(){
    local f; local -a all=()
    for f in "$HERE"/acats/*.ada; do [ -f "$f" ] && all+=("$f"); done
    [ ${#all[@]} -gt 0 ] || return 0
    printf '%s\n' "${all[@]}" | head -n "$CORPUS"
}

load_corpus(){
    CORPUS_FILES=()
    corpus_ready || return 1
    mapfile -t CORPUS_FILES < <(corpus_files)
    [ ${#CORPUS_FILES[@]} -gt 0 ]
}

monster(){
    local n=$1 i
    printf 'with TEXT_IO; use TEXT_IO;\nprocedure Monster is\n'
    printf '   package Int_IO is new Integer_IO (Integer);\n   Seed : Integer;\n   Total : Integer := 0;\n'
    for ((i = 1; i <= n; i++)); do
        printf '   type Kind_%d is (Red_%d, Green_%d, Blue_%d);\n' $i $i $i $i
        printf '   subtype Narrow_%d is Integer range %d .. %d;\n' $i $i $((i + 500))
        printf '   type Rec_%d is record\n      A : Narrow_%d;\n      B : Kind_%d;\n      C : Float;\n   end record;\n' $i $i $i
        printf '   function Fold_%d (X : Integer) return Integer;\n' $i
    done
    for ((i = 1; i <= n; i++)); do
        printf '   function Fold_%d (X : Integer) return Integer is\n      V : Integer := X;\n      R : Rec_%d;\n   begin\n' $i $i
        printf '      R.B := Green_%d;\n      R.C := Float (V mod 7);\n' $i
        printf '      case V mod 4 is\n         when 0 => V := V + %d;\n         when 1 => V := V - %d;\n' $i $i
        printf '         when 2 => V := V * 2 + ((V + %d) - (V - %d) * 1);\n         when others => V := V / 2;\n      end case;\n' $i $i
        printf '      return ((V + 1) * (V + 2) - (V + 3) + Integer (R.C)) mod 1_000_003;\n   end;\n'
    done
    printf 'begin\n   Int_IO.Get (Seed);\n'
    for ((i = 1; i <= n; i++)); do printf '   Total := (Total + Fold_%d (Seed + %d)) mod 1_000_003;\n' $i $i; done
    printf "   Put_Line (\"monster:\" & Integer'Image (Total));\nend;\n"
}

write_programs(){
    mkdir -p "$BENCH_WORK/src"; echo 1 > "$seed"

    cat > "$BENCH_WORK/src/sieve.ada" <<'EOF'
with TEXT_IO; use TEXT_IO;
procedure Sieve is
   package Int_IO is new Integer_IO (Integer);
   Limit : constant := 2_000_000;
   type Flags is array (2 .. Limit) of Boolean;
   Seed  : Integer;
   Prime : Flags;
   Count : Integer := 0;
begin
   Int_IO.Get (Seed);
   for Pass in 1 .. 5 loop
      Count := 0;
      for I in Prime'Range loop Prime (I) := True; end loop;
      for I in Prime'Range loop
         if Prime (I) then
            Count := Count + Seed;
            declare
               J : Integer := I * 2;
            begin
               while J <= Limit loop
                  Prime (J) := False;
                  J := J + I;
               end loop;
            end;
         end if;
      end loop;
   end loop;
   Put_Line ("primes:" & Integer'Image (Count));
end;
EOF

    cat > "$BENCH_WORK/src/matmul.ada" <<'EOF'
with TEXT_IO; use TEXT_IO;
procedure Matmul is
   package Int_IO is new Integer_IO (Integer);
   N : constant := 400;
   type Matrix is array (1 .. N, 1 .. N) of Float;
   Seed    : Integer;
   A, B, C : Matrix;
   Sum     : Float;
begin
   Int_IO.Get (Seed);
   for I in 1 .. N loop
      for J in 1 .. N loop
         A (I, J) := Float (I + J * Seed);
         B (I, J) := Float (I - J);
         C (I, J) := 0.0;
      end loop;
   end loop;
   for I in 1 .. N loop
      for J in 1 .. N loop
         Sum := 0.0;
         for K in 1 .. N loop
            Sum := Sum + A (I, K) * B (K, J);
         end loop;
         C (I, J) := Sum;
      end loop;
   end loop;
   Sum := 0.0;
   for I in 1 .. N loop
      for J in 1 .. N loop Sum := Sum + C (I, J); end loop;
   end loop;
   Put_Line ("checksum:" & Integer'Image (Integer (Sum / 1.0E9)));
end;
EOF

    cat > "$BENCH_WORK/src/lu.ada" <<'EOF'
with TEXT_IO; use TEXT_IO;
procedure LU is
   package Int_IO is new Integer_IO (Integer);
   N     : constant Integer := 1000;
   Last  : constant Integer := N - 1;
   type Matrix is array (1 .. N, 1 .. N) of Float;
   Seed  : Integer;
   A     : Matrix;
   Pivot : Float;
   Total : Float := 0.0;
begin
   Int_IO.Get (Seed);
   for I in 1 .. N loop
      for J in 1 .. N loop
         if I = J then A (I, J) := Float (N + I * Seed);
         else A (I, J) := Float ((I * 7 + J * 3) mod 17) - 8.0; end if;
      end loop;
   end loop;
   for K in 1 .. Last loop
      Pivot := A (K, K);
      for I in K + 1 .. N loop
         A (I, K) := A (I, K) / Pivot;
         for J in K + 1 .. N loop
            A (I, J) := A (I, J) - A (I, K) * A (K, J);
         end loop;
      end loop;
   end loop;
   for I in 1 .. N loop Total := Total + A (I, I); end loop;
   Put_Line ("lu:" & Integer'Image (Integer (Total / 100.0)));
end;
EOF

    cat > "$BENCH_WORK/src/recurse.ada" <<'EOF'
with TEXT_IO; use TEXT_IO;
procedure Recurse is
   package Int_IO is new Integer_IO (Integer);
   Seed  : Integer;
   Total : Integer := 0;
   function Fib (N : Integer) return Integer is
   begin
      if N < 2 then return N; end if;
      return Fib (N - 1) + Fib (N - 2);
   end;
begin
   Int_IO.Get (Seed);
   for I in 1 .. 6 loop
      Total := Total + Fib (30 + Seed);
   end loop;
   Put_Line ("fib:" & Integer'Image (Total));
end;
EOF

    cat > "$BENCH_WORK/src/strings.ada" <<'EOF'
with TEXT_IO; use TEXT_IO;
procedure Strings is
   package Int_IO is new Integer_IO (Integer);
   subtype Line is String (1 .. 64);
   Seed : Integer;
   Buf  : Line := (others => 'a');
   Hits : Integer := 0;
   function Count_Char (S : String; C : Character) return Integer is
      N : Integer := 0;
   begin
      for I in S'Range loop
         if S (I) = C then N := N + 1; end if;
      end loop;
      return N;
   end;
begin
   Int_IO.Get (Seed);
   for Pass in 1 .. 3_000_000 loop
      Buf (1 + ((Pass * Seed) mod 64)) := Character'Val (97 + (Pass mod 26));
      Hits := Hits + Count_Char (Buf (1 .. 32), 'a');
   end loop;
   Put_Line ("hits:" & Integer'Image (Hits));
end;
EOF

    cat > "$BENCH_WORK/src/numerics.ada" <<'EOF'
with TEXT_IO; use TEXT_IO;
procedure Numerics is
   package Int_IO is new Integer_IO (Integer);
   type Money is delta 0.01 range -1_000_000.0 .. 1_000_000.0;
   type Angle is digits 12 range -1.0E9 .. 1.0E9;
   Seed  : Integer;
   Acc   : Money := 0.0;
   Rate  : Money := 0.07;
   Theta : Angle := 0.0;
   Tally : Integer := 0;
begin
   Int_IO.Get (Seed);
   for I in 1 .. 40_000_000 loop
      Acc := Acc + Rate * Seed;
      if Acc > 900_000.0 then Acc := 0.0; end if;
      Theta := Theta + Angle (I mod 1024) * 1.0E-3;
      if Theta > 9.0E8 then Theta := 0.0; end if;
   end loop;
   Tally := Integer (Acc) / 1000 + Integer (Theta / 1.0E6);
   Put_Line ("numerics:" & Integer'Image (Tally));
end;
EOF

    cat > "$BENCH_WORK/src/checks.ada" <<'EOF'
with TEXT_IO; use TEXT_IO;
procedure Checks is
   package Int_IO is new Integer_IO (Integer);
   subtype Small is Integer range 0 .. 999;
   type Table is array (Small) of Small;
   Seed  : Integer;
   T     : Table := (others => 0);
   Idx   : Small := 0;
   Tally : Integer := 0;
begin
   Int_IO.Get (Seed);
   for Pass in 1 .. 60_000 loop
      for I in Small loop
         Idx := Small ((I * 7 + Pass * Seed) mod 1000);
         T (Idx) := Small ((T (Idx) + I + Pass + Seed) mod 997);
      end loop;
   end loop;
   for I in Small loop Tally := (Tally + T (I)) mod 1_000_003; end loop;
   Put_Line ("checks:" & Integer'Image (Tally));
end;
EOF

    cat > "$BENCH_WORK/src/exceptions.ada" <<'EOF'
with TEXT_IO; use TEXT_IO;
procedure Exceptions is
   package Int_IO is new Integer_IO (Integer);
   Trouble : exception;
   Seed    : Integer;
   Caught  : Integer := 0;
   procedure Deep (Level : Integer) is
   begin
      if Level <= 0 then raise Trouble; end if;
      Deep (Level - 1);
   end;
begin
   Int_IO.Get (Seed);
   for I in 1 .. 2_000_000 loop
      begin
         Deep (8 * Seed);
      exception
         when Trouble => Caught := Caught + 1;
      end;
   end loop;
   Put_Line ("caught:" & Integer'Image (Caught));
end;
EOF

    cat > "$BENCH_WORK/src/memory.ada" <<'EOF'
with TEXT_IO, UNCHECKED_DEALLOCATION; use TEXT_IO;
procedure Memory is
   package Int_IO is new Integer_IO (Integer);
   type Node;
   type Link is access Node;
   type Node is record
      Value : Integer;
      Next  : Link;
   end record;
   procedure Free is new Unchecked_Deallocation (Node, Link);
   Seed  : Integer;
   Head  : Link;
   N     : Link;
   Tally : Integer := 0;
begin
   Int_IO.Get (Seed);
   for Pass in 1 .. 3_000 loop
      Head := null;
      for I in 1 .. 5_000 loop
         N := new Node'(Value => I * Seed, Next => Head);
         Head := N;
      end loop;
      while Head /= null loop
         Tally := (Tally + Head.Value) mod 1_000_003;
         N := Head;
         Head := Head.Next;
         Free (N);
      end loop;
   end loop;
   Put_Line ("memory:" & Integer'Image (Tally));
end;
EOF

    cat > "$BENCH_WORK/src/tasking.ada" <<'EOF'
with TEXT_IO; use TEXT_IO;
procedure Tasking is
   package Int_IO is new Integer_IO (Integer);
   Seed  : Integer;
   Total : Integer := 0;
   task Server is
      entry Push (V : Integer);
      entry Drain (V : out Integer);
   end Server;
   task body Server is
      Acc : Integer := 0;
   begin
      loop
         select
            accept Push (V : Integer) do Acc := Acc + V; end Push;
         or
            accept Drain (V : out Integer) do V := Acc; end Drain;
            exit;
         end select;
      end loop;
   end;
begin
   Int_IO.Get (Seed);
   for I in 1 .. 200_000 loop
      Server.Push (Seed);
   end loop;
   Server.Drain (Total);
   Put_Line ("rendezvous:" & Integer'Image (Total));
end;
EOF

    cat > "$BENCH_WORK/src/taskflood.ada" <<'EOF'
with TEXT_IO; use TEXT_IO;
procedure Taskflood is
   package Int_IO is new Integer_IO (Integer);
   Seed  : Integer;
   Total : Integer := 0;
   task type Worker is
      entry Take (V : Integer);
      entry Give (V : out Integer);
   end Worker;
   task body Worker is
      Mine : Integer := 0;
   begin
      accept Take (V : Integer) do Mine := V; end Take;
      for I in 1 .. 50 loop Mine := Mine + I; end loop;
      accept Give (V : out Integer) do V := Mine; end Give;
   end;
begin
   Int_IO.Get (Seed);
   for Round in 1 .. 400 loop
      declare
         Crew : array (1 .. 8) of Worker;
         Got  : Integer;
      begin
         for W in Crew'Range loop Crew (W).Take (W * Seed); end loop;
         for W in Crew'Range loop
            Crew (W).Give (Got);
            Total := (Total + Got) mod 1_000_003;
         end loop;
      end;
   end loop;
   Put_Line ("flood:" & Integer'Image (Total));
end;
EOF

    cat > "$BENCH_WORK/src/taskselect.ada" <<'EOF'
with TEXT_IO; use TEXT_IO;
procedure Taskselect is
   package Int_IO is new Integer_IO (Integer);
   Seed  : Integer;
   Total : Integer := 0;
   task Arbiter is
      entry Left  (V : Integer);
      entry Right (V : Integer);
      entry Done  (V : out Integer);
   end Arbiter;
   task body Arbiter is
      Acc : Integer := 0;
   begin
      loop
         select
            accept Left (V : Integer) do Acc := Acc + V; end Left;
         or
            accept Right (V : Integer) do Acc := Acc - V; end Right;
         or
            accept Done (V : out Integer) do V := Acc; end Done;
            exit;
         else
            Acc := Acc + 1;
         end select;
      end loop;
   end;
begin
   Int_IO.Get (Seed);
   for I in 1 .. 100_000 loop
      if I mod 2 = 0 then Arbiter.Left (Seed); else Arbiter.Right (Seed); end if;
   end loop;
   Arbiter.Done (Total);
   Put_Line ("select: done");
end;
EOF

    cat > "$BENCH_WORK/src/taskelse.ada" <<'EOF'
with TEXT_IO; use TEXT_IO;
procedure Taskelse is
   package Int_IO is new Integer_IO (Integer);
   Seed  : Integer;
   Total : Integer := 0;
   task Poller is
      entry Never (V : Integer);
      entry Done  (V : out Integer);
   end Poller;
   task body Poller is
      Acc : Integer := 0;
   begin
      for I in 1 .. 2_000_000 loop
         select
            accept Never (V : Integer) do Acc := Acc + V; end Never;
         else
            Acc := Acc + 1;
         end select;
      end loop;
      accept Done (V : out Integer) do V := Acc; end Done;
   end;
begin
   Int_IO.Get (Seed);
   Poller.Done (Total);
   Put_Line ("else:" & Integer'Image (Total));
end;
EOF

    cat > "$BENCH_WORK/src/indirect.ada" <<'EOF'
with TEXT_IO; use TEXT_IO;
procedure Indirect is
   package Int_IO is new Integer_IO (Integer);
   type Op is access function (X : Integer) return Integer;
   function Add_One (X : Integer) return Integer;
   function Double  (X : Integer) return Integer;
   function Negate  (X : Integer) return Integer;
   function Square  (X : Integer) return Integer;
   Table : constant array (0 .. 3) of Op :=
     (Add_One'Access, Double'Access, Negate'Access, Square'Access);
   Seed  : Integer;
   Total : Integer := 0;
   function Add_One (X : Integer) return Integer is begin return X + 1; end;
   function Double  (X : Integer) return Integer is begin return X + X; end;
   function Negate  (X : Integer) return Integer is begin return -X; end;
   function Square  (X : Integer) return Integer is begin return X * X; end;
begin
   Int_IO.Get (Seed);
   for I in 1 .. 30_000_000 loop
      Total := (Total + Table (I mod 4) (I mod 512)) mod 1024;
   end loop;
   Put_Line ("indirect:" & Integer'Image (Total));
end;
EOF

    cat > "$BENCH_WORK/src/monitor.ada" <<'EOF'
with TEXT_IO; use TEXT_IO;
procedure Monitor is
   package Int_IO is new Integer_IO (Integer);
   protected Cell is
      procedure Put (X : Integer);
      function  Get return Integer;
      entry     Take (X : out Integer);
   private
      V : Integer := 0;
   end Cell;
   Seed  : Integer;
   Total : Integer := 0;
   Held  : Integer;
   protected body Cell is
      procedure Put (X : Integer) is begin V := (V + X) mod 1024; end Put;
      function  Get return Integer is begin return V; end Get;
      entry     Take (X : out Integer) when True is begin X := V; end Take;
   end Cell;
begin
   Int_IO.Get (Seed);
   for I in 1 .. 4_000_000 loop
      Cell.Put (I mod 512);
      Total := (Total + Cell.Get) mod 1024;
      Cell.Take (Held);
      Total := (Total + Held) mod 1024;
   end loop;
   Put_Line ("monitor:" & Integer'Image (Total));
end;
EOF

    cat > "$BENCH_WORK/src/finalizer.ada" <<'EOF'
with ADA.FINALIZATION; use ADA.FINALIZATION;
with TEXT_IO; use TEXT_IO;
procedure Finalizer is
   package Int_IO is new Integer_IO (Integer);
   Events : Integer := 0;
   package Items is
      type Item is new Controlled with record V : Integer := 0; end record;
      procedure Initialize (I : in out Item);
      procedure Adjust     (I : in out Item);
      procedure Finalize   (I : in out Item);
   end Items;
   use Items;
   Seed : Integer;
   package body Items is
      procedure Initialize (I : in out Item) is begin I.V := Events mod 7; Events := Events + I.V + 1; end Initialize;
      procedure Adjust     (I : in out Item) is begin I.V := (I.V + Events) mod 13; Events := Events + I.V + 3; end Adjust;
      procedure Finalize   (I : in out Item) is begin Events := Events + I.V + 5; end Finalize;
   end Items;
begin
   Int_IO.Get (Seed);
   declare
      Keep : Item;
   begin
      for I in 1 .. 2_000_000 loop
         declare
            Fresh : Item;
         begin
            Fresh.V := I mod 512;
            Keep := Fresh;
         end;
      end loop;
      Events := Events + Keep.V;
   end;
   Put_Line ("finalize:" & Integer'Image (Events));
end;
EOF

    cat > "$BENCH_WORK/src/wraparound.ada" <<'EOF'
with TEXT_IO; use TEXT_IO;
procedure Wraparound is
   package Int_IO is new Integer_IO (Integer);
   type Byte  is mod 256;
   type Odd   is mod 200;
   Seed  : Integer;
   B     : Byte    := 0;
   D     : Odd     := 0;
   Total : Integer := 0;
begin
   Int_IO.Get (Seed);
   for I in 1 .. 10_000_000 loop
      B := B + Byte (I mod 251);
      B := (B * 3) xor 16#5A#;
      D := D * 7 + Odd (I mod 199);
      Total := (Total + Integer (B) + Integer (D)) mod 1024;
   end loop;
   Put_Line ("wraparound:" & Integer'Image (Total));
end;
EOF

    local p
    for p in $ALL_PROGRAMS; do cp "$BENCH_WORK/src/$p.ada" "$BENCH_WORK/src/$p.adb"; done
}

PHASE_NAMES='driver parse resolve check lower read optimize emit link'

PHASE_NAMES='driver parse resolve check lower read optimize emit link'

run_stages(){
    local p i n=0 total=${#PROGRAM_LIST[@]} report
    heading "COMPILE STAGES" "milliseconds in each phase of one compile at -O$OPT, as the compiler reports them (TURBOADA_PHASE_TIMES): the run of median total among $REPEATS"
    printf '  %-11s' program
    printf ' %7s' $PHASE_NAMES
    printf ' %8s %7s %7s\n' total "front %" "back %"; rule 98
    for p in "${PROGRAM_LIST[@]}"; do
        progress $((n++)) "$total" "staging $p"
        for ((i = 0; i < WARMUP; i++)); do
            "$BENCH_TA" "-O$OPT" "$BENCH_WORK/src/$p.ada" -o "$BENCH_WORK/$p.exe" <"$seed" >/dev/null 2>&1
        done
        rm -f "$BENCH_WORK/$p".phases.*
        for ((i = 0; i < REPEATS; i++)); do
            report=$BENCH_WORK/$p.phases.$i
            TURBOADA_PHASE_TIMES=$report "$BENCH_TA" "-O$OPT" "$BENCH_WORK/src/$p.ada" \
                -o "$BENCH_WORK/$p.exe" <"$seed" >/dev/null 2>&1
        done
        clear_line
        phase_row "$p" "$BENCH_WORK/$p".phases.*
    done
    clear_line
    printf '\n  %sfront: parse, resolve, check, lower.  back: read, optimize, emit.  The shares are of one\n' "$DIM"
    printf '  run, so they sum to 100%% with driver and link.  parse includes the lexer.%s\n' "$OFF"
}

phase_row(){
    local p=$1
    shift
    [ -s "${1:-}" ] || { printf '  %-11s  %s\n' "$p" "no report: this compiler does not write TURBOADA_PHASE_TIMES"; return; }
    awk -F'\t' -v p="$p" -v names="$PHASE_NAMES" '
        FNR == 1 { run++ }
        { ns[run, $1] += $2; sum[run] += $2 }
        END {
            for (i = 1; i <= run; i++) order[i] = i
            for (i = 1; i <= run; i++)
                for (j = i + 1; j <= run; j++)
                    if (sum[order[j]] < sum[order[i]]) { hold = order[i]; order[i] = order[j]; order[j] = hold }
            m = order[int((run + 1) / 2)]
            count = split(names, name, " ")
            printf "  %-11s", p
            for (i = 1; i <= count; i++) printf " %7.1f", ns[m, name[i]] / 1e6
            front = ns[m, "parse"] + ns[m, "resolve"] + ns[m, "check"] + ns[m, "lower"]
            back  = ns[m, "read"] + ns[m, "optimize"] + ns[m, "emit"]
            printf " %8.1f %6.1f%% %6.1f%%\n", sum[m] / 1e6, (sum[m] ? front * 100 / sum[m] : 0),
                   (sum[m] ? back * 100 / sum[m] : 0)
        }' "$@"
}

BENCH_BASELINE=$TA_ROOT/bench/baseline.tsv
COUNT_METRICS='compile-instructions run-instructions code-bytes compile-peak-kb run-peak-kb'

instructions(){
    local out
    out=$(valgrind --tool=cachegrind --cache-sim=no --cachegrind-out-file=/dev/null "$@" <"$seed" 2>&1 >/dev/null) || true
    printf '%s\n' "$out" | awk '/I +refs:/ { gsub(/,/, "", $NF); value = $NF } END { printf "%s", (value == "" ? "x" : value) }'
}

code_bytes(){
    local out
    if out=$(size "$1" 2>/dev/null); then printf '%s\n' "$out" | awk 'NR == 2 { printf "%s", $1 }'
    elif [ -f "$1" ]; then wc -c < "$1" | tr -d ' \n'
    else printf x
    fi
}

peak_kb(){
    local megabytes
    megabytes=$(peak_rss "$@")
    case $megabytes in ''|x) printf x ;; *) awk -v m="$megabytes" 'BEGIN { printf "%d", m * 1024 }' ;; esac
}

gated_metric(){ case $2 in *-instructions) ! concurrent "$1" ;; *) return 1 ;; esac; }

run_counts(){
    local bless=$1 p n=0 total=${#PROGRAM_LIST[@]} counts=$BENCH_WORK/counts.tsv exe metric gated regressed
    COUNTS_REGRESSED=0
    command -v valgrind >/dev/null 2>&1 ||
        { printf '\n  %scounts needs valgrind (Cachegrind counts the instructions); it is not installed%s\n' "$BAD" "$OFF"
          COUNTS_REGRESSED=2; return; }
    heading "REPEATABLE COUNTS" "instructions by Cachegrind, the text section in bytes, peak resident memory in KB; -O$OPT"
    : > "$counts"
    for p in "${PROGRAM_LIST[@]}"; do
        progress $((n++)) "$total" "counting $p"
        exe=$BENCH_WORK/$p.count
        printf '%s\tcompile-instructions\t%s\n' "$p" \
            "$(instructions "$BENCH_TA" --ir "$BENCH_WORK/src/$p.ada" -o "$BENCH_WORK/$p.count.ll")" >> "$counts"
        printf '%s\tcompile-peak-kb\t%s\n' "$p" \
            "$(peak_kb "$BENCH_TA" "-O$OPT" "$BENCH_WORK/src/$p.ada" -o "$exe")" >> "$counts"
        [ -x "$exe" ] || [ ! -x "$exe.exe" ] || exe=$exe.exe
        if [ -x "$exe" ]; then
            printf '%s\trun-instructions\t%s\n' "$p" "$(instructions "$exe")" >> "$counts"
            printf '%s\tcode-bytes\t%s\n' "$p" "$(code_bytes "$exe")" >> "$counts"
            printf '%s\trun-peak-kb\t%s\n' "$p" "$(peak_kb "$exe")" >> "$counts"
        else
            for metric in run-instructions code-bytes run-peak-kb; do printf '%s\t%s\tx\n' "$p" "$metric" >> "$counts"; done
        fi
        clear_line
    done
    [ -z "$TSV_DIR" ] || { mkdir -p "$TSV_DIR"; cp "$counts" "$TSV_DIR/counts.tsv"; }

    gated=$BENCH_WORK/gated
    for p in "${PROGRAM_LIST[@]}"; do
        for metric in $COUNT_METRICS; do ! gated_metric "$p" "$metric" || printf '%s\t%s\n' "$p" "$metric"; done
    done > "$gated"

    if [ "$bless" = 1 ]; then
        if grep -q "$(printf '\tx$')" "$counts"; then
            printf '  %snot blessed: a count is missing (x) in %s%s\n' "$BAD" "$counts" "$OFF"
            KEEP_WORK=1 COUNTS_REGRESSED=2
            return
        fi
        mkdir -p "$(dirname -- "$BENCH_BASELINE")"
        if [ -n "$ONLY" ] && [ -f "$BENCH_BASELINE" ]; then
            awk -F'\t' 'FNR == NR { fresh[$1]; next } !($1 in fresh)' "$counts" "$BENCH_BASELINE" > "$BENCH_WORK/kept"
            sort -t$'\t' -k1,1 -k2,2 "$BENCH_WORK/kept" "$counts" > "$BENCH_BASELINE"
        else
            sort -t$'\t' -k1,1 -k2,2 "$counts" > "$BENCH_BASELINE"
        fi
        printf '  %sbaseline%s written to %s, %d counts\n' "$BOLD" "$OFF" "${BENCH_BASELINE#"$TA_ROOT"/}" "$(wc -l < "$BENCH_BASELINE")"
        return
    fi

    printf '  %-11s %-21s %14s %14s %9s  %s\n' program metric baseline now change ''; rule 86
    awk -F'\t' -v threshold="$THRESHOLD" -v good="$GOOD" -v bad="$BAD" -v dim="$DIM" -v off="$OFF" \
        -v verdict="$BENCH_WORK/regressed" '
        FILENAME == ARGV[1] { gate[$1, $2]; next }
        FILENAME == ARGV[2] { was[$1, $2] = $3; next }
        {
            note = ""; change = "-"; old = (($1, $2) in was) ? was[$1, $2] : "-"
            if ($3 == "x") { note = bad "not measured" off; if (($1, $2) in gate) failed++ }
            else if (old != "-" && old + 0 > 0) {
                percent = ($3 - old) * 100 / old
                change = sprintf("%+.2f%%", percent)
                if (($1, $2) in gate) {
                    if (percent > threshold) { note = bad "regressed past " threshold "%" off; failed++ }
                    else if (percent < -threshold) note = good "improved; bless it" off
                } else note = dim "reported, not gated" off
            } else note = dim "no baseline" off
            printf "  %-11s %-21s %14s %14s %9s  %s\n", $1, $2, old, $3, change, note
        }
        END { print failed + 0 > verdict }' "$gated" \
        "$([ -f "$BENCH_BASELINE" ] && echo "$BENCH_BASELINE" || echo /dev/null)" "$counts"
    regressed=$(cat "$BENCH_WORK/regressed" 2>/dev/null || echo 0)
    if [ ! -f "$BENCH_BASELINE" ]; then
        printf '\n  %sno baseline at %s: nothing is compared; %s bench bless writes one%s\n' \
            "$DIM" "${BENCH_BASELINE#"$TA_ROOT"/}" "$SELF" "$OFF"
    elif ((regressed > 0)); then
        printf '\n  %sREGRESSED: %d instruction count(s) rose more than %s%% above the baseline, or went unmeasured%s\n' \
            "$BAD" "$regressed" "$THRESHOLD" "$OFF"
        COUNTS_REGRESSED=1
    else
        printf '\n  %sOK: no instruction count rose more than %s%% above the baseline%s\n' "$GOOD" "$THRESHOLD" "$OFF"
    fi
}

run_parser(){
    local n t lines first='' firstlines=''
    heading "FRONT END AGAINST INPUT SIZE"
    printf '  %-8s %9s %11s %13s %s\n' units lines "front end" "µs per line" ""; rule
    for n in 50 100 200 400 800; do
        progress "$n" 800 "generating and compiling ${n} units"
        monster "$n" > "$BENCH_WORK/src/monster.ada"
        lines=$(wc -l < "$BENCH_WORK/src/monster.ada")
        t=$(med "$(measure "$BENCH_TA" --ir "$BENCH_WORK/src/monster.ada" -o "$BENCH_WORK/monster.ll")")
        clear_line
        [ -z "$first" ] && { first=$t; firstlines=$lines; }
        awk -v n="$n" -v l="$lines" -v t="$t" -v f="$first" -v fl="$firstlines" 'BEGIN{
            per = t*1000000/l
            base = f*1000000/fl
            printf "  %-8s %9s %11s %13.1f %s\n", n, l, t, per,
                   (base>0 ? sprintf("%.2fx the cost per line of the smallest", per/base) : "") }'
    done
    clear_line
    printf '\n  %sCost per line should stay flat. A figure that climbs with size is a\n' "$DIM"
    printf '  super-linear algorithm in the front end, and worth hunting down.%s\n' "$OFF"
}

run_corpus(){
    heading "CORPUS THROUGHPUT"
    load_corpus || { echo "  no corpus available"; return; }
    local n lines secs f finished=0 one peak
    n=${#CORPUS_FILES[@]}
    lines=$(cat "${CORPUS_FILES[@]}" 2>/dev/null | wc -l); : > "$BENCH_WORK/times"
    TIMEFORMAT=%R
    secs=$( { time { for f in "${CORPUS_FILES[@]}"; do
            one=$( { time "$BENCH_TA" --ir "$f" -o "$BENCH_WORK/c.ll" >/dev/null 2>&1; } 2>&1 )
            printf '%s\t%s\n' "$one" "$(basename "$f")" >> "$BENCH_WORK/times"
            finished=$((finished+1)); [ $((finished % 10)) = 0 ] && progress "$finished" "$n" "compiling the suite"
         done ; } ; } 2>&1 | tail -1 )
    clear_line
    printf '  %-22s %s\n' files "$n"
    printf '  %-22s %s\n' lines "$lines"
    printf '  %-22s %s s\n' "wall time" "$secs"
    awk -v l="$lines" -v s="$secs" 'BEGIN{if(s+0>0)printf "  %-22s %d\n","lines per second",l/s}'
    awk -v c="$n" -v s="$secs" 'BEGIN{if(s+0>0)printf "  %-22s %.1f\n","files per second",c/s}'
    heading "SLOWEST INPUTS"
    peak=$(sort -rn "$BENCH_WORK/times" | head -1 | cut -f1)
    sort -rn "$BENCH_WORK/times" | head -n "$SLOWEST" | while IFS=$'\t' read -r t name; do
        printf '  %-18s %7ss  %s\n' "$name" "$t" "$(bar "$(scaled "$t" "$peak" 24)" 24)"
    done
}

run_compare(){
    local other=$1 p a b sa sb n=0 total=${#PROGRAM_LIST[@]} f ref new
    [ -n "$other" ] || die "compare needs the path of another ta binary"
    [ -x "$other" ] || die "cannot run $other"
    heading "AGAINST $(basename "$other")"
    printf '  %-11s %14s %14s %10s   %s\n' program reference "this build" delta ''; rule
    for p in "${PROGRAM_LIST[@]}"; do
        progress $((n++)) "$total" "compiling $p"
        sb=$(measure "$other" "-O$OPT" "$BENCH_WORK/src/$p.ada" -o "$BENCH_WORK/$p.ref")
        sa=$(measure "$BENCH_TA" "-O$OPT" "$BENCH_WORK/src/$p.ada" -o "$BENCH_WORK/$p.new")
        b=$(med "$sb"); a=$(med "$sa"); clear_line
        printf '  %-11s %8s%s %8s%s %s   %s\n' "$p" \
            "$b" "$(spread "$(rsd "$sb")")" "$a" "$(spread "$(rsd "$sa")")" \
            "$(change "$a" "$b")" "$(verdict "$a" "$b" "$(rsd "$sa")" "$(rsd "$sb")")"
    done
    clear_line
    load_corpus || return 0
    TIMEFORMAT=%R
    progress 1 2 "reference over the corpus"
    ref=$( { time { for f in "${CORPUS_FILES[@]}"; do "$other" --ir "$f" -o "$BENCH_WORK/c.ll" >/dev/null 2>&1; done ; } ; } 2>&1 | tail -1 )
    progress 2 2 "this build over the corpus"
    new=$( { time { for f in "${CORPUS_FILES[@]}"; do "$BENCH_TA" --ir "$f" -o "$BENCH_WORK/c.ll" >/dev/null 2>&1; done ; } ; } 2>&1 | tail -1 )
    clear_line; rule
    printf '  %-11s %14s %14s %s\n' corpus "$ref" "$new" "$(change "$new" "$ref")"
}

run_profile(){
    heading "PROFILE"
    load_corpus || { echo "  no corpus available"; return; }
    local sweep=$BENCH_WORK/sweep.sh
    cat > "$sweep" <<EOF
#!/bin/sh
for f do "$BENCH_TA" --ir "\$f" -o "$BENCH_WORK/c.ll" >/dev/null 2>&1; done
EOF
    chmod +x "$sweep"
    if command -v perf >/dev/null 2>&1 && perf stat true >/dev/null 2>&1; then
        pulse "recording with perf"
        perf record -q -o "$BENCH_WORK/perf.data" -- "$sweep" "${CORPUS_FILES[@]}" >/dev/null 2>&1
        pulse_stop
        perf report -i "$BENCH_WORK/perf.data" --stdio --no-children -F overhead,symbol 2>/dev/null \
            | grep -E '^\s+[0-9]' | head -20 | sed 's/^/  /'
        return
    fi
    pulse "building an instrumented compiler"
    gcc -O2 -pg -w -std=gnu2x -o "$BENCH_WORK/ta-pg" "$HERE/turboada.c" -lpthread >/dev/null 2>&1
    pulse_stop
    [ -x "$BENCH_WORK/ta-pg" ] || { echo "  perf is absent and the instrumented build failed"; return; }
    pulse "profiling"
    ( cd "$BENCH_WORK" && for f in "${CORPUS_FILES[@]}"; do "$BENCH_WORK/ta-pg" --ir "$f" -o "$BENCH_WORK/c.ll" >/dev/null 2>&1; done )
    pulse_stop
    if [ -f "$BENCH_WORK/gmon.out" ] && command -v gprof >/dev/null 2>&1; then
        ( cd "$BENCH_WORK" && gprof -b -p "$BENCH_WORK/ta-pg" gmon.out 2>/dev/null | head -22 | sed 's/^/  /' )
    else echo "  no profile was produced"; fi
}

run_codegen(){
    local gnat=$1 suite=${2:-1} p a g am gm na ng oa og n=0 total=${#PROGRAM_LIST[@]} peak=0
    local outcome r note tsv='' cpus=$BENCH_CPU lpk=0 v
    local -a DIALECT
    LOAD_PEAK=0
    if [ -n "$TSV_DIR" ]; then mkdir -p "$TSV_DIR"; tsv=$TSV_DIR/suite$suite.tsv
        printf 'program\tta_med\tta_mad\tgnat_med\tgnat_mad\tdistinguishable\tratio\toutput\tsamples\tcpus\tload_peak\n' > "$tsv"
    fi
    if [ "$SUITES" -gt 1 ]
    then heading "GENERATED CODE — suite $suite of $SUITES" "median ± MAD of $CODEGEN_REPEATS interleaved repetitions, $PIN_WHY"
    else heading "GENERATED CODE" "median ± MAD of $CODEGEN_REPEATS interleaved repetitions, $PIN_WHY"; fi
    if [ "$gnat" = 1 ]
    then printf '  %-11s %15s %15s %7s  %-17s %s\n' program 'ta (s)' 'gnat (s)' ratio verdict stresses
    else printf '  %-11s %15s  %s\n' program 'ta (s)' stresses; fi
    rule
    for p in "${PROGRAM_LIST[@]}"; do
        progress $((n++)) "$total" "$p"
        if ! "$BENCH_TA" "-O$OPT" \
               "$BENCH_WORK/src/$p.ada" -o "$BENCH_WORK/$p.a83" >/dev/null 2>&1; then
            clear_line; printf '  %-11s %14s\n' "$p" "build failed"
            eval "T_$p=x G_$p=x R_${suite}_$p=- D_${suite}_$p=0"; continue
        fi
        g=x gm=x ng=0 og=''
        if concurrent "$p"
        then PIN=(${PIN_MANY[@]+"${PIN_MANY[@]}"}); cpus=$BENCH_CPUS_TASK
        else PIN=(${PIN_ONE[@]+"${PIN_ONE[@]}"});  cpus=$BENCH_CPU; fi
        load_watch_start
        if [ "$gnat" = 1 ] &&
           ( cd "$BENCH_WORK/src" && gnatmake -q "-O$OPT" "$p.adb" -o "$BENCH_WORK/$p.gnat" ) >/dev/null 2>&1
        then measure_pair "$BENCH_WORK/$p.a83" "$BENCH_WORK/$p.gnat"
             read -r g gm ng <<<"$(stats "$BENCH_WORK/samples.b")"
        else measure_pair "$BENCH_WORK/$p.a83" ''; fi
        load_watch_stop; lpk=$LOAD_LAST
        read -r a am na <<<"$(stats "$BENCH_WORK/samples.a")"
        oa=$("$BENCH_WORK/$p.a83" <"$seed" 2>&1 | head -1)
        [ "$g" = x ] || og=$("$BENCH_WORK/$p.gnat" <"$seed" 2>&1 | head -1)
        eval "T_$p=\$a G_$p=\$g AM_$p=\$am GM_$p=\$gm"
        clear_line
        if [ "$gnat" = 1 ]; then
            note=same
            if [ "$g" != x ] && [ "$oa" != "$og" ]
            then comparable "$p" && note=DIFFERS || note=representation; fi
            if distinguishable "$a" "$am" "$g" "$gm"; then
                r=$(awk -v a="$a" -v b="$g" 'BEGIN{printf "%.2f", a/b}')
                outcome=$(speedup "$a" "$g")
                case $outcome in *faster) outcome="$GOOD$outcome$OFF" ;; *slower) outcome="$BAD$outcome$OFF" ;; esac
                eval "R_${suite}_$p=\$r D_${suite}_$p=1"
            else
                r='-'; outcome="${DIM}indistinguishable$OFF"
                eval "R_${suite}_$p=- D_${suite}_$p=0"
            fi
            eval "MA_${suite}_$p=\$a MG_${suite}_$p=\$g"
            printf '  %-11s %s %s %7s  %-17s %s' "$p" "$(pm "$a" "$am")" "$(pm "$g" "$gm")" \
                "$r" "$outcome" "$(describe "$p")"
            case $note in DIFFERS) printf '  %sOUTPUT DIFFERS%s' "$BAD" "$OFF" ;;
                          representation) printf '  %s(totals differ — the standard lets a fixed point type pick its own small)%s' \
                              "$DIM" "$OFF" ;; esac
            awk -v l="$lpk" -v m="$LOAD_MAX" 'BEGIN{exit !(l+0 > m+0)}' &&
                printf '  %s! load reached %s while measuring%s' "$BAD" "$lpk" "$OFF"
            printf '\n'
            [ -n "$tsv" ] && printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s/%s\t%s\t%s\n' \
                "$p" "$a" "$am" "$g" "$gm" \
                "$(eval "printf %s \$D_${suite}_$p")" "$r" "$note" "$na" "$ng" "$cpus" "$lpk" >> "$tsv"
        else
            printf '  %-11s %s  %s\n' "$p" "$(pm "$a" "$am")" "$(describe "$p")"
            [ -n "$tsv" ] && printf '%s\t%s\t%s\t-\t-\t-\t-\t-\t%s/0\t%s\t%s\n' "$p" "$a" "$am" "$na" "$cpus" "$lpk" >> "$tsv"
        fi
    done
    clear_line
    printf '\n  %sload%s    %s at the end of suite %s, %s at its worst while measuring%s\n' \
        "$DIM" "$OFF" "$(loadavg)" "$suite" "$LOAD_PEAK" \
        "$(awk -v l="$LOAD_PEAK" -v m="$LOAD_MAX" 'BEGIN{print (l+0>m+0)?" — SOMETHING ELSE WAS RUNNING, TREAT THIS SUITE AS SUSPECT":""}')"
    [ "$gnat" = 1 ] || return 0
    heading "SIDE BY SIDE"
    for p in "${PROGRAM_LIST[@]}"; do
        eval "a=\${T_$p:-x}"; eval "g=\${G_$p:-x}"
        for v in "$a" "$g"; do
            case $v in x) ;; *) awk -v v="$v" -v m="$peak" 'BEGIN{exit !(v>m)}' && peak=$v ;; esac
        done
    done
    for p in "${PROGRAM_LIST[@]}"; do
        eval "a=\${T_$p:-x}"; eval "g=\${G_$p:-x}"; eval "n=\${D_${suite}_$p:-0}"
        [ "$a" = x ] && continue
        outcome=$(speedup "$a" "$g"); [ "$n" = 1 ] || outcome='indistinguishable'
        printf '  %-11s %s%-5s%s %s %7s  %s\n' "$p" "$BOLD" ta "$OFF" \
            "$(bar "$(scaled "$a" "$peak" 30)" 30)" "$a" "$outcome"
        [ "$g" = x ] && continue
        printf '  %-11s %s%-5s%s %s %7s\n' '' "$DIM" gnat "$OFF" \
            "$(bar "$(scaled "$g" "$peak" 30)" 30)" "$g"
    done
    return 0
}

run_codegen_suites(){
    local gnat=$1 s
    load_gate
    for ((s = 1; s <= SUITES; s++)); do run_codegen "$gnat" "$s"; done
    [ "$SUITES" -gt 1 ] && [ "$gnat" = 1 ] && run_stability
    return 0
}

run_stability(){
    local p r1 r2 d1 d2 a1 g1 a2 g2
    heading "SUITE AGAINST SUITE" "the same ratio measured twice, as the check that it is real"
    printf '  %-11s %9s %9s %10s  %s\n' program 'suite 1' 'suite 2' drift ''; rule
    for p in "${PROGRAM_LIST[@]}"; do
        eval "r1=\${R_1_$p:-x} r2=\${R_2_$p:-x} d1=\${D_1_$p:-0} d2=\${D_2_$p:-0}"
        eval "a1=\${MA_1_$p:-x} g1=\${MG_1_$p:-x} a2=\${MA_2_$p:-x} g2=\${MG_2_$p:-x}"
        [ "$r1" = x ] && continue
        if [ "$d1" != 1 ] || [ "$d2" != 1 ]; then
            printf '  %-11s %9s %9s %10s  %s\n' "$p" "$r1" "$r2" '-' \
                "$([ "$d1" = "$d2" ] && echo 'indistinguishable in both suites' \
                   || echo 'DISTINGUISHABLE IN ONE SUITE ONLY — not published')"
            continue
        fi
        awk -v p="$p" -v a1="$a1" -v g1="$g1" -v a2="$a2" -v g2="$g2" 'BEGIN{
            r1 = a1 / g1; r2 = a2 / g2; d = (r2 - r1) * 100 / r1
            printf "  %-11s %9.3f %9.3f %+9.1f%%  %s\n", p, r1, r2, d,
                ((d < 0 ? -d : d) <= 10) ? "stable" \
                                         : "UNSTABLE — NO RATIO SHOULD BE PUBLISHED FOR THIS ROW" }'
    done
}

run_memory(){
    local p c r n=0 total=${#PROGRAM_LIST[@]}
    heading "PEAK MEMORY" "megabytes"
    printf '  %-11s %14s %14s  %s\n' program "compiling it" "running it" stresses; rule
    for p in "${PROGRAM_LIST[@]}"; do
        progress $((n++)) "$total" "$p"
        c=$(peak_rss "$BENCH_TA" "-O$OPT" "$BENCH_WORK/src/$p.ada" -o "$BENCH_WORK/$p.mem")
        r=x; [ -x "$BENCH_WORK/$p.mem" ] && r=$(peak_rss "$BENCH_WORK/$p.mem")
        clear_line
        printf '  %-11s %14s %14s  %s\n' "$p" "${c:-x}" "${r:-x}" "$(describe "$p")"
    done
    clear_line
}

STRESS_WORKLOADS='overloads   compile  300 overloads of one name and 1200 calls of it
enum        compile  an enumeration of 30000 literals in a subprogram
enum_pkg    compile  the same in the visible part of a package
params      compile  a subprogram of 10000 formal parameters
params_spec compile  the same with a separate declaration before the body
package     compile  a package of 30000 visible declarations
bind        bind     a library file of 8000 dependences
bind_stubs  bind     the same with 8000 body stubs'

stress_literals(){
    awk -v n="$1" 'BEGIN { for (k = 1; k <= n; k++)
        printf "%s%s", (k % 10 == 1 ? "     " : " "), "L" k (k == n ? ");\n" : (k % 10 == 0 ? ",\n" : ","))
    }'
}

stress_formals(){
    awk -v n="$1" -v closing="$2" 'BEGIN { print "  procedure P ("
        for (k = 1; k <= n; k++) printf "     A%d : INTEGER%s\n", k, (k < n ? ";" : ")" closing) }'
}

stress_library_file(){
    local dir=$1 dependences=$2 stubs=$3
    printf 'package Dep is\n  X : Integer := 1;\nend Dep;\n' > "$dir/dep.ads"
    printf 'with Dep;\nprocedure Main is\n  procedure Sub is separate;\nbegin\n  Dep.X := 2; Sub;\nend Main;\n' > "$dir/main.adb"
    ( cd "$dir" && "$BENCH_TA" --ir dep.ads -o dep.ll && "$BENCH_TA" --ir main.adb -o main.ll ) >/dev/null 2>&1
    [ -f "$dir/main.ali" ] || return 1
    awk -v dependences="$dependences" -v stubs="$stubs" '
        /^ST / { for (k = 1; k <= stubs; k++) { line = $0; sub(/Sub/, sprintf("Sub_%05d", k), line); print line }
                 next }
        /^W /  { for (k = 1; k <= dependences; k++) { line = $0; gsub(/[Dd]ep/, sprintf("dep_%05d", k), line)
                                                      print line }
                 next }
        { print }' "$dir/main.ali" > "$dir/main.ali.wide" && mv "$dir/main.ali.wide" "$dir/main.ali"
    rm -f "$dir/dep.ali" "$dir/dep.ll" "$dir/main.ll"
}

stress_workload(){
    local name=$1 dir=$2
    mkdir -p "$dir"
    case $name in
        overloads)
            awk 'BEGIN { n = 300; m = 1200
                print "with TEXT_IO; use TEXT_IO;"; print "procedure OVERLOADS is"
                for (k = 1; k <= n; k++) printf "  type T%d is new INTEGER;\n", k
                for (k = 1; k <= n; k++) printf "  V%d : T%d := 0;\n", k, k
                print "  SUM : INTEGER := 0;"
                for (k = 1; k <= n; k++)
                    printf "  function F (X : T%d) return INTEGER is begin return %d; end F;\n", k, k
                print "begin"
                for (c = 0; c < m; c++) printf "  SUM := SUM + F (V%d);\n", c % n + 1
                print "  PUT_LINE (\"sum =\" & INTEGER'"'"'IMAGE (SUM));"; print "end OVERLOADS;" }' \
                > "$dir/unit.ada" ;;
        enum)
            { printf 'procedure BIG_ENUM is\n  type E is (\n'; stress_literals 30000
              printf '  X : E := L1;\nbegin\n  X := E'"'"'LAST;\n'
              printf '  if E'"'"'POS (X) /= 29999 then\n    raise PROGRAM_ERROR;\n  end if;\nend BIG_ENUM;\n'
            } > "$dir/unit.ada" ;;
        enum_pkg)
            { printf 'package BIG_ENUM_PKG is\n  type E is (\n'; stress_literals 30000
              printf '  FIRST : constant E := L1;\nend BIG_ENUM_PKG;\n'; } > "$dir/unit.ada" ;;
        params|params_spec)
            { printf 'procedure MANY_PARAMS is\n'
              [ "$name" = params ] || stress_formals 10000 ';'
              stress_formals 10000 ' is'
              printf '  begin\n    null;\n  end P;\nbegin\n  null;\nend MANY_PARAMS;\n'; } > "$dir/unit.ada" ;;
        package)
            awk 'BEGIN { print "package BIG_PACKAGE is"
                for (k = 1; k <= 30000; k++) printf "  V%d : INTEGER := %d;\n", k, k
                print "end BIG_PACKAGE;" }' > "$dir/unit.ada" ;;
        bind)       stress_library_file "$dir" 8000 0 ;;
        bind_stubs) stress_library_file "$dir" 8000 8000 ;;
    esac
}

run_stress(){
    local name kind what dir t m n=0
    local -a command
    heading "COMPILE-TIME STRESS" "one large input of each shape; median wall time and peak memory of the front end or the binder"
    printf '  %-12s %10s %10s  %s\n' workload seconds megabytes shape; rule 96
    while read -r name kind what; do
        [ -n "$name" ] || continue
        progress $((n++)) 8 "$name"
        dir=$BENCH_WORK/stress/$name
        if ! stress_workload "$name" "$dir"; then
            clear_line; printf '  %-12s %10s %10s  %s\n' "$name" x x "could not be generated"; continue
        fi
        if [ "$kind" = bind ]
        then command=("$BENCH_TA" --bind "$dir" main)
        else command=("$BENCH_TA" --ir "$dir/unit.ada" -o "$dir/unit.ll"); fi
        t=$(med "$(measure "${command[@]}")")
        m=$(peak_rss "${command[@]}")
        clear_line
        printf '  %-12s %10s %10s  %s\n' "$name" "$t" "${m:-x}" "$what"
    done <<< "$STRESS_WORKLOADS"
    clear_line
}

OVERHEAD_PROGRAMS='ovh_exceptions ovh_tasks ovh_access ovh_controlled ovh_arrays ovh_arrays2 ovh_fatptr'

write_overhead_programs(){
    mkdir -p "$1"
    cat > "$1/ovh_exceptions.adb" <<'EOF'
with Ada.Calendar; use Ada.Calendar;
with Text_IO; use Text_IO;
procedure Ovh_Exceptions is
   package Int_IO is new Integer_IO (Integer);
   Seed : Integer;
   procedure Consume (X : Integer);
   pragma Import (C, Consume, "ovh_consume");

   generic
      with procedure Op (I : Integer);
   procedure Time_It (Name : String);
   procedure Time_It (Name : String) is
      N     : Integer := 16;
      Best  : Duration;
      Took  : Duration;
      Start : Time;
   begin
      loop
         Start := Clock;
         for I in 1 .. N loop Op (I); end loop;
         Took := Clock - Start;
         exit when Took >= 0.01 or N >= 400_000_000;
         N := N * 4;
      end loop;
      Best := Took;
      for Rep in 1 .. 2 loop
         Start := Clock;
         for I in 1 .. N loop Op (I); end loop;
         Took := Clock - Start;
         if Took < Best then Best := Took; end if;
      end loop;
      Put_Line (Name & Integer'Image (Integer (Float (Best) * 1.0E10 / Float (N))));
   end Time_It;

   Trouble : exception;
   subtype Small is Integer range 0 .. 9;
   procedure Plain is
   begin
      Consume (Seed);
   end Plain;
   procedure Guarded is
   begin
      Consume (Seed);
   exception
      when Trouble => Consume (0);
   end Guarded;
   procedure Thrower is
   begin
      if Seed > 0 then raise Trouble; end if;
      Consume (1);
   end Thrower;
   procedure Deep (Level : Integer) is
   begin
      if Level <= 0 then raise Trouble; end if;
      Deep (Level - 1);
      Consume (1);
   end Deep;
   procedure Checked is
      X : Small;
   begin
      X := Seed * 100;
      Consume (X);
   end Checked;

   procedure Op_Call_Without_Handler (I : Integer) is
   begin
      Plain;
   end Op_Call_Without_Handler;
   procedure Time_Call_Without_Handler is new Time_It (Op_Call_Without_Handler);

   procedure Op_Call_With_Handler (I : Integer) is
   begin
      Guarded;
   end Op_Call_With_Handler;
   procedure Time_Call_With_Handler is new Time_It (Op_Call_With_Handler);

   procedure Op_Raise_Same_Frame (I : Integer) is
   begin
      begin
         if Seed > 0 then raise Trouble; end if;
      exception
         when Trouble => Consume (1);
      end;
   end Op_Raise_Same_Frame;
   procedure Time_Raise_Same_Frame is new Time_It (Op_Raise_Same_Frame);

   procedure Op_Raise_One_Frame_Up (I : Integer) is
   begin
      begin
         Thrower;
      exception
         when Trouble => Consume (1);
      end;
   end Op_Raise_One_Frame_Up;
   procedure Time_Raise_One_Frame_Up is new Time_It (Op_Raise_One_Frame_Up);

   procedure Op_Raise_Ten_Frames_Up (I : Integer) is
   begin
      begin
         Deep (10 * Seed);
      exception
         when Trouble => Consume (1);
      end;
   end Op_Raise_Ten_Frames_Up;
   procedure Time_Raise_Ten_Frames_Up is new Time_It (Op_Raise_Ten_Frames_Up);

   procedure Op_Failed_Range_Check (I : Integer) is
   begin
      begin
         Checked;
      exception
         when Constraint_Error => Consume (1);
      end;
   end Op_Failed_Range_Check;
   procedure Time_Failed_Range_Check is new Time_It (Op_Failed_Range_Check);

begin
   Int_IO.Get (Seed);
   Time_Call_Without_Handler ("exceptions.call_without_handler");
   Time_Call_With_Handler ("exceptions.call_with_handler");
   Time_Raise_Same_Frame ("exceptions.raise_same_frame");
   Time_Raise_One_Frame_Up ("exceptions.raise_one_frame_up");
   Time_Raise_Ten_Frames_Up ("exceptions.raise_ten_frames_up");
   Time_Failed_Range_Check ("exceptions.failed_range_check");
   Put_Line ("done");
end Ovh_Exceptions;
EOF

    cat > "$1/ovh_tasks.adb" <<'EOF'
with Ada.Calendar; use Ada.Calendar;
with Text_IO; use Text_IO;
procedure Ovh_Tasks is
   package Int_IO is new Integer_IO (Integer);
   Seed : Integer;
   procedure Consume (X : Integer);
   pragma Import (C, Consume, "ovh_consume");

   generic
      with procedure Op (I : Integer);
   procedure Time_It (Name : String);
   procedure Time_It (Name : String) is
      N     : Integer := 16;
      Best  : Duration;
      Took  : Duration;
      Start : Time;
   begin
      loop
         Start := Clock;
         for I in 1 .. N loop Op (I); end loop;
         Took := Clock - Start;
         exit when Took >= 0.3 or N >= 400_000_000;
         N := N * 4;
      end loop;
      Best := Took;
      for Rep in 1 .. 2 loop
         Start := Clock;
         for I in 1 .. N loop Op (I); end loop;
         Took := Clock - Start;
         if Took < Best then Best := Took; end if;
      end loop;
      Put_Line (Name & Integer'Image (Integer (Float (Best) * 1.0E10 / Float (N))));
   end Time_It;

   task type Empty;
   task body Empty is
   begin
      null;
   end Empty;
   task Server is
      entry Ping;
      entry Swap (X : in out Integer);
      entry Left;
      entry Right;
      entry Stop;
   end Server;
   task body Server is
   begin
      loop
         select
            accept Ping;
         or
            accept Swap (X : in out Integer) do
               X := X + 1;
            end Swap;
         or
            accept Left;
         or
            accept Right;
         or
            accept Stop;
            exit;
         end select;
      end loop;
   end Server;
   task Pinger is
      entry Ping;
      entry Stop;
   end Pinger;
   task body Pinger is
   begin
      loop
         select
            accept Ping;
         or
            accept Stop;
            exit;
         end select;
      end loop;
   end Pinger;
   protected Lock is
      procedure Bump;
      function Get return Integer;
      entry Take;
   private
      Count : Integer := 0;
   end Lock;
   protected body Lock is
      procedure Bump is
      begin
         Count := (Count + Seed) mod 1_000_000;
      end Bump;
      function Get return Integer is
      begin
         return Count;
      end Get;
      entry Take when True is
      begin
         Count := (Count + 1) mod 1_000_000;
      end Take;
   end Lock;
   Token : Integer := 0;

   procedure Op_Create_Activate_Terminate (I : Integer) is
   begin
      declare
         T : Empty;
      begin
         null;
      end;
   end Op_Create_Activate_Terminate;
   procedure Time_Create_Activate_Terminate is new Time_It (Op_Create_Activate_Terminate);

   procedure Op_Rendezvous_Accept (I : Integer) is
   begin
      Pinger.Ping;
   end Op_Rendezvous_Accept;
   procedure Time_Rendezvous_Accept is new Time_It (Op_Rendezvous_Accept);

   procedure Op_Rendezvous_Select_Of_Five (I : Integer) is
   begin
      Server.Ping;
   end Op_Rendezvous_Select_Of_Five;
   procedure Time_Rendezvous_Select_Of_Five is new Time_It (Op_Rendezvous_Select_Of_Five);

   procedure Op_Rendezvous_In_Out_Parameter (I : Integer) is
   begin
      Server.Swap (Token);
   end Op_Rendezvous_In_Out_Parameter;
   procedure Time_Rendezvous_In_Out_Parameter is new Time_It (Op_Rendezvous_In_Out_Parameter);

   procedure Op_Protected_Procedure (I : Integer) is
   begin
      Lock.Bump;
   end Op_Protected_Procedure;
   procedure Time_Protected_Procedure is new Time_It (Op_Protected_Procedure);

   procedure Op_Protected_Function (I : Integer) is
   begin
      Consume (Lock.Get);
   end Op_Protected_Function;
   procedure Time_Protected_Function is new Time_It (Op_Protected_Function);

   procedure Op_Protected_Entry_Open_Barrier (I : Integer) is
   begin
      Lock.Take;
   end Op_Protected_Entry_Open_Barrier;
   procedure Time_Protected_Entry_Open_Barrier is new Time_It (Op_Protected_Entry_Open_Barrier);

begin
   Int_IO.Get (Seed);
   Time_Create_Activate_Terminate ("tasks.create_activate_terminate");
   Time_Rendezvous_Accept ("tasks.rendezvous_accept");
   Time_Rendezvous_Select_Of_Five ("tasks.rendezvous_select_of_five");
   Time_Rendezvous_In_Out_Parameter ("tasks.rendezvous_in_out_parameter");
   Time_Protected_Procedure ("tasks.protected_procedure");
   Time_Protected_Function ("tasks.protected_function");
   Time_Protected_Entry_Open_Barrier ("tasks.protected_entry_open_barrier");
   Server.Stop;
   Pinger.Stop;
   Consume (Token mod 1000);
   Put_Line ("done");
end Ovh_Tasks;
EOF

    cat > "$1/ovh_access.adb" <<'EOF'
with Ada.Calendar; use Ada.Calendar;
with Ada.Finalization;
with Unchecked_Deallocation;
with Text_IO; use Text_IO;
procedure Ovh_Access is
   package Int_IO is new Integer_IO (Integer);
   Seed : Integer;
   procedure Consume (X : Integer);
   pragma Import (C, Consume, "ovh_consume");

   generic
      with procedure Op (I : Integer);
   procedure Time_It (Name : String);
   procedure Time_It (Name : String) is
      N     : Integer := 16;
      Best  : Duration;
      Took  : Duration;
      Start : Time;
   begin
      loop
         Start := Clock;
         for I in 1 .. N loop Op (I); end loop;
         Took := Clock - Start;
         exit when Took >= 0.01 or N >= 400_000_000;
         N := N * 4;
      end loop;
      Best := Took;
      for Rep in 1 .. 2 loop
         Start := Clock;
         for I in 1 .. N loop Op (I); end loop;
         Took := Clock - Start;
         if Took < Best then Best := Took; end if;
      end loop;
      Put_Line (Name & Integer'Image (Integer (Float (Best) * 1.0E10 / Float (N))));
   end Time_It;

   type Node;
   type Link is access Node;
   type Node is record
      Value : Integer;
      Next  : Link;
   end record;
   procedure Free is new Unchecked_Deallocation (Node, Link);
   type String_Access is access String;
   procedure Free is new Unchecked_Deallocation (String, String_Access);
   package Ctl is
      type Item is new Ada.Finalization.Controlled with record
         V : Integer := 0;
      end record;
      procedure Finalize (X : in out Item);
   end Ctl;
   package body Ctl is
      procedure Finalize (X : in out Item) is
      begin
         Consume (X.V);
      end Finalize;
   end Ctl;
   type Item_Access is access Ctl.Item;
   procedure Free is new Unchecked_Deallocation (Ctl.Item, Item_Access);
   Ring    : array (0 .. 63) of Link;
   Strings : array (0 .. 63) of String_Access;
   Items   : array (0 .. 63) of Item_Access;
   Head    : Link;

   procedure Op_New_And_Free_Record (I : Integer) is
   begin
      if Ring (I mod 64) /= null then
         Consume (Ring (I mod 64).Value);
         Free (Ring (I mod 64));
      end if;
      Ring (I mod 64) := new Node'(Value => Seed, Next => null);
   end Op_New_And_Free_Record;
   procedure Time_New_And_Free_Record is new Time_It (Op_New_And_Free_Record);

   procedure Op_New_And_Free_String (I : Integer) is
   begin
      if Strings (I mod 64) /= null then
         Consume (Strings (I mod 64)'Length);
         Free (Strings (I mod 64));
      end if;
      Strings (I mod 64) := new String'(1 .. 16 + Seed => 'x');
   end Op_New_And_Free_String;
   procedure Time_New_And_Free_String is new Time_It (Op_New_And_Free_String);

   procedure Op_New_And_Free_Controlled (I : Integer) is
   begin
      if Items (I mod 64) /= null then
         Free (Items (I mod 64));
      end if;
      Items (I mod 64) := new Ctl.Item;
      Items (I mod 64).V := Seed;
   end Op_New_And_Free_Controlled;
   procedure Time_New_And_Free_Controlled is new Time_It (Op_New_And_Free_Controlled);

   procedure Op_Local_Collection_100_New (I : Integer) is
   begin
      declare
         type Local_Link is access Node;
         L : Local_Link;
      begin
         for K in 1 .. 100 loop
            L := new Node'(Value => K * Seed, Next => null);
            Consume (L.Value);
         end loop;
      end;
   end Op_Local_Collection_100_New;
   procedure Time_Local_Collection_100_New is new Time_It (Op_Local_Collection_100_New);

   procedure Op_Storage_Size_Pool_100_New (I : Integer) is
   begin
      declare
         type Pool_Link is access Node;
         for Pool_Link'Storage_Size use 4_096;
         L : Pool_Link;
      begin
         for K in 1 .. 100 loop
            L := new Node'(Value => K * Seed, Next => null);
            Consume (L.Value);
         end loop;
      end;
   end Op_Storage_Size_Pool_100_New;
   procedure Time_Storage_Size_Pool_100_New is new Time_It (Op_Storage_Size_Pool_100_New);

   procedure Op_Walk_List_1000 (I : Integer) is
   begin
      declare
         P : Link := Head;
      begin
         while P /= null loop
            Consume (P.Value);
            P := P.Next;
         end loop;
      end;
   end Op_Walk_List_1000;
   procedure Time_Walk_List_1000 is new Time_It (Op_Walk_List_1000);

begin
   Int_IO.Get (Seed);
   for K in 1 .. 1_000 loop
      Head := new Node'(Value => K, Next => Head);
   end loop;
   Time_New_And_Free_Record ("access.new_and_free_record");
   Time_New_And_Free_String ("access.new_and_free_string");
   Time_New_And_Free_Controlled ("access.new_and_free_controlled");
   Time_Local_Collection_100_New ("access.local_collection_100_new");
   Time_Storage_Size_Pool_100_New ("access.storage_size_pool_100_new");
   Time_Walk_List_1000 ("access.walk_list_1000");
   Put_Line ("done");
end Ovh_Access;
EOF

    cat > "$1/ovh_controlled.adb" <<'EOF'
with Ada.Calendar; use Ada.Calendar;
with Ada.Finalization;
with Text_IO; use Text_IO;
procedure Ovh_Controlled is
   package Int_IO is new Integer_IO (Integer);
   Seed : Integer;
   procedure Consume (X : Integer);
   pragma Import (C, Consume, "ovh_consume");

   generic
      with procedure Op (I : Integer);
   procedure Time_It (Name : String);
   procedure Time_It (Name : String) is
      N     : Integer := 16;
      Best  : Duration;
      Took  : Duration;
      Start : Time;
   begin
      loop
         Start := Clock;
         for I in 1 .. N loop Op (I); end loop;
         Took := Clock - Start;
         exit when Took >= 0.01 or N >= 400_000_000;
         N := N * 4;
      end loop;
      Best := Took;
      for Rep in 1 .. 2 loop
         Start := Clock;
         for I in 1 .. N loop Op (I); end loop;
         Took := Clock - Start;
         if Took < Best then Best := Took; end if;
      end loop;
      Put_Line (Name & Integer'Image (Integer (Float (Best) * 1.0E10 / Float (N))));
   end Time_It;

   package Ctl is
      type Item is new Ada.Finalization.Controlled with record
         V : Integer := 0;
      end record;
      procedure Initialize (X : in out Item);
      procedure Adjust     (X : in out Item);
      procedure Finalize   (X : in out Item);
      function Make (V : Integer) return Item;
   end Ctl;
   package body Ctl is
      procedure Initialize (X : in out Item) is
      begin
         Consume (1);
      end Initialize;
      procedure Adjust (X : in out Item) is
      begin
         Consume (2);
      end Adjust;
      procedure Finalize (X : in out Item) is
      begin
         Consume (X.V);
      end Finalize;
      function Make (V : Integer) return Item is
         R : Item;
      begin
         R.V := V;
         return R;
      end Make;
   end Ctl;
   use Ctl;
   type Plain is record
      V : Integer := 0;
   end record;
   type Holder is record
      Count : Integer := 0;
      Part  : Item;
   end record;
   type Item_Array is array (1 .. 100) of Item;
   type Plain_Array is array (1 .. 100) of Plain;
   Keep : Item;
   procedure Touch (P : in out Plain) is
   begin
      Consume (P.V);
   end Touch;
   procedure Touch (X : in out Item) is
   begin
      Consume (X.V);
   end Touch;

   procedure Op_Baseline_Plain_Record_Scope (I : Integer) is
   begin
      declare
         P : Plain;
      begin
         P.V := Seed;
         Touch (P);
      end;
   end Op_Baseline_Plain_Record_Scope;
   procedure Time_Baseline_Plain_Record_Scope is new Time_It (Op_Baseline_Plain_Record_Scope);

   procedure Op_Object_Scope_Initialize_Finalize (I : Integer) is
   begin
      declare
         X : Item;
      begin
         X.V := Seed;
         Touch (X);
      end;
   end Op_Object_Scope_Initialize_Finalize;
   procedure Time_Object_Scope_Initialize_Finalize is new Time_It (Op_Object_Scope_Initialize_Finalize);

   procedure Op_Scope_Plus_Assignment (I : Integer) is
   begin
      declare
         Fresh : Item;
      begin
         Fresh.V := I mod 512;
         Keep := Fresh;
      end;
   end Op_Scope_Plus_Assignment;
   procedure Time_Scope_Plus_Assignment is new Time_It (Op_Scope_Plus_Assignment);

   procedure Op_Function_Result_Assigned (I : Integer) is
   begin
      Keep := Make (I mod 512);
   end Op_Function_Result_Assigned;
   procedure Time_Function_Result_Assigned is new Time_It (Op_Function_Result_Assigned);

   procedure Op_Component_In_Record_Scope (I : Integer) is
   begin
      declare
         H : Holder;
      begin
         H.Count := Seed;
         Touch (H.Part);
      end;
   end Op_Component_In_Record_Scope;
   procedure Time_Component_In_Record_Scope is new Time_It (Op_Component_In_Record_Scope);

   procedure Op_Baseline_Plain_Array_100_Scope (I : Integer) is
   begin
      declare
         A : Plain_Array;
      begin
         A (Seed).V := I mod 512;
         Touch (A (Seed));
      end;
   end Op_Baseline_Plain_Array_100_Scope;
   procedure Time_Baseline_Plain_Array_100_Scope is new Time_It (Op_Baseline_Plain_Array_100_Scope);

   procedure Op_Array_100_Scope (I : Integer) is
   begin
      declare
         A : Item_Array;
      begin
         A (Seed).V := I mod 512;
         Touch (A (Seed));
      end;
   end Op_Array_100_Scope;
   procedure Time_Array_100_Scope is new Time_It (Op_Array_100_Scope);

begin
   Int_IO.Get (Seed);
   Time_Baseline_Plain_Record_Scope ("controlled.baseline_plain_record_scope");
   Time_Object_Scope_Initialize_Finalize ("controlled.object_scope_initialize_finalize");
   Time_Scope_Plus_Assignment ("controlled.scope_plus_assignment");
   Time_Function_Result_Assigned ("controlled.function_result_assigned");
   Time_Component_In_Record_Scope ("controlled.component_in_record_scope");
   Time_Baseline_Plain_Array_100_Scope ("controlled.baseline_plain_array_100_scope");
   Time_Array_100_Scope ("controlled.array_100_scope");
   Put_Line ("done");
end Ovh_Controlled;
EOF

    cat > "$1/ovh_arrays.adb" <<'EOF'
with Ada.Calendar; use Ada.Calendar;
with Text_IO; use Text_IO;
procedure Ovh_Arrays is
   package Int_IO is new Integer_IO (Integer);
   Seed : Integer;
   procedure Consume (X : Integer);
   pragma Import (C, Consume, "ovh_consume");

   generic
      with procedure Op (I : Integer);
   procedure Time_It (Name : String);
   procedure Time_It (Name : String) is
      N     : Integer := 16;
      Best  : Duration;
      Took  : Duration;
      Start : Time;
   begin
      loop
         Start := Clock;
         for I in 1 .. N loop Op (I); end loop;
         Took := Clock - Start;
         exit when Took >= 0.01 or N >= 400_000_000;
         N := N * 4;
      end loop;
      Best := Took;
      for Rep in 1 .. 2 loop
         Start := Clock;
         for I in 1 .. N loop Op (I); end loop;
         Took := Clock - Start;
         if Took < Best then Best := Took; end if;
      end loop;
      Put_Line (Name & Integer'Image (Integer (Float (Best) * 1.0E10 / Float (N))));
   end Time_It;

   type Vector is array (1 .. 1_000) of Integer;
   type Dynamic is array (Positive range <>) of Integer;
   type Dynamic_Access is access Dynamic;
   type Matrix is array (1 .. 100, 1 .. 100) of Float;
   type Bits is array (1 .. 1_024) of Boolean;
   pragma Pack (Bits);
   A, B  : Vector := (others => 1);
   X, Y  : Dynamic_Access;
   M     : Matrix := (others => (others => 1.0));
   Flags : Bits := (others => False);
   Total : Float := 0.0;
   procedure Stencil (V : in out Vector) is
   begin
      for K in 2 .. V'Last loop
         V (K) := (V (K - 1) + Seed) mod 1_000_000;
      end loop;
   end Stencil;
   procedure Stencil_Unchecked (V : in out Vector) is
      pragma Suppress (Index_Check);
      pragma Suppress (Range_Check);
      pragma Suppress (Overflow_Check);
   begin
      for K in 2 .. V'Last loop
         V (K) := (V (K - 1) + Seed) mod 1_000_000;
      end loop;
   end Stencil_Unchecked;
   procedure Stencil_Dynamic (V : in out Dynamic) is
   begin
      for K in V'First + 1 .. V'Last loop
         V (K) := (V (K - 1) + Seed) mod 1_000_000;
      end loop;
   end Stencil_Dynamic;

   procedure Op_Stencil_1000_Static_Bounds (I : Integer) is
   begin
      Stencil (A); A (1) := I mod 7;
   end Op_Stencil_1000_Static_Bounds;
   procedure Time_Stencil_1000_Static_Bounds is new Time_It (Op_Stencil_1000_Static_Bounds);

   procedure Op_Stencil_1000_Checks_Suppressed (I : Integer) is
   begin
      Stencil_Unchecked (A); A (1) := I mod 7;
   end Op_Stencil_1000_Checks_Suppressed;
   procedure Time_Stencil_1000_Checks_Suppressed is new Time_It (Op_Stencil_1000_Checks_Suppressed);

   procedure Op_Stencil_1000_Dynamic_Bounds (I : Integer) is
   begin
      Stencil_Dynamic (X.all); X (X'First) := I mod 7;
   end Op_Stencil_1000_Dynamic_Bounds;
   procedure Time_Stencil_1000_Dynamic_Bounds is new Time_It (Op_Stencil_1000_Dynamic_Bounds);

   procedure Op_Sum_100X100_Float_Matrix (I : Integer) is
   begin
      for R in 1 .. 100 loop
         for C in 1 .. 100 loop
            Total := Total + M (R, C);
         end loop;
      end loop;
      M (Seed, Seed) := Float (I mod 3);
   end Op_Sum_100X100_Float_Matrix;
   procedure Time_Sum_100X100_Float_Matrix is new Time_It (Op_Sum_100X100_Float_Matrix);

   procedure Op_Assign_1000_Static (I : Integer) is
   begin
      B := A; A (Seed) := I;
   end Op_Assign_1000_Static;
   procedure Time_Assign_1000_Static is new Time_It (Op_Assign_1000_Static);

   procedure Op_Assign_1000_Dynamic (I : Integer) is
   begin
      Y.all := X.all; X (Seed) := I;
   end Op_Assign_1000_Dynamic;
   procedure Time_Assign_1000_Dynamic is new Time_It (Op_Assign_1000_Dynamic);

   procedure Op_Slice_Assign_500 (I : Integer) is
   begin
      A (1 .. 500) := B (500 + Seed .. 999 + Seed); B (Seed) := I;
   end Op_Slice_Assign_500;
   procedure Time_Slice_Assign_500 is new Time_It (Op_Slice_Assign_500);

   procedure Op_Compare_Equal_1000 (I : Integer) is
   begin
      if A = B then Consume (1); end if; A (Seed) := I mod 2;
   end Op_Compare_Equal_1000;
   procedure Time_Compare_Equal_1000 is new Time_It (Op_Compare_Equal_1000);

   procedure Op_Aggregate_Others_1000 (I : Integer) is
   begin
      A := (others => I); Consume (A (Seed) mod 1000);
   end Op_Aggregate_Others_1000;
   procedure Time_Aggregate_Others_1000 is new Time_It (Op_Aggregate_Others_1000);

   procedure Op_Packed_Boolean_1024_Rw (I : Integer) is
   begin
      for K in 2 .. 1_024 loop
         Flags (K) := Flags (K - 1) xor (K mod (Seed + 2) = 0);
      end loop;
   end Op_Packed_Boolean_1024_Rw;
   procedure Time_Packed_Boolean_1024_Rw is new Time_It (Op_Packed_Boolean_1024_Rw);

begin
   Int_IO.Get (Seed);
   X := new Dynamic (Seed .. 999 + Seed);
   Y := new Dynamic (Seed .. 999 + Seed);
   X.all := (others => 1);
   Y.all := (others => 1);
   Time_Stencil_1000_Static_Bounds ("arrays.stencil_1000_static_bounds");
   Time_Stencil_1000_Checks_Suppressed ("arrays.stencil_1000_checks_suppressed");
   Time_Stencil_1000_Dynamic_Bounds ("arrays.stencil_1000_dynamic_bounds");
   Time_Sum_100X100_Float_Matrix ("arrays.sum_100x100_float_matrix");
   Time_Assign_1000_Static ("arrays.assign_1000_static");
   Time_Assign_1000_Dynamic ("arrays.assign_1000_dynamic");
   Time_Slice_Assign_500 ("arrays.slice_assign_500");
   Time_Compare_Equal_1000 ("arrays.compare_equal_1000");
   Time_Aggregate_Others_1000 ("arrays.aggregate_others_1000");
   Time_Packed_Boolean_1024_Rw ("arrays.packed_boolean_1024_rw");
   Consume (Integer (Total) mod 1000 + A (Seed) + X (Seed));
   if Flags (Seed) then Consume (1); end if;
   Put_Line ("done");
end Ovh_Arrays;
EOF

    cat > "$1/ovh_arrays2.adb" <<'EOF'
with Ada.Calendar; use Ada.Calendar;
with Ada.Finalization; with Unchecked_Deallocation;
with Text_IO; use Text_IO;
procedure Ovh_Arrays2 is
   package Int_IO is new Integer_IO (Integer);
   Seed : Integer;
   procedure Consume (X : Integer);
   pragma Import (C, Consume, "ovh_consume");

   generic
      with procedure Op (I : Integer);
   procedure Time_It (Name : String);
   procedure Time_It (Name : String) is
      N     : Integer := 16;
      Best  : Duration;
      Took  : Duration;
      Start : Time;
   begin
      loop
         Start := Clock;
         for I in 1 .. N loop Op (I); end loop;
         Took := Clock - Start;
         exit when Took >= 0.01 or N >= 400_000_000;
         N := N * 4;
      end loop;
      Best := Took;
      for Rep in 1 .. 2 loop
         Start := Clock;
         for I in 1 .. N loop Op (I); end loop;
         Took := Clock - Start;
         if Took < Best then Best := Took; end if;
      end loop;
      Put_Line (Name & Integer'Image (Integer (Float (Best) * 1.0E10 / Float (N))));
   end Time_It;

   type Int_Array is array (Positive range <>) of Integer;
   type Float_Array is array (Positive range <>) of Float;
   type Point is record X, Y, Z : Float; end record;
   type Point_Array is array (Positive range <>) of Point;
   type Int_Access is access Int_Array;
   type Grid is array (Positive range <>, Positive range <>) of Integer;
   type Quad is array (1 .. 4) of Integer;
   type Octet is array (1 .. 8) of Integer;
   type Flags is array (1 .. 64) of Boolean;
   type Packed_Flags is array (1 .. 64) of Boolean;
   pragma Pack (Packed_Flags);
   procedure Free is new Unchecked_Deallocation (Int_Array, Int_Access);
   package Ctl is
      type Item is new Ada.Finalization.Controlled with record
         V : Integer := 0;
      end record;
      procedure Adjust   (X : in out Item);
      procedure Finalize (X : in out Item);
   end Ctl;
   package body Ctl is
      procedure Adjust (X : in out Item) is
      begin
         X.V := X.V + 1;
      end Adjust;
      procedure Finalize (X : in out Item) is
      begin
         if X.V = -1 then Consume (X.V); end if;
      end Finalize;
   end Ctl;
   type Item_Array is array (1 .. 16) of Ctl.Item;
   Data   : Int_Array (1 .. 64) := (others => 1);
   Other  : Int_Array (1 .. 64) := (others => 2);
   Floats : Float_Array (1 .. 64) := (others => 1.0);
   Points : Point_Array (1 .. 64) := (others => (1.0, 2.0, 3.0));
   Copies : Point_Array (1 .. 64);
   Heap   : Int_Access;
   G      : Grid (1 .. 32, 1 .. 32) := (others => (others => 1));
   H      : Grid (1 .. 32, 1 .. 32);
   Q      : Quad := (others => 0);
   O      : Octet := (others => 0);
   F1, F2 : Flags := (others => False);
   P1, P2 : Packed_Flags := (others => False);
   CA, CB : Item_Array;
   function Sum (V : Int_Array) return Integer is
      S : Integer := 0;
   begin
      for K in V'Range loop S := S + V (K) mod 7; end loop;
      return S;
   end Sum;
   function Sum_Of (V : Int_Array) return Integer is
      S : Integer := 0;
   begin
      for E of V loop S := S + E mod 7; end loop;
      return S;
   end Sum_Of;
   function Dot (A, B : Float_Array) return Float is
      S : Float := 0.0;
   begin
      for K in A'Range loop S := S + A (K) * B (K); end loop;
      return S;
   end Dot;
   function Iota (N : Integer) return Int_Array is
      R : Int_Array (1 .. N);
   begin
      for K in R'Range loop R (K) := K; end loop;
      return R;
   end Iota;
   function Make_Quad (K : Integer) return Quad is
      R : Quad;
   begin
      for J in R'Range loop R (J) := K + J; end loop;
      return R;
   end Make_Quad;
   function Make_Octet (K : Integer) return Octet is
      R : Octet;
   begin
      for J in R'Range loop R (J) := K + J; end loop;
      return R;
   end Make_Octet;
   procedure Insertion_Sort (V : in out Int_Array) is
      Key : Integer;
      J   : Integer;
   begin
      for K in V'First + 1 .. V'Last loop
         Key := V (K);
         J := K - 1;
         while J >= V'First and then V (J) > Key loop
            V (J + 1) := V (J);
            J := J - 1;
         end loop;
         V (J + 1) := Key;
      end loop;
   end Insertion_Sort;

   procedure Op_Pass_Unconstrained_Int_64 (I : Integer) is
   begin
      Consume (Sum (Data)); Data (Seed) := I mod 5;
   end Op_Pass_Unconstrained_Int_64;
   procedure Time_Pass_Unconstrained_Int_64 is new Time_It (Op_Pass_Unconstrained_Int_64);

   procedure Op_Pass_Slice_Int_32 (I : Integer) is
   begin
      Consume (Sum (Data (Seed .. Seed + 31)));
   end Op_Pass_Slice_Int_32;
   procedure Time_Pass_Slice_Int_32 is new Time_It (Op_Pass_Slice_Int_32);

   procedure Op_For_Of_Int_64 (I : Integer) is
   begin
      Consume (Sum_Of (Data)); Data (Seed) := I mod 5;
   end Op_For_Of_Int_64;
   procedure Time_For_Of_Int_64 is new Time_It (Op_For_Of_Int_64);

   procedure Op_Float_Dot_64 (I : Integer) is
   begin
      Consume (Integer (Dot (Floats, Floats)) mod 1000); Floats (Seed) := Float (I mod 3);
   end Op_Float_Dot_64;
   procedure Time_Float_Dot_64 is new Time_It (Op_Float_Dot_64);

   procedure Op_Return_Unconstrained_Int_16 (I : Integer) is
   begin
      declare
         R : constant Int_Array := Iota (15 + Seed);
      begin
         Consume (R (R'Last));
      end;
   end Op_Return_Unconstrained_Int_16;
   procedure Time_Return_Unconstrained_Int_16 is new Time_It (Op_Return_Unconstrained_Int_16);

   procedure Op_Return_Quad_16_Bytes (I : Integer) is
   begin
      Q := Make_Quad (I); Consume (Q (Seed));
   end Op_Return_Quad_16_Bytes;
   procedure Time_Return_Quad_16_Bytes is new Time_It (Op_Return_Quad_16_Bytes);

   procedure Op_Return_Octet_32_Bytes (I : Integer) is
   begin
      O := Make_Octet (I); Consume (O (Seed));
   end Op_Return_Octet_32_Bytes;
   procedure Time_Return_Octet_32_Bytes is new Time_It (Op_Return_Octet_32_Bytes);

   procedure Op_Catenate_Int_32_32 (I : Integer) is
   begin
      declare
         R : constant Int_Array := Data (1 .. 32) & Other (1 .. 32);
      begin
         Consume (R (Seed + 32));
      end;
   end Op_Catenate_Int_32_32;
   procedure Time_Catenate_Int_32_32 is new Time_It (Op_Catenate_Int_32_32);

   procedure Op_Ordering_Int_64 (I : Integer) is
   begin
      if Data < Other then Consume (1); end if; Other (64) := I mod 3;
   end Op_Ordering_Int_64;
   procedure Time_Ordering_Int_64 is new Time_It (Op_Ordering_Int_64);

   procedure Op_Slice_Shift_Overlapping_63 (I : Integer) is
   begin
      Data (2 .. 64) := Data (1 .. 63); Data (1) := I mod 5;
   end Op_Slice_Shift_Overlapping_63;
   procedure Time_Slice_Shift_Overlapping_63 is new Time_It (Op_Slice_Shift_Overlapping_63);

   procedure Op_Record_Array_Copy_64 (I : Integer) is
   begin
      Copies := Points; Points (Seed).X := Float (I mod 5);
   end Op_Record_Array_Copy_64;
   procedure Time_Record_Array_Copy_64 is new Time_It (Op_Record_Array_Copy_64);

   procedure Op_Grid_Transpose_32X32 (I : Integer) is
   begin
      for R in G'Range (1) loop
         for C in G'Range (2) loop
            H (C, R) := G (R, C);
         end loop;
      end loop;
      G (Seed, Seed) := I mod 5;
   end Op_Grid_Transpose_32X32;
   procedure Time_Grid_Transpose_32X32 is new Time_It (Op_Grid_Transpose_32X32);

   procedure Op_Heap_Int_Array_New_Free_64 (I : Integer) is
   begin
      Heap := new Int_Array (1 .. 63 + Seed); Heap (Seed) := I; Consume (Heap (Seed)); Free (Heap);
   end Op_Heap_Int_Array_New_Free_64;
   procedure Time_Heap_Int_Array_New_Free_64 is new Time_It (Op_Heap_Int_Array_New_Free_64);

   procedure Op_Aggregate_Dynamic_Others (I : Integer) is
   begin
      declare
         R : Int_Array (1 .. 15 + Seed) := (others => Seed);
      begin
         R (1) := I;
         Consume (R (R'Last) + R (1));
      end;
   end Op_Aggregate_Dynamic_Others;
   procedure Time_Aggregate_Dynamic_Others is new Time_It (Op_Aggregate_Dynamic_Others);

   procedure Op_Sort_Insertion_32 (I : Integer) is
   begin
      declare
         V : Int_Array (1 .. 32);
      begin
         for K in V'Range loop V (K) := (K * 7919 + I) mod 101; end loop;
         Insertion_Sort (V);
         Consume (V (Seed));
      end;
   end Op_Sort_Insertion_32;
   procedure Time_Sort_Insertion_32 is new Time_It (Op_Sort_Insertion_32);

   procedure Op_Boolean_Ops_64 (I : Integer) is
   begin
      F1 := (F1 xor F2) or not F1; F2 (Seed) := I mod 2 = 0; if F1 (Seed) then Consume (1); end if;
   end Op_Boolean_Ops_64;
   procedure Time_Boolean_Ops_64 is new Time_It (Op_Boolean_Ops_64);

   procedure Op_Packed_Boolean_Ops_64 (I : Integer) is
   begin
      P1 := (P1 xor P2) or not P1; P2 (Seed) := I mod 2 = 0; if P1 (Seed) then Consume (1); end if;
   end Op_Packed_Boolean_Ops_64;
   procedure Time_Packed_Boolean_Ops_64 is new Time_It (Op_Packed_Boolean_Ops_64);

   procedure Op_Controlled_Array_Assign_16 (I : Integer) is
   begin
      CA := CB; CB (Seed).V := I mod 5;
   end Op_Controlled_Array_Assign_16;
   procedure Time_Controlled_Array_Assign_16 is new Time_It (Op_Controlled_Array_Assign_16);

begin
   Int_IO.Get (Seed);
   Time_Pass_Unconstrained_Int_64 ("arrays2.pass_unconstrained_int_64");
   Time_Pass_Slice_Int_32 ("arrays2.pass_slice_int_32");
   Time_For_Of_Int_64 ("arrays2.for_of_int_64");
   Time_Float_Dot_64 ("arrays2.float_dot_64");
   Time_Return_Unconstrained_Int_16 ("arrays2.return_unconstrained_int_16");
   Time_Return_Quad_16_Bytes ("arrays2.return_quad_16_bytes");
   Time_Return_Octet_32_Bytes ("arrays2.return_octet_32_bytes");
   Time_Catenate_Int_32_32 ("arrays2.catenate_int_32_32");
   Time_Ordering_Int_64 ("arrays2.ordering_int_64");
   Time_Slice_Shift_Overlapping_63 ("arrays2.slice_shift_overlapping_63");
   Time_Record_Array_Copy_64 ("arrays2.record_array_copy_64");
   Time_Grid_Transpose_32X32 ("arrays2.grid_transpose_32x32");
   Time_Heap_Int_Array_New_Free_64 ("arrays2.heap_int_array_new_free_64");
   Time_Aggregate_Dynamic_Others ("arrays2.aggregate_dynamic_others");
   Time_Sort_Insertion_32 ("arrays2.sort_insertion_32");
   Time_Boolean_Ops_64 ("arrays2.boolean_ops_64");
   Time_Packed_Boolean_Ops_64 ("arrays2.packed_boolean_ops_64");
   Time_Controlled_Array_Assign_16 ("arrays2.controlled_array_assign_16");
   Consume (Sum (Other) + H (Seed, Seed) + Integer (Copies (Seed).X) + CA (Seed).V);
   Put_Line ("done");
end Ovh_Arrays2;
EOF

    cat > "$1/ovh_fatptr.adb" <<'EOF'
with Ada.Calendar; use Ada.Calendar;
with Text_IO; use Text_IO;
procedure Ovh_Fatptr is
   package Int_IO is new Integer_IO (Integer);
   Seed : Integer;
   procedure Consume (X : Integer);
   pragma Import (C, Consume, "ovh_consume");

   generic
      with procedure Op (I : Integer);
   procedure Time_It (Name : String);
   procedure Time_It (Name : String) is
      N     : Integer := 16;
      Best  : Duration;
      Took  : Duration;
      Start : Time;
   begin
      loop
         Start := Clock;
         for I in 1 .. N loop Op (I); end loop;
         Took := Clock - Start;
         exit when Took >= 0.01 or N >= 400_000_000;
         N := N * 4;
      end loop;
      Best := Took;
      for Rep in 1 .. 2 loop
         Start := Clock;
         for I in 1 .. N loop Op (I); end loop;
         Took := Clock - Start;
         if Took < Best then Best := Took; end if;
      end loop;
      Put_Line (Name & Integer'Image (Integer (Float (Best) * 1.0E10 / Float (N))));
   end Time_It;

   subtype Str16 is String (1 .. 16);
   type String_Access is access String;
   Text   : Str16 := "abcdefghijklmnop";
   Half   : String (1 .. 8) := "ABCDEFGH";
   Joined : String (1 .. 16);
   Held   : String_Access;
   procedure Take_Constrained (S : Str16) is
   begin
      Consume (Character'Pos (S (S'First + Seed)));
   end Take_Constrained;
   procedure Take_Unconstrained (S : String) is
   begin
      Consume (S'Length + Character'Pos (S (S'First + Seed)));
   end Take_Unconstrained;
   function Give (N : Integer) return String is
   begin
      return Text (1 .. 8 + N);
   end Give;
   function Give_Fixed (N : Integer) return Str16 is
      R : Str16 := Text;
   begin
      R (N) := 'z';
      return R;
   end Give_Fixed;

   procedure Op_Pass_Constrained_String (I : Integer) is
   begin
      Take_Constrained (Text);
   end Op_Pass_Constrained_String;
   procedure Time_Pass_Constrained_String is new Time_It (Op_Pass_Constrained_String);

   procedure Op_Pass_Unconstrained_String (I : Integer) is
   begin
      Take_Unconstrained (Text);
   end Op_Pass_Unconstrained_String;
   procedure Time_Pass_Unconstrained_String is new Time_It (Op_Pass_Unconstrained_String);

   procedure Op_Pass_Slice (I : Integer) is
   begin
      Take_Unconstrained (Text (2 .. 9));
   end Op_Pass_Slice;
   procedure Time_Pass_Slice is new Time_It (Op_Pass_Slice);

   procedure Op_Return_Unconstrained_String (I : Integer) is
   begin
      Consume (Give (Seed)'Length);
   end Op_Return_Unconstrained_String;
   procedure Time_Return_Unconstrained_String is new Time_It (Op_Return_Unconstrained_String);

   procedure Op_Return_Constrained_String (I : Integer) is
   begin
      Joined := Give_Fixed (Seed);
      Consume (Character'Pos (Joined (Seed)));
   end Op_Return_Constrained_String;
   procedure Time_Return_Constrained_String is new Time_It (Op_Return_Constrained_String);

   procedure Op_Catenate_8_And_8 (I : Integer) is
   begin
      Joined := Half & Half;
      Half (Seed) := Joined (16 - Seed);
   end Op_Catenate_8_And_8;
   procedure Time_Catenate_8_And_8 is new Time_It (Op_Catenate_8_And_8);

   procedure Op_Integer_Image (I : Integer) is
   begin
      Consume (Integer'Image (I)'Length);
   end Op_Integer_Image;
   procedure Time_Integer_Image is new Time_It (Op_Integer_Image);

   procedure Op_Index_Through_Access_To_String (I : Integer) is
   begin
      Consume (Character'Pos (Held (Seed + I mod 8)));
   end Op_Index_Through_Access_To_String;
   procedure Time_Index_Through_Access_To_String is new Time_It (Op_Index_Through_Access_To_String);

begin
   Int_IO.Get (Seed);
   Held := new String'(Text);
   Time_Pass_Constrained_String ("fatptr.pass_constrained_string");
   Time_Pass_Unconstrained_String ("fatptr.pass_unconstrained_string");
   Time_Pass_Slice ("fatptr.pass_slice");
   Time_Return_Unconstrained_String ("fatptr.return_unconstrained_string");
   Time_Return_Constrained_String ("fatptr.return_constrained_string");
   Time_Catenate_8_And_8 ("fatptr.catenate_8_and_8");
   Time_Integer_Image ("fatptr.integer_image");
   Time_Index_Through_Access_To_String ("fatptr.index_through_access_to_string");
   Put_Line ("done");
end Ovh_Fatptr;
EOF

    cat > "$1/ovh_memory.adb" <<'EOF'
with Ada.Finalization;
with Text_IO; use Text_IO;
procedure Ovh_Memory is
   package Int_IO is new Integer_IO (Integer);
   Seed : Integer;

   procedure Status (Rss, Vm : out Integer) is
      F    : File_Type;
      Line : String (1 .. 200);
      Last : Natural;
      function Kilobytes (S : String) return Integer is
         Value : Integer := 0;
      begin
         for I in S'Range loop
            if S (I) in '0' .. '9' then
               Value := Value * 10 + Character'Pos (S (I)) - Character'Pos ('0');
            end if;
         end loop;
         return Value;
      end Kilobytes;
   begin
      Rss := 0; Vm := 0;
      Open (F, In_File, "/proc/self/status");
      while not End_Of_File (F) loop
         Get_Line (F, Line, Last);
         if Last > 6 and then Line (1 .. 6) = "VmRSS:" then Rss := Kilobytes (Line (7 .. Last)); end if;
         if Last > 7 and then Line (1 .. 7) = "VmSize:" then Vm := Kilobytes (Line (8 .. Last)); end if;
      end loop;
      Close (F);
   end Status;

   procedure Per_Unit (Name : String; Rss0, Vm0, Rss1, Vm1, Count : Integer) is
   begin
      Put_Line (Name & ".resident_bytes" & Integer'Image (Integer (Float (Rss1 - Rss0) * 1024.0 / Float (Count))));
      Put_Line (Name & ".virtual_bytes" & Integer'Image (Integer (Float (Vm1 - Vm0) * 1024.0 / Float (Count))));
   end Per_Unit;

   type Node;
   type Link is access Node;
   type Node is record
      Value : Integer;
      Next  : Link;
   end record;

   type String_Access is access String;
   type String_Array is array (Positive range <>) of String_Access;
   type String_Array_Access is access String_Array;

   package Ctl is
      type Item is new Ada.Finalization.Controlled with record
         V : Integer := 0;
      end record;
   end Ctl;
   type Item_Access is access Ctl.Item;
   type Item_Array is array (Positive range <>) of Item_Access;
   type Item_Array_Access is access Item_Array;

   type Holder is record
      Count : Integer := 0;
      Part  : Ctl.Item;
   end record;

   type Variant_Kind is (Short, Long);
   type Mutable (Kind : Variant_Kind := Short) is record
      case Kind is
         when Short => S : Integer;
         when Long  => L : String (1 .. 64);
      end case;
   end record;

   task type Parked is
      entry Go;
   end Parked;
   task body Parked is
   begin
      accept Go;
   end Parked;
   type Parked_Array is array (Positive range <>) of Parked;

   protected type Counter is
      procedure Bump;
   private
      N : Integer := 0;
   end Counter;
   protected body Counter is
      procedure Bump is
      begin
         N := N + 1;
      end Bump;
   end Counter;

   Trouble : exception;
   Total   : Integer := 0;
   function Big (N : Integer) return String is
   begin
      return (1 .. 4_096 + N => 'y');
   end Big;
   Rss0, Vm0, Rss1, Vm1 : Integer;
   Head : Link;
   Item_Object : Ctl.Item;
   Holder_Object : Holder;
   Mutable_Object : Mutable := (Kind => Short, S => 0);
   Counter_Object : Counter;
   Fat : String_Access := null;
begin
   Int_IO.Get (Seed);
   Status (Rss0, Vm0);
   Put_Line ("process.startup_resident_kb" & Integer'Image (Rss0));
   Put_Line ("process.startup_virtual_kb" & Integer'Image (Vm0));
   Put_Line ("size.access_to_record_bits" & Integer'Image (Link'Size));
   Put_Line ("size.access_to_string_bits" & Integer'Image (Fat'Size));
   Put_Line ("size.controlled_object_bits" & Integer'Image (Item_Object'Size));
   Put_Line ("size.record_with_controlled_component_bits" & Integer'Image (Holder_Object'Size));
   Put_Line ("size.mutable_variant_record_bits" & Integer'Image (Mutable_Object'Size));
   Put_Line ("size.protected_object_bits" & Integer'Image (Counter_Object'Size));
   Counter_Object.Bump;

   Status (Rss0, Vm0);
   for I in 1 .. 1_000_000 loop
      Head := new Node'(Value => I * Seed, Next => Head);
   end loop;
   Status (Rss1, Vm1);
   Per_Unit ("heap.record_16_bytes", Rss0, Vm0, Rss1, Vm1, 1_000_000);

   declare
      Strings : String_Array_Access := new String_Array (1 .. 500_000);
   begin
      Status (Rss0, Vm0);
      for I in Strings'Range loop
         Strings (I) := new String'(1 .. 16 * Seed => 'x');
      end loop;
      Status (Rss1, Vm1);
      Per_Unit ("heap.string_16_chars", Rss0, Vm0, Rss1, Vm1, 500_000);
   end;

   declare
      Items : Item_Array_Access := new Item_Array (1 .. 500_000);
   begin
      Status (Rss0, Vm0);
      for I in Items'Range loop
         Items (I) := new Ctl.Item;
      end loop;
      Status (Rss1, Vm1);
      Per_Unit ("heap.controlled_object", Rss0, Vm0, Rss1, Vm1, 500_000);
   end;

   Status (Rss0, Vm0);
   for Round in 1 .. 2_000 loop
      declare
         type Local_Link is access Node;
         L : Local_Link;
      begin
         for K in 1 .. 100 loop
            L := new Node'(Value => K * Seed, Next => null);
            Total := (Total + L.Value) mod 1_000;
         end loop;
      end;
   end loop;
   Status (Rss1, Vm1);
   Per_Unit ("heap.local_collection_kept_after_its_scope", Rss0, Vm0, Rss1, Vm1, 200_000);

   Status (Rss0, Vm0);
   for I in 1 .. 100_000 loop
      Total := (Total + Big (Seed)'Length) mod 1_000;
   end loop;
   Status (Rss1, Vm1);
   Per_Unit ("secondary_stack.kept_per_4k_string_result", Rss0, Vm0, Rss1, Vm1, 100_000);

   Status (Rss0, Vm0);
   for I in 1 .. 100_000 loop
      begin
         if Seed > 0 then raise Trouble; end if;
      exception
         when Trouble => Total := (Total + 1) mod 1_000;
      end;
   end loop;
   Status (Rss1, Vm1);
   Per_Unit ("exception.kept_per_raise", Rss0, Vm0, Rss1, Vm1, 100_000);

   Status (Rss0, Vm0);
   declare
      Crowd : Parked_Array (1 .. 500);
   begin
      Status (Rss1, Vm1);
      Per_Unit ("task.blocked_task", Rss0, Vm0, Rss1, Vm1, 500);
      Put_Line ("size.task_object_bits" & Integer'Image (Crowd (1)'Size));
      for I in Crowd'Range loop
         Crowd (I).Go;
      end loop;
   end;
   Status (Rss1, Vm1);
   Per_Unit ("task.kept_after_termination", Rss0, Vm0, Rss1, Vm1, 500);
   Put_Line ("done" & Integer'Image (Head.Value mod 1000 + Total));
end Ovh_Memory;
EOF
}

overhead_build(){
    local kind=$1 dir=$2 name=$3
    cp "$dir/../src/$name.adb" "$dir/"
    if [ "$kind" = ta ]
    then ( cd "$dir" && "$BENCH_TA" -O2 "$name.adb" consume.ll -o "$name" ) >/dev/null 2>&1
    else ( cd "$dir" && gnatmake -q -f -O2 "$name.adb" -o "$name" -largs consume.o ) >/dev/null 2>&1
    fi
    [ -x "$dir/$name" ]
}

overhead_lines(){
    local dir=$1 name=$2 run
    [ -x "$dir/$name" ] || return 0
    for run in 1 2; do
        ( cd "$dir" && timeout 20 ${PIN[@]+"${PIN[@]}"} "./$name" < "$seed" 2>/dev/null )
    done | awk 'NF == 2 && $1 ~ /\./ { if (!($1 in best)) order[++n] = $1
                                      if (!($1 in best) || $2 + 0 < best[$1] + 0) best[$1] = $2 }
                END { for (i = 1; i <= n; i++) print order[i], best[order[i]] }'
}

overhead_table(){
    local scale=$1 ours=$2 theirs=$3
    awk -v scale="$scale" 'FNR == NR { if (!($1 in a)) order[++n] = $1; a[$1] = $2; next }
        { if (!($1 in a) && !($1 in g)) order[++n] = $1; g[$1] = $2 }
        function shown(v) { return v == "" ? "-" : (scale > 1 ? sprintf("%.1f", v / scale) : v) }
        END { for (i = 1; i <= n; i++) { k = order[i]
                  printf "  %-34s %12s %12s %8s\n", k, shown(a[k]), shown(g[k]),
                         (a[k] != "" && g[k] + 0 > 0 ? sprintf("%.2f", a[k] / g[k]) : "-") } }' "$ours" "$theirs"
}

run_overhead(){
    local gnat=$1 dir=$BENCH_WORK/overhead name n=0
    mkdir -p "$dir/ta" "$dir/gnat"
    write_overhead_programs "$dir/src"
    printf 'define void @ovh_consume(i32 %%x) noinline {\n  call void asm sideeffect "", "r,~{memory}"(i32 %%x)\n  ret void\n}\n' \
        > "$dir/ta/consume.ll"
    if [ "$gnat" = 1 ]; then
        printf 'void ovh_consume (int x) { __asm__ __volatile__ ("" : : "r" (x) : "memory"); }\n' > "$dir/gnat/consume.c"
        ( cd "$dir/gnat" && cc -O2 -c consume.c -o consume.o ) >/dev/null 2>&1 || gnat=0
    fi
    heading "OVERHEAD BY OPERATION" "nanoseconds an operation: the better of two pinned runs, each the best of three calibrated passes; -O2, checks on"
    printf '  %-34s %12s %12s %8s\n' operation ta gnat ta/gnat; rule 72
    for name in $OVERHEAD_PROGRAMS; do
        progress $((n++)) 8 "$name"
        if [ "$name" = ovh_tasks ]
        then PIN=(${PIN_MANY[@]+"${PIN_MANY[@]}"}); else PIN=(${PIN_ONE[@]+"${PIN_ONE[@]}"}); fi
        : > "$dir/ta.lines"; : > "$dir/gnat.lines"
        overhead_build ta "$dir/ta" "$name" && overhead_lines "$dir/ta" "$name" > "$dir/ta.lines"
        [ "$gnat" = 1 ] && overhead_build gnat "$dir/gnat" "$name" && overhead_lines "$dir/gnat" "$name" > "$dir/gnat.lines"
        clear_line
        [ -s "$dir/ta.lines" ] || printf '  %-34s %12s\n' "$name" "build failed"
        overhead_table 10 "$dir/ta.lines" "$dir/gnat.lines"
    done
    heading "FOOTPRINT" "sizes of objects in bits and what an allocation, a raise and a task add to the process, as the program reads them"
    printf '  %-34s %12s %12s %8s\n' measure ta gnat ta/gnat; rule 72
    PIN=()
    : > "$dir/ta.lines"; : > "$dir/gnat.lines"
    overhead_build ta "$dir/ta" ovh_memory && overhead_lines "$dir/ta" ovh_memory > "$dir/ta.lines"
    [ "$gnat" = 1 ] && overhead_build gnat "$dir/gnat" ovh_memory && overhead_lines "$dir/gnat" ovh_memory > "$dir/gnat.lines"
    overhead_table 1 "$dir/ta.lines" "$dir/gnat.lines"
    clear_line
}

cpu_model(){
    if [ -r /proc/cpuinfo ]; then sed -n 's/^model name[[:space:]]*: //p' /proc/cpuinfo | head -1
    else sysctl -n machdep.cpu.brand_string 2>/dev/null; fi
}

build_flags(){ build_configuration "$BENCH_TA"; echo; }

bench_header(){
    local mode=$1 gnat=$2
    printf '\n  %sta%s   %s\n' "$BOLD" "$OFF" "$("$BENCH_TA" --version 2>&1 | head -1)"
    printf '  %sbuilt%s   %s\n' "$BOLD" "$OFF" "$(build_flags)"
    if [ "$gnat" = 1 ]; then
        printf '  %sgnat%s    %s (%s)\n' "$BOLD" "$OFF" "$(gnatmake --version 2>&1 | head -1)" \
            "$(gcc --version 2>&1 | head -1)"
    elif [ -n "${gnat_note:-}" ]; then
        printf '  %sgnat%s    %s\n' "$BOLD" "$OFF" "$gnat_note"
    fi
    printf '  %shost%s    %s %s, %s cpus' "$BOLD" "$OFF" "$(uname -s)" "$(uname -m)" \
        "$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo '?')"
    [ -n "$(cpu_model)" ] && printf ', %s' "$(cpu_model)"
    printf '\n  %sload%s    %s at start (1 minute average, %s cpus)\n' "$BOLD" "$OFF" \
        "$(loadavg)" "$(nproc 2>/dev/null || echo '?')"
    case $mode in
      codegen|all) printf '  %smethod%s  benchmark programs at -O%s by both compilers; %s;\n' \
                       "$BOLD" "$OFF" "$OPT" "$PIN_WHY"
                   printf '          %s interleaved repetitions per program after %s warmup runs,\n' \
                       "$CODEGEN_REPEATS" "$CODEGEN_WARMUP"
                   printf '          reported as median ± median absolute deviation over %s suites;\n' "$SUITES"
                   printf '          a ratio is printed only where the medians differ by more than\n'
                   printf '          the sum of the two MADs (MAD floored at %ss)\n' "$FLOOR" ;;
      *)           printf '  %smethod%s  median of %s runs after %s warmup, at -O%s\n' \
                       "$BOLD" "$OFF" "$REPEATS" "$WARMUP" "$OPT" ;;
    esac
}

bench_main(){
    set +e
    case "${1:-}" in help|-h|--help) usage; exit 0 ;; esac

    local mode=${1:-all} reference=${2:-} gnat=0
    REPEATS=${REPEATS:-7} WARMUP=${WARMUP:-1} OPT=${OPT:-2}
    CORPUS=${CORPUS:-300} ONLY=${ONLY:-}
    NO_GNAT=${NO_GNAT:-0}
    CODEGEN_REPEATS=${CODEGEN_REPEATS:-25} CODEGEN_WARMUP=${CODEGEN_WARMUP:-3}
    SUITES=${SUITES:-2} RT=${RT:-0} FLOOR=${FLOOR:-0.002}
    LOAD_MAX=${LOAD_MAX:-2.0} FORCE=${FORCE:-0} NO_PIN=${NO_PIN:-0} TSV_DIR=${TSV_DIR:-}
    THRESHOLD=${THRESHOLD:-3} COUNTS_REGRESSED=0

    BENCH_TA=$(find_compiler) || BENCH_TA=$HERE/bin-$TA_HOST/ta

    BENCH_WORK=$(mktemp -d "${TMPDIR:-/tmp}/turboada-bench-XXXXXX")
    seed=$BENCH_WORK/seed
    LOAD_SAMPLES=$BENCH_WORK/load.samples
    PROGRAM_LIST=(); read -r -a PROGRAM_LIST <<<"${ONLY:-$ALL_PROGRAMS}"

    bench_pinning
    hide_cursor
    [ -x "$BENCH_TA" ] || { pulse "building the compiler"; make -C "$HERE" -s ta >/dev/null 2>&1; pulse_stop
                            BENCH_TA=$(find_compiler) || BENCH_TA=$HERE/bin-$TA_HOST/ta; }
    [ -x "$BENCH_TA" ] || die "cannot build $BENCH_TA"
    write_programs

    case $mode in codegen|overhead|all) have_gnat && gnat=1 ;; esac
    bench_header "$mode" "$gnat"

    case $mode in
        stages|parser|stress|overhead|corpus|compare|all) load_gate ;;
    esac
    case $mode in
        stages)  run_stages ;;
        parser)  run_parser ;;
        stress)  run_stress ;;
        overhead) run_overhead "$gnat" ;;
        corpus)  run_corpus ;;
        compare) run_compare "$reference" ;;
        profile) run_profile ;;
        codegen) run_codegen_suites "$gnat" ;;
        memory)  run_memory ;;
        counts)  run_counts 0 ;;
        bless)   run_counts 1 ;;
        all)     run_stages; run_parser; run_stress; run_corpus; run_codegen_suites "$gnat"; run_memory
                 run_counts 0 ;;
        *)       show_cursor; echo "$SELF: unknown mode '$mode'" >&2; usage >&2; exit 2 ;;
    esac
    show_cursor
    echo
    ((COUNTS_REGRESSED == 0)) || exit 1
}

ci_selection(){
    local item found
    CI_SUITES=$(cut -d: -f1 "$1" | sort -u)
    CI_NAMED=$RUN_DIR/named CI_UNMATCHED=''
    : > "$CI_NAMED"
    for item in "${SELECTION[@]}"; do
        [[ $item == */* ]] || continue
        found=$(discover "$item")
        [[ -n $found ]] || CI_UNMATCHED+=" $item"
        printf '%s\n' "$found" >> "$CI_NAMED"
    done
}

ACATS42_OPEN=$TA_ROOT/acats42-support/open-tests

gating(){
    awk -F'\t' '
        FILENAME == ARGV[1] { named[$0]; next }
        ($3 == "fail" && $1 != "debug") ||
        ($1 == "acats" && $3 != "pass") ||
        ($3 != "pass" && $3 != "fail" && $3 != "open" && ($1 ":" $2) in named)' "$CI_NAMED" "$RESULTS_TSV"
}

show_failure_log(){
    local suite=$1 name=$2 stage
    if [[ $suite == acats ]]; then
        for stage in err out; do
            [[ -s $LOGS_DIR/$name.$stage ]] || continue
            echo "  [$stage]"; head -6 "$LOGS_DIR/$name.$stage" | sed 's/^/    /'
        done
        for stage in bind link; do
            [[ -s $LOGS_DIR/$name.$stage ]] || continue
            echo "  [$stage]"; tail -20 "$LOGS_DIR/$name.$stage" | sed 's/^/    /'
        done
    elif [[ $suite == debug ]]; then
        [[ -s $TA_LOGS/debug/$name.log ]] && grep -E '^(FAILED|PENDING|  ---|    )' "$TA_LOGS/debug/$name.log"
    elif [[ -s $TA_LOGS/$suite/$name.log ]]; then
        tail -25 "$TA_LOGS/$suite/$name.log" | sed 's/^/    /'
    fi
    return 0
}

show_first_failures(){
    local max=${CI_MAX_FAILURES:-0} suite name status detail
    gating | awk -v m="$max" 'm <= 0 || ++n <= m' |
    while IFS=$'\t' read -r suite name status detail; do
        echo "--- $suite/$name  [$status]  $detail"
        show_failure_log "$suite" "$name"
    done
}

show_debug_failures(){
    local suite name status detail
    awk -F'\t' '$1 == "debug" && $3 == "fail"' "$RESULTS_TSV" |
    while IFS=$'\t' read -r suite name status detail; do
        echo "--- debug/$name  [$status]  $detail"
        show_failure_log debug "$name"
    done
}

ci_report(){
    local platform=${CI_PLATFORM:-$(uname -s)} suite missing='' gate failed_debug
    [[ -s $RUN_DIR/summary.md ]] ||
        { echo "::error::the suite produced no summary; it did not run to completion"; exit 1; }
    for suite in $CI_SUITES; do
        awk -F'\t' -v s="$suite" '$1 == s { found = 1; exit } END { exit !found }' "$RESULTS_TSV" || missing+=" $suite"
    done
    [[ -z ${GITHUB_STEP_SUMMARY:-} ]] ||
        { printf '## %s\n\n' "$platform"; head -c 300000 "$RUN_DIR/summary.md"; } >> "$GITHUB_STEP_SUMMARY"
    if [[ -n $missing ]]; then
        echo "::error::$platform: no verdict at all from:$missing; the suite did not run to completion"
        exit 1
    fi
    if [[ -n $CI_UNMATCHED ]]; then
        echo "::error::$platform: no test answers to:$CI_UNMATCHED"
        exit 1
    fi
    failed_debug=$(awk -F'\t' '$1 == "debug" && $3 == "fail" { c++ } END { print c + 0 }' "$RESULTS_TSV")
    if ((failed_debug)); then
        echo "::warning::$platform: $failed_debug debug test(s) failed, which never gates; detail follows"
        show_debug_failures
        if [[ -n ${GITHUB_STEP_SUMMARY:-} ]]; then
            {
                printf '\n<details><summary>debug failures on %s, which never gate (they depend on the host gdb, lldb and python)</summary>\n\n```\n' "$platform"
                show_debug_failures | head -c 100000
                printf '\n```\n</details>\n'
            } >> "$GITHUB_STEP_SUMMARY"
        fi
    fi
    gate=$(gating | cut -f1 | sort | uniq -c |
           awk '{ printf "%s%d in %s", (NR > 1 ? ", " : ""), $1, $2 }')
    if [[ -z $gate ]]; then
        echo "$platform: nothing gates: no failure outside debug and the open list, and every test asked for by name ran"
        return 0
    fi
    echo "$platform: tests that gate: $gate"
    show_first_failures
    if [[ -n ${GITHUB_STEP_SUMMARY:-} ]]; then
        {
            printf '\n**Tests that gate: %s**\n\n' "$gate"
            printf '<details><summary>their logs on %s</summary>\n\n```\n' "$platform"
            show_first_failures | head -c 200000
            printf '\n```\n</details>\n'
        } >> "$GITHUB_STEP_SUMMARY"
    fi
    echo "::error::$platform: tests that gate: $gate"
    exit 1
}

suite_of(){ case $1 in
    x|extensions) echo extensions ;;
    p|project)    echo project ;;
    b83|bonus)    echo bonus ;;
    dbg|debug)    echo debug ;;
    rp|repro)     echo repro ;;
    fz|fuzz)      echo fuzz ;;
    gp|gameplay)  echo gameplay ;;
    acats42)      echo acats42 ;;
    machine)      echo machine ;;
    foreign)      echo foreign ;;
    acats)        echo acats ;;
    *)            return 1 ;;
esac; }

main(){
    if [[ ${1:-} == bench ]]; then shift; bench_main "$@"; return; fi

    local -a args=()
    JOBS_OPTION='' ACCEPT_OPTION=0
    while (($#)); do
        case $1 in
            -j)         (($# > 1)) || die "-j needs a number of workers"; JOBS_OPTION=$2; shift 2 ;;
            -j[0-9]*)   JOBS_OPTION=${1#-j}; shift ;;
            --accept)   ACCEPT_OPTION=1; shift ;;
            --only)     (($# > 1)) || die "--only needs a suite list"; ONLY_SUITES=$2; shift 2 ;;
            --only=*)   ONLY_SUITES=${1#--only=}; shift ;;
            --skip)     (($# > 1)) || die "--skip needs a suite list"; SKIP_SUITES=$2; shift 2 ;;
            --skip=*)   SKIP_SUITES=${1#--skip=}; shift ;;
            --target)   (($# > 1)) || die "--target needs a target triple"; TA_TARGET=$2; shift 2 ;;
            --target=*) TA_TARGET=${1#--target=}; shift ;;
            --acats42)  (($# > 1)) || die "--acats42 needs a directory"; TA_ACATS42=$2; export TA_ACATS42; shift 2 ;;
            --acats42=*) TA_ACATS42=${1#--acats42=}; export TA_ACATS42; shift ;;
            *)          args+=("$1"); shift ;;
        esac
    done
    [[ -z $JOBS_OPTION || $JOBS_OPTION =~ ^[1-9][0-9]*$ ]] || die "-j wants a positive number, not '$JOBS_OPTION'"
    set -- ${args[@]+"${args[@]}"}

    local cmd=${1:-run} suite item title
    shift || true
    SELECTION=()
    case $cmd in
        h|help|-h|--help) usage; return ;;
        unpack) ensure_corpus || die "tests.zip cannot be unpacked"; return ;;
        pack)   pack_tests; return ;;
        run|g|check|bless|list) SELECTION=("${@:-all}") ;;
        q)  SELECTION=("${@:-c32}") ;;
        ci) SELECTION=("${@:-all}") ;;
        *)  suite=$(suite_of "$cmd") || { usage >&2; exit 2; }
            if [[ $suite == gameplay ]] && (($#)); then SELECTION=("gameplay/$(IFS=/; printf '%s' "$*")")
            elif (($#)); then for item; do SELECTION+=("$suite/$item"); done; else SELECTION=("$suite"); fi ;;
    esac

    if [[ $cmd == list ]]; then
        ensure_corpus || die "the test corpus is missing and tests.zip cannot be unpacked"
        discover "${SELECTION[@]}" | tr ':' '/'
        return
    fi

    engine_setup
    [[ $cmd == ci ]] || refuse_unanswered_selectors "${SELECTION[@]}"
    select_items "${SELECTION[@]}"
    case $cmd in
        check) title="CHECK" ;;
        bless) title="BLESS" ;;
        ci)    title="CI RUN" ;;
        *)     title="RUN" ;;
    esac
    run_pool "$ITEMS" "$title $DASH ${SELECTION[*]}"
    [[ $cmd != ci ]] || ci_selection "$ITEMS"
    rm -f "$ITEMS"

    case $cmd in
        check) compare_to_baseline; ((REGRESSIONS == 0)) || exit 1 ;;
        bless) write_baseline ;;
        ci)    ci_report ;;
        run|g|q) ;;
        *)     if awk -F'\t' '$3 == "fail" { found = 1 } END { exit !found }' "$RESULTS_TSV"; then exit 1; fi ;;
    esac
}
main "$@"
