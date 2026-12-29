property Known_Commands : {"build", "package", "vsix", "clean", "help"}
property Known_Targets  : {"linux", "macos", "freebsd", "windows"}
property Standards      : {"gnu2x", "gnu17", "gnu11"}
property Runtimes       : {"turboada-runtime.ada",                                ¬
                           "turboada-runtime-legacy.ada",                         ¬
                           "turboada-runtime-apis.ada"}
property Icon_Ladder    : {"turboada-icon-16.png",                                ¬
                           "turboada-icon-32.png",                                ¬
                           "turboada-icon-48.png",                                ¬
                           "turboada-icon.png"}
property Icon_Source    : "turboada-icon.png"
property Libraries_Zip  : "bin-libraries.zip"
property Example        : "turboada-example-game"
property Asset_Archive  : "turboada-example-game-assets.zip"
property Game           : "te1"
property Search_Path    : "PATH=/opt/homebrew/bin:/usr/local/bin:$PATH; "
property Container_Run  : " --volume \"$PWD\":/work --workdir /work gcc:13 gcc"
property Version_Query  : "sed -n 's/^#define TURBOADA_VERSION_MAJOR *//p;"       ¬
                        & "s/^#define TURBOADA_VERSION_MINOR *//p'"               ¬
                        & " turboada.h"
property Source_Error   : "'turboada[.][ch]:[0-9]+:[0-9]+: (fatal )?error'"
property MinGW_Runtime  : "'libwinpthread|libgcc_s|libstdc|libiconv"              ¬
                        & "|libxml2|libzstd'"
property LLVM_Libraries : {"/opt/homebrew/opt/llvm/lib/libLLVM.dylib",            ¬
                           "/usr/local/opt/llvm/lib/libLLVM.dylib",               ¬
                           "/Library/Developer/CommandLineTools/usr/lib"          ¬
                         & "/libLLVM.dylib"}
property Leftovers      : "ta ta.exe ta.pdb ta.obj LLVM-C.dll turboada.vsix"      ¬
                        & " icon.rc icon.res icon.res.o te1.rc zig.zip"
property Cleaned        : "staging builds zig test_results acats_logs"            ¬
                        & " .acats-unpack.*"

property Quiet             : false
property Host_Architecture : "x86_64"

property Architectures_Of : {{"linux", {"x86_64", "aarch64", "riscv64",           ¬
                                        "powerpc64le", "powerpc64",               ¬
                                        "mips64", "mips64el"}},                   ¬
                             {"macos", {"universal", "aarch64", "x86_64"}},       ¬
                             {"freebsd", {"x86_64", "aarch64", "riscv64",         ¬
                                          "powerpc64le", "powerpc64"}},           ¬
                             {"windows", {"x86_64", "aarch64"}}}

property Aliases_Of       : {{"amd64", "x86_64"}, {"arm64", "aarch64"},           ¬
                             {"riscv", "riscv64"},                                ¬
                             {"ppc64le", "powerpc64le"},                          ¬
                             {"ppc64", "powerpc64"}}

property Slices_Of        : {{"universal", {"aarch64", "x86_64"}}}
property Abi_Of           : {{"mips64", "gnuabi64"}, {"mips64el", "gnuabi64"}}
property Darwin_Of        : {{"aarch64", "arm64"}, {"x86_64", "x86_64"}}
property Container_Of     : {{"x86_64", "amd64"}, {"aarch64", "arm64"},           ¬
                             {"riscv64", "riscv64"},                              ¬
                             {"powerpc64le", "ppc64le"},                          ¬
                             {"mips64el", "mips64le"}}
property Portable_Cpu_Of  : {{"x86_64", "x86-64-v2"}}

property Programs_Of : {{"gnu",  {"lto", "whole"}},                               ¬
                        {"llvm", {"whole"}},                                      ¬
                        {"zig",  {"whole"}}}

property Flags_Of    : {{"gnu lto",              "-fwhole-program -flto=auto"},   ¬
                        {"gnu whole",            "-fwhole-program"},              ¬
                        {"gnu x86_64",           "-maccumulate-outgoing-args"},   ¬
                        {"native x86_64",        "-march=native"},                ¬
                        {"baseline x86_64",      "-march=x86-64 -mtune=generic"}, ¬
                        {"native aarch64",       "-mcpu=native"},                 ¬
                        {"baseline aarch64",     "-march=armv8-a"},               ¬
                        {"native riscv64",       "-mcpu=native"},                 ¬
                        {"baseline riscv64",     "-march=rv64gc"},                ¬
                        {"native powerpc64le",   "-mcpu=native"},                 ¬
                        {"baseline powerpc64le", "-mcpu=power8"},                 ¬
                        {"native powerpc64",     "-mcpu=native"},                 ¬
                        {"baseline powerpc64",   "-mcpu=powerpc64"},              ¬
                        {"native mips64",        "-march=native"},                ¬
                        {"baseline mips64",      "-march=mips64r2"},              ¬
                        {"native mips64el",      "-march=native"},                ¬
                        {"baseline mips64el",    "-march=mips64r2"},              ¬
                        {"native zig",           "-mcpu=native"},                 ¬
                        {"baseline zig",         "-mcpu=baseline"}}

property Icns_Chunks : {{16, "icp4"}, {32, "icp5"}, {64, "icp6"},                 ¬
                        {128, "ic07"}, {256, "ic08"}, {512, "ic09"},              ¬
                        {1024, "ic10"}}

