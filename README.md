# Bloodline-Decomp

Source recovery research for **Bloodline (2004/2005)**, the Windows game by Zima Software. This project is unrelated to Vampire: The Masquerade – Bloodlines.

The goal is to understand the original engine, recover and validate useful source where feasible, and eventually evaluate native builds for modern systems. The [Bloodline Launcher](https://github.com/coreydwillis/Bloodline-Launcher) remains the practical compatibility path today.

## Status

The project starts with an executable inventory tool, a verified Polish fingerprint, and a staged [recovery plan](docs/plan.md). No game engine source has been recovered here. Compiler identity, subsystem boundaries and native portability remain to be established.

## Start

Use Python 3.10 or newer with your own legally obtained game installation.

```sh
python tools/inspect_pe.py /path/to/Bloodline.exe
python -m unittest discover -s tests -v
```

The inspector reads the file without executing it. Add `--output local/report.json` to save a new report. Create the local directory first. Reports contain metadata and hashes only.

See [tools](docs/tools.md), [architecture](docs/architecture.md), [edition strategy](docs/editions.md) and [evidence policy](docs/evidence.md). Do not commit game executables, assets, extracted code, raw decompiler output or proprietary toolchains.
