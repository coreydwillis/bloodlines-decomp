# Open-source tools

| Tool | Role |
| --- | --- |
| [Ghidra](https://github.com/NationalSecurityAgency/ghidra) | PE analysis, decompilation, cross-references and scripted annotation. Use private projects for game inputs. |
| [pefile](https://github.com/erocarrera/pefile) | Python PE parsing for richer import, export and version inventories. The initial inspector uses the standard library. |
| [Capstone](https://github.com/capstone-engine/capstone) | Scriptable x86 disassembly for local comparison tools. |
| `tools/compare_targets.py` | Compares local PE fingerprints and section hashes without exporting game code. |
| `tools/link_function_inventories.py` | Links unique exact-byte function matches from separate Ghidra CSV inventories. |
| [x64dbg](https://github.com/x64dbg/x64dbg) | Windows user-mode debugging. Use its x32dbg component for the 32-bit executable. |
| [radare2](https://github.com/radareorg/radare2) | Alternative command-line analysis and scripting. |
| [LLVM](https://github.com/llvm/llvm-project) | Clang, llvm-objdump and related inspection/build tools. Matching may require the original compiler. |
| [reccmp](https://github.com/isledecomp/reccmp) | Function and data comparison for matching decompilation. Evaluate compiler, PDB and format compatibility first. |
| [Wine](https://github.com/wine-mirror/wine) | Compatibility testing on Linux and other supported hosts. Results depend on the host and game build. |
| [CMake](https://github.com/Kitware/CMake) | Portable build and test orchestration for recovered code. |

Start with Ghidra, the included inspector and a synthetic test harness. Add dependencies only when a concrete task needs them. Verify upstream licenses and pin versions before integrating tools into automation.

For platform validation, record the exact OS, Wine/Proton version if used, GPU, executable hash and test procedure. A successful launch alone does not establish full compatibility.