property Linux_Target   : {Platform     : "linux",                                ¬
                           Optimisation : "-O3 -Wall -g0",                        ¬
                           Libraries    : "-lpthread -ldl -lm",                   ¬
                           Executable   : "ta",                                   ¬
                           Usual        : "x86_64",                               ¬
                           Zig_Target   : "{machine}-linux-{abi}.2.34",           ¬
                           Tool_Targets : {},                                     ¬
                           Resource     : "",                                     ¬
                           Shared       : "'linux/*'",                            ¬
                           Shared_For   : {"x86_64"},                             ¬
                           Required     : "",                                     ¬
                           Artwork      : "png",                                  ¬
                           Icon_Embed   : "",                                     ¬
                           Toolchains   : {"{machine}-linux-{abi}-gcc",           ¬
                                           "{machine}-unknown-linux-{abi}-gcc",   ¬
                                           "docker", "podman", "zig"}}

property Mac_Target     : {Platform     : "macos",                                ¬
                           Optimisation : "-O3 -Wall -g0",                        ¬
                           Libraries    : "",                                     ¬
                           Executable   : "ta",                                   ¬
                           Usual        : "universal",                            ¬
                           Zig_Target   : "{machine}-macos",                      ¬
                           Tool_Targets : {{"gnu", "-arch {darwin}"},             ¬
                                           {"llvm", "-arch {darwin}"}},           ¬
                           Resource     : "",                                     ¬
                           Shared       : "'macos/*'",                            ¬
                           Shared_For   : {"universal", "aarch64", "x86_64"},     ¬
                           Required     : "",                                     ¬
                           Artwork      : "icns",                                 ¬
                           Icon_Embed   : "cp {folder}/__MACOSX/._ta"             ¬
                                        & " {folder}/__MACOSX/._te1",             ¬
                           Toolchains   : {"gcc", "clang", "zig"}}

property FreeBSD_Target : {Platform     : "freebsd",                              ¬
                           Optimisation : "-O3 -Wall -g0",                        ¬
                           Libraries    : "-lpthread -lm",                        ¬
                           Executable   : "ta",                                   ¬
                           Usual        : "x86_64",                               ¬
                           Zig_Target   : "{machine}-freebsd",                    ¬
                           Tool_Targets : {},                                     ¬
                           Resource     : "",                                     ¬
                           Shared       : "",                                     ¬
                           Shared_For   : {},                                     ¬
                           Required     : "",                                     ¬
                           Artwork      : "png",                                  ¬
                           Icon_Embed   : "",                                     ¬
                           Toolchains   : {"zig"}}

property Windows_Target : {Platform     : "windows",                              ¬
                           Optimisation : "-O2 -Wall -g0",                        ¬
                           Libraries    : "-static",                              ¬
                           Executable   : "ta.exe",                               ¬
                           Usual        : "x86_64",                               ¬
                           Zig_Target   : "{machine}-windows-gnu",                ¬
                           Tool_Targets : {{"llvm",                               ¬
                                            "--target={machine}-w64-mingw32"}},   ¬
                           Resource     : " $(ls staging/turboada-icon.o"         ¬
                                        & " 2>/dev/null)",                        ¬
                           Shared       : "'*.dll'",                              ¬
                           Shared_For   : {"x86_64"},                             ¬
                           Required     : "LLVM-C.dll",                           ¬
                           Artwork      : "ico",                                  ¬
                           Icon_Embed   : "",                                     ¬
                           Toolchains   : {"{machine}-w64-mingw32-gcc",           ¬
                                           "clang", "zig"}}

property Proof_Programs : {{"hello", "packaged ta works",                         ¬
                            "with Text_IO; procedure Hello is begin"              ¬
                          & " Text_IO.Put_Line (\"packaged ta works\");"          ¬
                          & " end Hello;"},                                       ¬
                           {"legacy", "legacy units served",                      ¬
                            "with Ada.Strings.Fixed, Text_IO;"                    ¬
                          & " procedure Legacy is begin Text_IO.Put_Line"         ¬
                          & " (Ada.Strings.Fixed.Trim"                            ¬
                          & " (\"  legacy units served  \","                      ¬
                          & " Ada.Strings.Both)); end Legacy;"},                  ¬
                           {"apis", "zlib 1.",                                    ¬
                            "with Interfaces.C.Strings, Text_IO, Zlib;"           ¬
                          & " procedure Apis is begin Text_IO.Put_Line"           ¬
                          & " (\"zlib \" & Interfaces.C.Strings.Value"            ¬
                          & " (Zlib.zlibVersion)); end Apis;"}}

property Split_Bundle   : "awk '/^<\\/script>$/ { out = \"\"; next }"             ¬
                        & linefeed                                                ¬
                        & "/^<script/ { match ($0, /id=\"[^\"]*\"/);"             ¬
                        & " name = substr ($0, RSTART + 4, RLENGTH - 5);"         ¬
                        & " out = (name ~ /^(extension.vsixmanifest|\\[)/)"       ¬
                        & " ? \"staging/vsix/\" name"                             ¬
                        & " : \"staging/vsix/extension/\" name; next }"           ¬
                        & linefeed                                                ¬
                        & "out != \"\" { print > out }'"                          ¬
                        & " turboada-extension.html"

