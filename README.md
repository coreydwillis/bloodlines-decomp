# Bloodline-Decomp

[![Function inventory](https://img.shields.io/badge/Function%20inventory-7%2C697%20discovered-informational)](#status)
[![Reviewed source](https://img.shields.io/badge/Reviewed%20source-0.00%25-red)](https://github.com/coreydwillis/Bloodline-Decomp/issues/9)
[![Byte-matched functions](https://img.shields.io/badge/Byte--matched%20functions-0.00%25-red)](https://github.com/coreydwillis/Bloodline-Decomp/issues/9)

Current work is tracked in [TEscene member ownership and helper validation](https://github.com/coreydwillis/Bloodline-Decomp/issues/16). [Scene initialization and cleanup mapping](https://github.com/coreydwillis/Bloodline-Decomp/issues/7), [cross-edition verification](https://github.com/coreydwillis/Bloodline-Decomp/issues/8), and [reproducible progress counts](https://github.com/coreydwillis/Bloodline-Decomp/issues/9) are complete.

Source recovery research for **Bloodline (2004/2005)**, the Windows game by Zima Software. This project is unrelated to Vampire: The Masquerade – Bloodlines.

The goal is to understand the original engine, recover and validate useful source where feasible, and eventually evaluate native builds for modern systems. The [Bloodline Launcher](https://github.com/coreydwillis/Bloodline-Launcher) remains the practical compatibility path today.

## Status

The project starts with an executable inventory tool, a verified Polish fingerprint, and a staged [recovery plan](docs/plan.md). No game engine source has been recovered here. Compiler identity, subsystem boundaries and native portability remain to be established.

### Decompilation progress

| Measure | Progress |
| --- | ---: |
| Reviewed, source-backed functions | 0 / 7,697 (0.00%) |
| Functions discovered by Ghidra 12.2 | 7,697 |
| Evidence-backed byte-matched functions | 0 / 7,697 (0.00%) |
| Matching code bytes | Not measured |

**Current matching progress: 0.00% of Ghidra-discovered functions.** This is a provisional denominator from Ghidra 12.2 auto-analysis of the recorded Polish executable. Function discovery may be incomplete, and no compatible compiler or byte-matching method is established. Ghidra pseudocode and automatically named functions do not count as recovered source. Report matching functions and matching bytes separately, following the function-and-byte view used by the [Psychonauts decompilation](https://github.com/DrDecki/psychonauts-decomp).

## Start

Use Python 3.10 or newer with your own legally obtained game installation. Optional PowerShell helpers are in [tools/windows](tools/windows/README.md).

```sh
python tools/inspect_pe.py /path/to/Bloodline.exe
python -m unittest discover -s tests -v
```

The inspector reads the file without executing it. Add `--output local/report.json` to save a new report. Create the local directory first. Reports contain metadata and hashes only.

See [tools](docs/tools.md), [architecture](docs/architecture.md), [edition comparison](docs/editions.md), [initial function notes](docs/initial-function-notes.md) and [evidence policy](docs/evidence.md). Do not commit game executables, assets, extracted code, raw decompiler output or proprietary toolchains.
