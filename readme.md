# Turbo Ada

[![CI](https://github.com/AdaDoom3/TurboAda/actions/workflows/ci.yml/badge.svg)](https://github.com/AdaDoom3/TurboAda/actions/workflows/ci.yml)

<p align="center">
  <img src="turboada-logo.png" alt="logo" width="300">
</p>

## News

*Notable Changes since between releases:*

### v1.8

- Full Ada 2022 support:
  - "Zero-overhead" tagged types
  - Storage pools/subpools
  - Optional objects (`null or`)
  - Annex E (*Distributed systems / Remote Procedures*) with full project-file partition support
- New targets added including 32 bit, WebAssembly, VxWorks, SPARC, INTEGRITY, and MIPS

### v1.6-1.7

- Ownership model for access types similar to Rust: move, borrow, and "last use" semantics ([see manual for details](https://github.com/AdaDoom3/TurboAda/blob/main/turboada-manual.md#48-allocators))
- Generalized case statements and expressions ([AI22-0153-1](https://docs.google.com/document/d/1BcrkFXejfc8JS6CtWgwS81XQ5rsCRmNEtuEJ4aT5KKc/edit?tab=t.0#heading=h.jkzlqjr4ytjw))
- Optimized runtime
- Task safe containers
- C ABI compatibility
- Third party library bindings

<p align="center">
  <a href="https://www.youtube.com/watch?v=w_wKRh1dwT0">
    <img src="readme-images/video-thumb.png" alt="example-game" width="640">
  </a>
</p>

<p align="center">
  <a href="https://github.com/AdaDoom3/TurboAda/releases/latest">
    <img src="readme-images/download-button.svg" alt="Download Game" width="200">
  </a>
</p>

An example FPS game engine in also included in this release - contributions welcome

*Art Credits:*

- Map is original work using procedural generation based on ".kkrieger"
- Music by artist "Filmmaker" and distributed with his express permission : ) - please buy his album "DATA BOMBING EP" (https://filmmaker.bandcamp.com)
- Enemies and models remixed from "FPS Creator Classic" (https://darkbasic.com/)

---

![Demo program](readme-images/shot-mars-rover.png)

| | |
|---|---|
| Compiler | `turboada.h` (the specification and the runtime's LLVM IR text, 52k lines) and `turboada.c` (the function bodies, 130k lines); one translation unit, no generated code, no third-party source |
| Runtime | `turboada-runtime.ada`, 4k lines of Ada; `turboada-runtime-legacy.ada`, containers and `Interfaces.C`; `turboada-runtime-apis.ada`, bindings to SDL 3, OpenAL, Vulkan, OpenGL, DirectX, zlib, Opus, Metal, BSD sockets and libmpg123 |
| Language | Ada 83 through Ada 2022, chosen by mode: `-ada83` holds MIL-STD-1815A's rules, `-ada22` holds ISO/IEC 8652:2023 strictly, and the default is Ada 2022 with the extensions below |
| Additional features | ownership for access types, generalized case, optional objects (`null or T`), distributed programs (Annex E) and more; `-ada83` turns everything after Ada 83 off |
| Conformance | 3561 / 3561, ACATS 1.11 under `-ada83`; 4160 / 4161, ACATS 4.2A under `-ada22`; 556 / 556 of the post Ada 83 tests |
| Hosts | Linux, FreeBSD, macOS, Windows (x86-64 and AArch64; Linux and FreeBSD also RISC-V, PowerPC and MIPS) |
| Targets | Linux, macOS, FreeBSD, Windows (MinGW and MSVC), VxWorks, INTEGRITY, QNX, WASI and bare metal, on 32- and 64-bit x86, Arm, RISC-V, PowerPC, MIPS, SPARC and m68k |

## Quick start

From the [latest release](https://github.com/AdaDoom3/Ada83/releases/latest),
unpack the archive for your platform, `bin-<system>-<machine>.zip`: `bin-linux-x86_64.zip`,
`bin-macos-universal.zip`, `bin-windows-x86_64.zip` and the rest

```ada
with Ada.Text_IO; use Ada.Text_IO;
procedure Hello is
  begin
    Put_Line ("Hello, Ada world!");
  end;
```

```
$ ./ta hello.ada -o hello
Compiled 'hello.ada' -> 'hello'
$ ./hello
Hello, Ada world!
```

For the editor, install the extension that came in the same archive:

```sh
code --install-extension turboada.vsix
```

It needs `ta` on your PATH, or `turboada.compilerPath` set to where you
unpacked it.

## Building

| Platform | Command | Notes |
| -------- | ------- | ----- |
| Linux    | `make`  | GCC or Clang; installs libLLVM via the system package manager if absent |
| macOS    | `make.applescript` | Apple Clang; libLLVM via Homebrew |
| Windows  | `make.bat` | GCC or Clang; offers to fetch Zig if neither is installed |

Every build script writes into `bin-<target>/` - `bin-linux/ta`,
`bin-macos/ta`, `bin-windows\ta.exe` alongside `LLVM-C.dll`. 

| Platform | Command | Produces |
| -------- | ------- | -------- |
| Linux    | `make package` | `builds/bin-linux-x86_64.zip`, extension and artwork included |
| macOS    | `osascript make.applescript package` | `builds/bin-macos-universal.zip`, both slices together |
| Windows  | `make.bat package` | `builds/bin-windows-x86_64.zip`, `LLVM-C.dll` included |

Each archive has the target's folder of `bin-libraries.zip` in the same directory as the
compiler.

To build the game, simply use the compiled `ta` executable:

```sh
./bin-linux/ta -O3 turboada-example-game.ada
./turboada-example-game
```

## Conformance

| Suite | Category | Passed | Completion |
|:-----:|----------|-------:|-----------:|
| **A** | Acceptance | `140 / 140` | **100%** ✅ |
| **B** | Illegality | `1350 / 1350` | **100%** ✅ |
| **C** | Executable | `1973 / 1973` | **100%** ✅ |
| **D** | Numerics | `17 / 17` | **100%** ✅ |
| **E** | Inspection | `34 / 34` | **100%** ✅ |
| **L** | Post-compilation | `47 / 47` | **100%** ✅ |
| | **Total** | **`3561 / 3561`** | **100%** ✅ |

ACATS 4.2A, under `-ada22`:

| Suite | Category | Passed | Completion |
|:-----:|----------|-------:|-----------:|
| **A** | Acceptance | `75 / 75` | **100%** ✅ |
| **B** | Illegality | `1484 / 1484` | **100%** ✅ |
| **C** | Executable | `2516 / 2516` | **100%** ✅ |
| **D** | Numerics | `4 / 4` | **100%** ✅ |
| **E** | Inspection | `11 / 11` | **100%** ✅ |
| **L** | Post-compilation | `71 / 71` | **100%** ✅ |
| | **Total** | **`4161 / 4161`** | **100%** ✅ |

## Benchmarks

Run time of the generated code at `-O2`, against GNAT 13.3.0 (GCC
`13.3.0-6ubuntu2~24.04.1`), on Linux x86_64 with 4 cpus (Intel Xeon @ 2.80 GHz).

| Program | Stresses | ta (s) | gnat (s) | Ratio | Result |
|---------|----------|----------:|---------:|------:|-------:|
| **exceptions** | raise, propagate, handle | `0.030 ± 0.001` | `4.901 ± 0.125` | `0.01` | **163× faster** |
| **tasking** | rendezvous throughput | `0.927 ± 0.271` | `7.514 ± 0.307` | `0.12` | **8.1× faster** |
| **memory** | allocation and deallocation | `0.105 ± 0.001` | `0.397 ± 0.006` | `0.26` | **3.8× faster** |
| **lu** | LU decomposition, float division | `0.080 ± 0.003` | `0.241 ± 0.011` | `0.33` | **3.0× faster** |
| **finalizer** | controlled types, finalization on scope exit | `0.025 ± 0.000` | `0.050 ± 0.001` | `0.50` | **2.0× faster** |
| **taskelse** | selective wait with an else part | `0.049 ± 0.002` | `0.097 ± 0.001` | `0.51` | **2.0× faster** |
| **numerics** | fixed point and 12-digit float \* | `0.085 ± 0.001` | `0.153 ± 0.001` | `0.56` | **1.8× faster** |
| **indirect** | calls through a subprogram pointer | `0.071 ± 0.001` | `0.106 ± 0.002` | `0.67` | **1.5× faster** |
| **taskflood** | task creation and termination | `0.362 ± 0.017` | `0.467 ± 0.013` | `0.78` | **1.3× faster** |
| **checks** | range and index checks in a hot loop | `0.176 ± 0.004` | `0.208 ± 0.010` | `0.85` | **1.2× faster** |
| **wraparound** | modular arithmetic at the type's top | `0.055 ± 0.001` | `0.064 ± 0.000` | `0.86` | **1.2× faster** |
| **strings** | slices and character work | `0.059 ± 0.000` | `0.067 ± 0.002` | `0.88` | **1.1× faster** |
| **monitor** | protected object, read and update | `0.507 ± 0.006` | `0.530 ± 0.015` | — | *a tie* |
| **sieve** | integer arrays, index checks | `0.059 ± 0.000` | `0.059 ± 0.001` | — | *indistinguishable* |
| **matmul** | dense float, nested loops | `0.030 ± 0.001` | `0.029 ± 0.002` | — | *indistinguishable* |
| **recurse** | call and return | `0.022 ± 0.001` | `0.025 ± 0.001` | — | *indistinguishable* |

## VSCode Extension

| | |
|:--:|:--:|
| ![Diagnostics](readme-images/shot-diagnostics.png) | ![Quick fixes](readme-images/shot-quickfix.png) |
| Diagnostics as you type | Quick fixes from the compiler's own suggestions |
| ![Scenario variables](readme-images/shot-scenario.png) | ![Build and run](readme-images/shot-build.png) |
| Scenario values from the status bar | Build progress in the view and the status bar |

Build and run without leaving the editor: the project view can read both `.gpr` (GNAT)
and `.gpj` (GreenHills) files, shows build progress unit by unit, and runs the result
in the integrated terminal.

**TurboAda: New Project** creates a project from a name: a `.gpr` with a
typed scenario variable, a `src/` directory and a main that prints a
line:

![New Project](readme-images/new-project.gif)

Error messages can be shown in another language. Set `turboada.language`;
anything but English is translated by the editor's language model.

| `turboada.language` | |
| ---------------- | --- |
| `en` | English, straight from the compiler |
| `es` | Spanish |
| `fr` | French |
| `de` | German |
| `zh-CN` | Chinese (Simplified) |
| `ja` | Japanese |
| `hi` | Hindi |
| `lolcat` | `O NOES 'Put_Lin' IS NOT CALLABUL. SRSLY.` |

| Setting | |
| ------- | --- |
| `turboada.compilerPath` | Path to `ta`; `${workspaceFolder}` is substituted |
| `turboada.includePaths` | Directories for with-ed units |
| `turboada.language` | Language for error messages |
| `turboada.formatOnType` | Reindent each line as you type it |
| `turboada.formatOnSave` | Reformat the whole file on save, using a language model |
| `turboada.formatStrength` | How much a reformat may change: `indentation`, `layout` or `style` |
| `turboada.trace.server` | Log the language server traffic to the output channel |

## Use

The compiler emits LLVM IR, so the IR can be taken directly:

```sh
./ta --ir hello.ada -o hello.ll      # Textual LLVM IR
./ta --emit-llvm hello.ada -o hello  # Native - keeping the IR
./ta --ir a.ada b.ada c.ada          # Several units
./ta hello.ll world.ll -o hello      # Link .ll modules
lli hello.ll                         # Interpret the IR
```

## Debugging

Using `-g` builds a binary for LLVM tooling (lldb, lldb-dap) by default; to target gdb use `-ggdb`.
Note that either defaults the build to `-O0` unless an explicit `-O` level is given.

```sh
./ta -g hello.ada -o hello     # Debug info for lldb, lldb-dap, any LLVM tool
./ta -ggdb hello.ada -o hello  # Debug info for gdb's Ada mode
./ta --debug hello             # Debug in the terminal: ta drives lldb-dap
```

In the editor, `F5` runs `ta --dap` — the compiler is its own Debug
Adapter Protocol server via lldb-dap.

![Debugging in VS Code](readme-images/debug-vscode.gif)

### In the terminal

```
$ ./ta --debug demo
(ta) break demo.stack.push
Breakpoint 1 at demo.ada:23
(ta) run
Stopped at demo.stack.push, demo.ada:23
   23            Total := Total + F.Depth;
(ta) bt
#0  demo.stack.push  demo.ada:23
#1  demo             demo.ada:47
(ta) print F.Label
"climb"
```

### In gdb and lldb

The same binaries debug in stock tools. `-g` is plain DWARF, so any LLVM
tool reads it:

```
$ lldb demo
(lldb) b demo.ada:23
(lldb) frame variable f
(frame) f = (depth = 3, label = "climb")
```

`-ggdb` carries the Ada language label instead, which switches gdb into its
Ada mode — aggregates, attributes, and breaks by qualified name:

```
$ gdb demo
(gdb) break demo.stack.push
(gdb) print f
$1 = (depth => 3, label => "climb")
```

## Tests

The ACATS conformance tests (1.11 and 4.2A) are in `tests.zip` - `test.sh` conducts the testing using multi-threading when possible.

```sh
bash test.sh                # All tests: ACATS 1.11 and 4.2A, extensions, projects, bonus, debug, reproducers, fuzz
bash test.sh run c          # One class
bash test.sh run c45        # One group
bash test.sh check          # Run, then diff against the baseline
bash test.sh acats42 c3     # ACATS 4.2A, one group
bash test.sh bonus          # Post Ada 83 features
bash test.sh repro          # Reproducers, managed by the headers in each file
bash test.sh fuzz           # Generated feature-based tests
bash test.sh project gpr    # Project-file cases
bash test.sh bench          # Measures
bash test.sh help           # Command help
```

## Release Workflow

1. Update `turboada.h` with `TURBOADA_VERSION_MINOR` or `TURBOADA_VERSION_MAJOR` through a normal PR and merge to main.
2. Update git with `git tag v1.0 && git push origin v1.0`
3. Allow `release.yml` to verify the tag and that CI passed on `main` for that commit, build and package every host of `release-targets.tsv`, and publish.

The tag refuses to publish unless the tag matches `TURBOADA_VERSION_*` and no release exists under that tag. A tag on an unmerged branch, or one that conflicting with `TURBOADA_VERSION_*`, publishes nothing.