property Usage : "Makes TurboAda: the compiler, the runtimes beside it and"       ¬
               & " the libraries programs load." & linefeed & linefeed            ¬
               & "  osascript make.applescript [quiet] [command] [target]"        ¬
               & " [machine]" & linefeed & linefeed                               ¬
               & "  build    The compiler, its runtimes and libraries in"         ¬
               & " bin-<target>; the default." & linefeed                         ¬
               & "  package  Everything a release carries, in"                    ¬
               & " builds/bin-<target>-<machine>, zipped beside it and"           ¬
               & " proven: version, programs built and run, the macOS"            ¬
               & " slices, the Windows DLL set." & linefeed                       ¬
               & "  vsix     The VS Code extension, bin-<target>/"                ¬
               & "turboada.vsix." & linefeed                                      ¬
               & "  clean    Deletes the bin-<target> folders, builds,"           ¬
               & " staging, the test results and the leftovers of older"          ¬
               & " builds." & linefeed                                            ¬
               & "  help     Shows this." & linefeed & linefeed                   ¬
               & "  target   linux, macos, freebsd or windows; macos by"          ¬
               & " default." & linefeed                                           ¬
               & "  machine  x86_64 or aarch64; linux and freebsd also"           ¬
               & " riscv64, powerpc64le and powerpc64, linux also mips64"         ¬
               & " and mips64el; macos also universal, both slices, its"          ¬
               & " default. Every other target defaults to x86_64."               ¬
               & linefeed                                                         ¬
               & "  quiet    No dialog at all: progress on standard error,"       ¬
               & " the report on standard output, a failure as a non-zero"        ¬
               & " exit. Also when the CI variable is set." & linefeed            ¬
               & linefeed                                                         ¬
               & "The default machine builds in bin-<target>, any other in"       ¬
               & " bin-<target>-<machine>. Each build tries its"                  ¬
               & " configurations in order - compiler, C standard,"               ¬
               & " whole-program optimisation, processor - and remembers"         ¬
               & " the first that works in .configuration, which it tries"        ¬
               & " first the next time. The command line tools give the C"        ¬
               & " compiler and lipo, Homebrew gives libLLVM and, for"            ¬
               & " another target, Zig; the script offers to install each"        ¬
               & " one that is missing. Run without arguments, it asks"           ¬
               & " what to make."

on Look_Up (Table, Wanted)
  repeat with Row in Table
    if item 1 of Row is Wanted then return item 2 of Row
  end repeat
  return ""
end Look_Up

on Replaced (Whole, Wanted, Replacement)
  set Saved to AppleScript's text item delimiters
  set AppleScript's text item delimiters to Wanted
  set Pieces to text items of Whole
  set AppleScript's text item delimiters to Replacement
  set Rebuilt to Pieces as text
  set AppleScript's text item delimiters to Saved
  return Rebuilt
end Replaced

on Filled (Pattern, Architecture)
  set Abi to Look_Up (Abi_Of, Architecture)
  if Abi is "" then set Abi to "gnu"
  set Filled_In to Replaced (Pattern, "{machine}", Architecture)
  set Filled_In to Replaced (Filled_In, "{abi}", Abi)
  return Replaced (Filled_In, "{darwin}", Look_Up (Darwin_Of, Architecture))
end Filled

on Joined (Pieces, Separator)
  set Saved to AppleScript's text item delimiters
  set AppleScript's text item delimiters to Separator
  set Whole to Pieces as text
  set AppleScript's text item delimiters to Saved
  return Whole
end Joined

on Head_Of (Command)
  set Saved to AppleScript's text item delimiters
  set AppleScript's text item delimiters to " "
  set Head to text item 1 of Command
  set AppleScript's text item delimiters to Saved
  return Head
end Head_Of

on Target_Named (Wanted)
  repeat with Candidate in {Linux_Target, Mac_Target, FreeBSD_Target,             ¬
                            Windows_Target}
    if Platform of Candidate is Wanted then return contents of Candidate
  end repeat
end Target_Named

on Architecture_Named (Wanted)
  set Canonical to Look_Up (Aliases_Of, Wanted)
  if Canonical is "" then return Wanted
  return Canonical
end Architecture_Named

on Architectures_For (Target)
  return Look_Up (Architectures_Of, Platform of Target)
end Architectures_For

on Built_Architectures (Architecture)
  set Slices to Look_Up (Slices_Of, Architecture)
  if Slices is "" then return {Architecture}
  return Slices
end Built_Architectures

on Is_Foreign (Target, Architecture)
  return Platform of Target is not "macos"                                        ¬
      or Architecture is not Host_Architecture
end Is_Foreign

on Runs_Here (Target, Architecture)
  return Platform of Target is "macos"                                            ¬
     and Built_Architectures (Architecture) contains Host_Architecture
end Runs_Here

on Bin_Folder (Target, Architecture)
  if Architecture is Usual of Target then return "bin-" & Platform of Target
  return "bin-" & Platform of Target & "-" & Architecture
end Bin_Folder

on Perform (Here, Command)
  return do shell script Search_Path & "cd " & quoted form of Here                ¬
                       & " && " & Command
end Perform

on Succeeds (Here, Command)
  try
    Perform (Here, Command)
    return true
  on error
    return false
  end try
end Succeeds

on Halt (Headline, Detail)
  if Quiet then error Headline & linefeed & Detail number 1
  display dialog Headline & return & return & Detail                              ¬
    buttons {"OK"} default button "OK" with icon stop
  error number -128
end Halt

on Offer (Need, Question, Command)
  if Quiet then Halt (Need, "Run " & Command                                      ¬
                          & ", then run this script again.")
  display dialog Need & return & return & Question                                ¬
    buttons {"Cancel", "Install"} default button "Install"                        ¬
    cancel button "Cancel"
end Offer

on Install_In_Terminal (Need, Question, Command)
  Offer (Need, Question, Command)
  tell application "Terminal"
    activate
    do script Command
  end tell
  Halt ("Installing with " & Command & ".",                                       ¬
        "Run this script again once Homebrew has finished.")
end Install_In_Terminal

on Stage (Headline)
  if Quiet then
    log Headline
  else
    display notification Headline with title "TurboAda"
  end if
end Stage

on Family_Of (Toolchain)
  if Toolchain is "zig" then return "zig"
  if Toolchain contains "clang" then return "llvm"
  return "gnu"
end Family_Of

on Driver_For (Toolchain, Architecture)
  if Toolchain is "zig" then return "zig cc"
  if Toolchain is in {"docker", "podman"} then
    set Container_Platform to Look_Up (Container_Of, Architecture)
    if Container_Platform is "" then return ""
    return Toolchain & " run --rm --platform linux/" & Container_Platform         ¬
         & Container_Run
  end if
  return Toolchain
end Driver_For

on Slice_Flags (Target, Configuration, Architecture)
  set Foreign to Is_Foreign (Target, Architecture)
  set Cpu to Cpu of Configuration
  if Cpu is "native" and Foreign then set Cpu to "baseline"
  if Family of Configuration is "zig" then
    set Cpu_Flags to Look_Up (Flags_Of, Cpu & " zig")
    if not Foreign then return Cpu_Flags
    return "-target " & Filled (Zig_Target of Target, Architecture)               ¬
         & " " & Cpu_Flags
  end if
  return Filled (Look_Up (Tool_Targets of Target, Family of Configuration),       ¬
                 Architecture)                                                    ¬
       & " " & Look_Up (Flags_Of, Cpu & " " & Architecture)                        ¬
       & " " & Look_Up (Flags_Of, Family of Configuration & " " & Architecture)
end Slice_Flags

on Configurations (Target, Architecture, Cpus, Remembered)
  set Found to {}
  repeat with Toolchain_Entry in Toolchains of Target
    set Toolchain to Filled (contents of Toolchain_Entry, Architecture)
    set Family    to Family_Of (Toolchain)
    set Driver    to Driver_For (Toolchain, Architecture)
    if Driver is not "" then
      repeat with Standard_Entry in Standards
        set Standard to contents of Standard_Entry
        repeat with Program_Entry in Look_Up (Programs_Of, Family)
          set Program to contents of Program_Entry
          repeat with Cpu_Entry in Cpus
            set Cpu to contents of Cpu_Entry
            set Configuration to                                                  ¬
              {Spelling  : Joined ({Toolchain, Standard, Program, Cpu}, "/"),     ¬
               Toolchain : Toolchain,                                             ¬
               Family    : Family,                                                ¬
               Driver    : Driver,                                                ¬
               Cpu       : Cpu,                                                   ¬
               Flags     : "-std=" & Standard & " "                               ¬
                         & Look_Up (Flags_Of, Family & " " & Program)}
            if Spelling of Configuration is Remembered then
              set beginning of Found to Configuration
            else
              set end of Found to Configuration
            end if
          end repeat
        end repeat
      end repeat
    end if
  end repeat
  return Found
end Configurations

on Described (Target, Architecture, Configuration)
  set Pieces to {Driver of Configuration, Flags of Configuration}
  repeat with Slice in Built_Architectures (Architecture)
    set end of Pieces to Slice_Flags (Target, Configuration, contents of Slice)
  end repeat
  return Joined (Pieces, " ")
end Described

on Compile_Command (Target, Architecture, Configuration, Output, Resource)
  set Common to Driver of Configuration & " " & Optimisation of Target            ¬
              & " " & Flags of Configuration
  set Slices to Built_Architectures (Architecture)
  if (count of Slices) is 1 then
    return Common & " " & Slice_Flags (Target, Configuration, Architecture)       ¬
         & " -o " & Output & " turboada.c" & Resource                             ¬
         & " " & Libraries of Target
  end if
  set Commands to {}
  set Paths    to {}
  repeat with Slice_Entry in Slices
    set Slice      to contents of Slice_Entry
    set Slice_Path to "staging/" & Executable of Target & "-" & Slice
    set end of Paths    to Slice_Path
    set end of Commands to Common & " "                                           ¬
                         & Slice_Flags (Target, Configuration, Slice)             ¬
                         & " -o " & Slice_Path & " turboada.c" & Resource         ¬
                         & " " & Libraries of Target
  end repeat
  return Joined (Commands, " && ") & " && lipo -create -output " & Output         ¬
       & " " & Joined (Paths, " ")
end Compile_Command

on Build_Compiler (Here, Target, Architecture, Folder_Path, Cpus, Resource)
  set Memory        to Folder_Path & "/.configuration"
  set Output        to Folder_Path & "/" & Executable of Target
  set Remembered    to ""
  set Rejected      to {}
  set First_Failure to ""
  set Tried         to {}
  try
    set Remembered to Perform (Here, "cat " & Memory)
  end try
  Perform (Here, "mkdir -p staging " & Folder_Path)
  repeat with Configuration in Configurations (Target, Architecture, Cpus,        ¬
                                               Remembered)
    set Name_Of to Spelling of Configuration
    set Driver  to Driver of Configuration
    if Tried does not contain Toolchain of Configuration then
      set end of Tried to Toolchain of Configuration
    end if
    if Rejected does not contain Toolchain of Configuration                       ¬
      and Succeeds (Here, "command -v " & Head_Of (Driver)) then
      Stage ("compiling turboada.c with "                                         ¬
           & Described (Target, Architecture, Configuration))
      try
        set Warnings to Perform (Here, Compile_Command (Target,                   ¬
                                                        Architecture,             ¬
                                                        Configuration,            ¬
                                                        Output,                   ¬
                                                        Resource)                 ¬
                                     & " 2>&1")
        if Runs_Here (Target, Architecture) then
          Perform (Here, "./" & Output & " --version")
        end if
        Perform (Here, "echo " & Name_Of & " > " & Memory)
        return "Built " & Output & " with " & Name_Of                             ¬
             & ", remembered in " & Memory & "." & return & return                ¬
             & Warnings
      on error Failure number Code
        if Code is -128 then error number -128
        if First_Failure is "" then set First_Failure to Failure
        if Succeeds (Here, "printf %s " & quoted form of Failure                  ¬
                         & " | grep -Eq " & Source_Error) then
          if Name_Of is Remembered then
            Halt (Name_Of & " built turboada.c last time and rejects it now.",    ¬
                  Failure)
          end if
          set end of Rejected to Toolchain of Configuration
        else if Name_Of is Remembered then
          Perform (Here, "rm -f " & Memory)
        end if
      end try
    end if
  end repeat
  set Needed to "Building for " & Platform of Target & " " & Architecture         ¬
              & " needs one of: " & Joined (Tried, " ") & "."
  if First_Failure is not "" then
    Halt ("No configuration builds turboada.c for " & Platform of Target          ¬
        & " " & Architecture & ". The first said:",                               ¬
          First_Failure)
  end if
  if Platform of Target is "macos" then
    Halt (Needed, "Install one, then run this script again.")
  end if
  if not Succeeds (Here, "command -v brew") then
    Halt (Needed, "Zig builds every target: install Homebrew from"                ¬
                & " https://brew.sh and run brew install zig, then run"           ¬
                & " this script again.")
  end if
  Install_In_Terminal (Needed, "Zig builds every target. Install it with"         ¬
                             & " Homebrew now?", "brew install zig")
end Build_Compiler

on Pack_Extension (Here, Folder_Path)
  if not Succeeds (Here, "command -v node") then
    Halt ("node is needed to fold the compiler's tables into the extension.",     ¬
          "Install it, for example with brew install node, then run this"         ¬
        & " script again.")
  end if
  Stage ("packing turboada.vsix")
  Perform (Here, "rm -rf staging/vsix"                                            ¬
               & " && mkdir -p staging/vsix/extension/syntaxes " & Folder_Path    ¬
               & " && cp turboada-icon.png turboada-logo.png"                     ¬
               & " staging/vsix/extension/")
  if not Succeeds (Here, "cp turboada-manual.md staging/vsix/extension/") then
    Stage ("turboada-manual.md is missing: packing without it")
  end if
  Perform (Here, Split_Bundle)
  Perform (Here, "node staging/vsix/extension/fold-tables.js"                     ¬
               & " staging/vsix/extension turboada.h")
  Perform (Here, "rm -f staging/vsix/extension/fold-tables.js " & Folder_Path     ¬
               & "/turboada.vsix && cd staging/vsix && zip -qr "                  ¬
               & quoted form of (Here & "/" & Folder_Path & "/turboada.vsix")     ¬
               & " .")
  Perform (Here, "rm -rf staging/vsix")
end Pack_Extension

on Open_Fresh (Path_Name)
  set File_Handle to open for access (POSIX file Path_Name)                       ¬
                       with write permission
  set eof File_Handle to 0
  return File_Handle
end Open_Fresh

on Write_Text (Path_Name, Content)
  set File_Handle to Open_Fresh (Path_Name)
  try
    write Content to File_Handle as «class utf8»
  end try
  close access File_Handle
end Write_Text

on Write_Big_Integer (File_Handle, Value)
  write Value to File_Handle as integer
end Write_Big_Integer

on Write_Big_Short (File_Handle, Value)
  set Half_Word to Value mod 65536
  if Half_Word > 32767 then set Half_Word to Half_Word - 65536
  write Half_Word to File_Handle as small integer
end Write_Big_Short

on Write_Little_Integer (File_Handle, Value)
  Write_Big_Short (File_Handle, (Value mod 256) * 256                             ¬
                              + (Value div 256) mod 256)
  Write_Big_Short (File_Handle, ((Value div 65536) mod 256) * 256                 ¬
                              + (Value div 16777216) mod 256)
end Write_Little_Integer

on Write_Zero_Bytes (File_Handle, How_Many)
  repeat (How_Many div 2) times
    Write_Big_Short (File_Handle, 0)
  end repeat
end Write_Zero_Bytes

on Big_Number (Path_Name, Byte_Index)
  return read (POSIX file Path_Name) from Byte_Index to Byte_Index + 3            ¬
              as integer
end Big_Number

on File_Length (Here, Path_Name)
  return (Perform (Here, "wc -c < " & Path_Name)) as integer
end File_Length

on Write_Ico (Here, Folder_Path)
  set File_Handle to Open_Fresh (Here & "/" & Folder_Path & "/turboada-icon.ico")
  set Data_Offset to 6 + 16 * (count of Icon_Ladder)
  try
    Write_Big_Short (File_Handle, 0)
    Write_Big_Short (File_Handle, 256)
    Write_Big_Short (File_Handle, (count of Icon_Ladder) * 256)
    repeat with Entry in Icon_Ladder
      set Entry_Path   to Here & "/" & Entry
      set Entry_Length to File_Length (Here, Entry)
      set Dimensions   to (Big_Number (Entry_Path, 17) mod 256) * 256             ¬
                        + Big_Number (Entry_Path, 21) mod 256
      Write_Big_Short (File_Handle, Dimensions)
      repeat with Field in {0, 256, 8192}
        Write_Big_Short (File_Handle, Field)
      end repeat
      Write_Little_Integer (File_Handle, Entry_Length)
      Write_Little_Integer (File_Handle, Data_Offset)
      set Data_Offset to Data_Offset + Entry_Length
    end repeat
    repeat with Entry in Icon_Ladder
      write (read (POSIX file (Here & "/" & Entry)) as data) to File_Handle
    end repeat
  end try
  close access File_Handle
end Write_Ico

on Write_Icns (Here, Folder_Path)
  set Source_Path   to Here & "/" & Icon_Source
  set Source_Length to File_Length (Here, Icon_Source)
  set Icns_Path     to Here & "/" & Folder_Path & "/turboada-icon.icns"
  set Icns_Length   to Source_Length + 16
  set Data_Length   to Icns_Length + 4
  set Chunk         to Look_Up (Icns_Chunks, Big_Number (Source_Path, 17))
  if Chunk is "" then set Chunk to "ic07"
  set File_Handle to Open_Fresh (Icns_Path)
  try
    write "icns" to File_Handle
    Write_Big_Integer (File_Handle, Source_Length + 16)
    write Chunk to File_Handle
    Write_Big_Integer (File_Handle, Source_Length + 8)
    write (read (POSIX file Source_Path) as data) to File_Handle
  end try
  close access File_Handle
  Perform (Here, "mkdir -p " & Folder_Path & "/__MACOSX")
  set File_Handle to Open_Fresh (Here & "/" & Folder_Path & "/__MACOSX/._ta")
  try
    repeat with Field in {333319, 131072}
      Write_Big_Integer (File_Handle, Field)
    end repeat
    Write_Zero_Bytes (File_Handle, 16)
    Write_Big_Short (File_Handle, 2)
    repeat with Field in {9, 50, 32, 2, 82, 256 + Data_Length + 46}
      Write_Big_Integer (File_Handle, Field)
    end repeat
    Write_Zero_Bytes (File_Handle, 8)
    Write_Big_Short (File_Handle, 1024)
    Write_Zero_Bytes (File_Handle, 22)
    repeat with Field in {256, 256 + Data_Length, Data_Length, 46}
      Write_Big_Integer (File_Handle, Field)
    end repeat
    Write_Zero_Bytes (File_Handle, 240)
    Write_Big_Integer (File_Handle, Icns_Length)
    write (read (POSIX file Icns_Path) as data) to File_Handle
    Write_Zero_Bytes (File_Handle, 24)
    repeat with Field in {28, 46, 0}
      Write_Big_Short (File_Handle, Field)
    end repeat
    write "icns" to File_Handle
    repeat with Field in {0, 10, -16455, -1}
      Write_Big_Short (File_Handle, Field)
    end repeat
    Write_Big_Integer (File_Handle, 0)
  end try
  close access File_Handle
end Write_Icns

on Write_Artwork (Here, Target, Architecture, Folder_Path)
  if Artwork of Target is "icns" then
    Write_Icns (Here, Folder_Path)
  else if Artwork of Target is "ico" then
    Write_Ico (Here, Folder_Path)
    Write_Text (Here & "/staging/icon.rc",                                        ¬
                "1 ICON \"" & Here & "/" & Folder_Path & "/turboada-icon.ico\""   ¬
              & linefeed)
    Perform (Here, "rm -f staging/turboada-icon.o; for compiler in "              ¬
                 & Architecture & "-w64-mingw32-windres windres"                  ¬
                 & " llvm-windres; do command -v $compiler"                       ¬
                 & " && $compiler staging/icon.rc -O coff"                        ¬
                 & " -o staging/turboada-icon.o && break; done; true")
  else
    Perform (Here, "cp " & Icon_Source & " " & Folder_Path & "/")
    Write_Text (Here & "/" & Folder_Path & "/turboada.desktop",                   ¬
                Joined ({"[Desktop Entry]",                                       ¬
                         "Type=Application",                                      ¬
                         "Name=TurboAda",                                         ¬
                         "Comment=TurboAda compiler",                             ¬
                         "Exec=ta %F",                                            ¬
                         "Icon=turboada-icon",                                    ¬
                         "Terminal=true",                                         ¬
                         "Categories=Development;Building;",                      ¬
                         ""}, linefeed))
  end if
end Write_Artwork

on Place_Libraries (Here, Target, Architecture, Folder_Path)
  if Shared of Target is "" then
    return Platform of Target & " programs load no bundled libraries."
  end if
  if not Succeeds (Here, "test -f " & Libraries_Zip) then
    return Libraries_Zip & " is missing: no libraries are placed beside"          ¬
         & " the compiler."
  end if
  if Shared_For of Target does not contain Architecture then
    return Libraries_Zip & " carries no " & Platform of Target                    ¬
         & " libraries built for " & Architecture & "."
  end if
  Perform (Here, "unzip -qoj " & Libraries_Zip & " " & Shared of Target           ¬
               & " -d " & Folder_Path & " || test $? -eq 11")
  return "Unpacked the " & Platform of Target & " libraries programs load"        ¬
       & " into " & Folder_Path & "."
end Place_Libraries

on Build_Example (Here, Target, Architecture, Folder_Path)
  if not Succeeds (Here, "test -f " & Asset_Archive) then
    return Asset_Archive & " is missing: " & Game & " ships as source only."
  end if
  if not Runs_Here (Target, Architecture) then
    Perform (Here, "cp " & Asset_Archive & " " & Folder_Path & "/")
    return "Cross package: " & Game & " is not built; " & Example                 ¬
         & " ships as source and asset zip; the built compiler cannot run"        ¬
         & " here."
  end if
  Stage ("building " & Game & " from " & Example & ".ada")
  set Portable_Cpu to Look_Up (Portable_Cpu_Of, Host_Architecture)
  if Portable_Cpu is "" then set Portable_Cpu to "generic"
  Perform (Here, "unzip -qo " & Asset_Archive & " -d " & Folder_Path              ¬
               & " && TA_TARGET_CPU=" & Portable_Cpu & " ./" & Folder_Path        ¬
               & "/ta --gnat -O2 " & Example & ".ada -o " & Folder_Path & "/"     ¬
               & Game & " && rm -f " & Folder_Path & "/" & Game & ".native.ll "   ¬
               & Folder_Path & "/" & Game & ".native.ali")
  if Icon_Embed of Target is not "" then
    Perform (Here, Replaced (Icon_Embed of Target, "{folder}", Folder_Path))
  end if
  return "Built " & Folder_Path & "/" & Game & "."
end Build_Example

on Prove_Archive (Here, Target, Architecture, Archive)
  if Required of Target is not "" then
    if not Succeeds (Here, "unzip -l " & Archive & " | grep -qi "                 ¬
                         & Required of Target) then
      Halt (Archive & " does not carry " & Required of Target & ".", "")
    end if
    if Succeeds (Here, "unzip -l " & Archive & " | grep -Eqi "                    ¬
                     & MinGW_Runtime) then
      Halt (Archive & " carries a MinGW runtime DLL.", "")
    end if
  end if
  if Platform of Target is "macos" then
    repeat with Slice in Built_Architectures (Architecture)
      set Darwin to Look_Up (Darwin_Of, contents of Slice)
      if not Succeeds (Here, "lipo -archs staging/proof/ta | grep -qw "           ¬
                           & Darwin) then
        Halt (Archive & " lacks the " & Darwin & " slice.", "")
      end if
    end repeat
  end if
  set Version_Lines to Perform (Here, Version_Query)
  set Expected to "ta " & Joined (paragraphs of Version_Lines, ".")
  if not Runs_Here (Target, Architecture) then
    if Platform of Target is "windows" and Architecture is "x86_64"               ¬
       and Succeeds (Here, "command -v wine") then
      set Answer to Perform (Here, "cd staging/proof && env -u TMPDIR"            ¬
                                 & " wine ./ta.exe --version | tr -d '\\r'")
      if Answer is not Expected then
        Halt ("The packaged compiler does not answer '" & Expected                ¬
            & "' under wine.", Answer)
      end if
      return Archive & " runs under wine."
    end if
    return Archive & " was built for " & Platform of Target & " "                 ¬
         & Architecture & " and cannot run here."
  end if
  if Perform (Here, "staging/proof/ta --version") is not Expected then
    Halt ("The packaged compiler does not answer '" & Expected & "'.", "")
  end if
  repeat with Program in Proof_Programs
    set Unit to item 1 of Program
    Write_Text (Here & "/staging/proof/" & Unit & ".adb",                         ¬
                item 3 of Program & linefeed)
    set Answer to Perform (Here, "cd staging/proof && ./ta " & Unit               ¬
                               & ".adb -o " & Unit & " >/dev/null && ./"          ¬
                               & Unit)
    if Answer does not start with item 2 of Program then
      Halt ("The packaged compiler cannot build and run " & Unit & ".adb.",       ¬
            Answer)
    end if
  end repeat
  return Archive & " builds and runs programs."
end Prove_Archive

on Make_Build (Here, Target, Architecture)
  set Folder_Path to Bin_Folder (Target, Architecture)
  if Runs_Here (Target, Architecture) then Require_LLVM (Here)
  set Report to Build_Compiler (Here, Target, Architecture, Folder_Path,          ¬
                                {"native", "any"}, "")
  Perform (Here, "cp " & Joined (Runtimes, " ") & " " & Folder_Path & "/")
  return Joined ({Report, Place_Libraries (Here, Target, Architecture,            ¬
                                           Folder_Path)}, return)
end Make_Build

on Make_Package (Here, Target, Architecture)
  set Bin              to Bin_Folder (Target, Architecture)
  set Folder_Path      to "builds/bin-" & Platform of Target & "-" & Architecture
  set Archive          to Folder_Path & ".zip"
  set Required_Library to Required of Target
  if Runs_Here (Target, Architecture) then Require_LLVM (Here)
  if Required_Library is not ""                                                   ¬
     and Shared_For of Target does not contain Architecture                       ¬
     and not Succeeds (Here, "test -f " & Bin & "/" & Required_Library) then
    Halt (Libraries_Zip & " carries " & Required_Library & " for "                ¬
        & Joined (Shared_For of Target, " ") & " only.",                          ¬
          "Put one built for " & Architecture & " in " & Bin                      ¬
        & "/ and package again.")
  end if
  Stage ("emptying " & Folder_Path)
  Perform (Here, "Kept=`cat " & Folder_Path & "/.configuration 2>/dev/null`;"     ¬
               & " rm -rf " & Folder_Path & " && mkdir -p staging " & Folder_Path ¬
               & " && { test -z \"$Kept\" || echo \"$Kept\" > " & Folder_Path     ¬
               & "/.configuration; }")
  Pack_Extension (Here, Folder_Path)
  Write_Artwork (Here, Target, Architecture, Folder_Path)
  set Report to Build_Compiler (Here, Target, Architecture, Folder_Path,          ¬
                                {"baseline", "any"}, Resource of Target)
  Perform (Here, "rm -f " & Folder_Path & "/turboada-icon.ico && cp "             ¬
               & Joined (Runtimes, " ") & " " & Example & ".ada "                 ¬
               & Folder_Path & "/")
  set Notes to {Report}
  set end of Notes to Place_Libraries (Here, Target, Architecture, Folder_Path)
  if Required_Library is not "" then
    Perform (Here, "test ! -f " & Bin & "/" & Required_Library                    ¬
                 & " || cp " & Bin & "/" & Required_Library & " "                 ¬
                 & Folder_Path & "/")
  end if
  set end of Notes to Build_Example (Here, Target, Architecture, Folder_Path)
  Stage ("packing " & Archive)
  Perform (Here, "rm -f " & Archive & " && cd " & Folder_Path                     ¬
               & " && zip -qr " & quoted form of (Here & "/" & Archive)           ¬
               & " . -x '.*'")
  Stage ("proving " & Archive)
  Perform (Here, "rm -rf staging/proof && mkdir -p staging/proof"                 ¬
               & " && unzip -q " & Archive & " -d staging/proof")
  set end of Notes to Prove_Archive (Here, Target, Architecture, Archive)
  Perform (Here, "rm -rf staging/proof")
  set end of Notes to "Packaged " & Archive & "."
  return Joined (Notes, return)
end Make_Package

on Make_Extension (Here, Target, Architecture)
  set Folder_Path to Bin_Folder (Target, Architecture)
  Pack_Extension (Here, Folder_Path)
  return "Built " & Folder_Path & "/turboada.vsix."
end Make_Extension

on Clean (Here)
  set Bins to {}
  repeat with Known in Known_Targets
    set end of Bins to "bin-" & contents of Known & " bin-"                       ¬
                     & contents of Known & "-*"
  end repeat
  Perform (Here, "rm -f " & Leftovers & " && rm -rf " & Cleaned & " "             ¬
               & Joined (Bins, " "))
  return "Cleaned."
end Clean

on Script_Directory ()
  try
    set Script_Path to POSIX path of (path to me)
    set Script_Folder to do shell script "dirname "                               ¬
                                       & quoted form of Script_Path
    if Succeeds (Script_Folder, "test -e make.applescript") then
      return Script_Folder
    end if
  end try
  return do shell script "pwd"
end Script_Directory

on Arguments_Of (Argv)
  set Supplied to {}
  try
    repeat with Argument in Argv
      set end of Supplied to Argument as text
    end repeat
  on error
    return {}
  end try
  return Supplied
end Arguments_Of

on Require_File (Here, File_Name)
  if Succeeds (Here, "test -e " & File_Name) then return
  Halt ("Cannot find " & File_Name & ".",                                         ¬
        "Run this script from the folder it came in, beside the sources.")
end Require_File

on Require_Command_Line_Tools (Here)
  if Succeeds (Here, "xcrun --find lipo") then return
  Offer ("The command line tools, the C compiler and lipo, are needed to"         ¬
       & " build the compiler.", "Install them now?",                             ¬
         "xcode-select --install")
  Succeeds (Here, "xcode-select --install")
  Halt ("Installation requested.",                                                ¬
        "Accept Apple's installer, then run this script again"                    ¬
      & " once the command line tools are in place.")
end Require_Command_Line_Tools

on Require_LLVM (Here)
  repeat with Candidate in LLVM_Libraries
    if Succeeds (Here, "test -e " & Candidate) then return
  end repeat
  if not Succeeds (Here, "command -v brew") then
    Halt ("libLLVM is missing and Homebrew is not installed.",                    ¬
          "Install Homebrew from https://brew.sh, then run this script again.")
  end if
  Install_In_Terminal ("libLLVM is needed to produce native executables.",        ¬
                       "Install it with Homebrew now?", "brew install llvm")
end Require_LLVM

on Chosen_Command ()
  set Choice to choose from list {"build", "package", "vsix", "clean",            ¬
                                  "help"}                                         ¬
    with title "TurboAda" with prompt Usage default items {"build"}
  if Choice is false then error number -128
  return item 1 of Choice
end Chosen_Command

on Chosen_Target ()
  set Choice to choose from list Known_Targets with title "TurboAda"              ¬
    with prompt "Make it for which target?" default items {"macos"}
  if Choice is false then error number -128
  return item 1 of Choice
end Chosen_Target

on run Argv
  set Quiet to (system attribute "CI") is not ""
  set Host_Architecture to Architecture_Named (do shell script "uname -m")
  try
    set Here                  to Script_Directory ()
    set Action                to ""
    set Wanted_Platform       to ""
    set Wanted_Architecture   to ""
    set Every_Architecture    to {}
    repeat with Row in Architectures_Of
      set Every_Architecture to Every_Architecture & item 2 of Row
    end repeat
    set Supplied to Arguments_Of (Argv)
    if Supplied contains "quiet" then set Quiet to true
    repeat with Argument in Supplied
      set Requested to contents of Argument
      if Action is "" and Known_Commands contains Requested then
        set Action to Requested
      else if Wanted_Platform is "" and Known_Targets contains Requested then
        set Wanted_Platform to Requested
      else if Wanted_Architecture is "" and Every_Architecture contains           ¬
              Architecture_Named (Requested) then
        set Wanted_Architecture to Architecture_Named (Requested)
      else if Requested is not "quiet" then
        Halt ("'" & Requested & "' is neither a command, a target nor a"          ¬
            & " machine.", Usage)
      end if
    end repeat
    if Supplied is {} and not Quiet then
      set Action to Chosen_Command ()
      if Action is in {"build", "package", "vsix"} then
        set Wanted_Platform to Chosen_Target ()
      end if
    end if
    if Action is "" then set Action to "build"
    if Wanted_Platform is "" then set Wanted_Platform to "macos"
    set Target to Target_Named (Wanted_Platform)
    if Wanted_Architecture is "" then set Wanted_Architecture to Usual of Target
    if Architectures_For (Target) does not contain Wanted_Architecture then
      Halt ("Machine '" & Wanted_Architecture & "' is not one "                   ¬
          & Wanted_Platform & " is built for.",                                   ¬
            "Ask for one of " & Joined (Architectures_For (Target), ", ")         ¬
          & ".")
    end if
    if Action is "help" then
      set Report to Usage
    else if Action is "clean" then
      set Report to Clean (Here)
    else
      set Needed to {"turboada-extension.html"}
      if Action is not "vsix" then
        set Needed to Needed & {"turboada.c", "turboada.h"} & Runtimes
      end if
      if Action is "package" then
        set Needed to Needed & Icon_Ladder & {Libraries_Zip}
      end if
      repeat with File_Name in Needed
        Require_File (Here, File_Name as text)
      end repeat
      Require_Command_Line_Tools (Here)
      if Action is "vsix" then
        set Report to Make_Extension (Here, Target, Wanted_Architecture)
      else if Action is "package" then
        set Report to Make_Package (Here, Target, Wanted_Architecture)
      else
        set Report to Make_Build (Here, Target, Wanted_Architecture)
      end if
    end if
    if not Quiet then display dialog Report buttons {"OK"} default button "OK"
    return Report
  on error Error_Text number Error_Number
    if Error_Number is not -128 then error Error_Text number Error_Number
  end try
end run
