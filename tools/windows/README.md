# Windows PowerShell helpers

These helpers prepare repeatable local analysis for the Polish Bloodline executable recorded in `targets/polish-1000000.json`. The main workflow fingerprints the executable, then uses the pinned Ghidra 12.2 release and a private 64-bit JDK 25 if needed, verifies SHA-256 digests, imports the executable into a local project, runs Ghidra auto-analysis, and exports function metadata. The pinned Ghidra digest is checked into the script and cross-checked against the [upstream release](https://github.com/NationalSecurityAgency/ghidra/releases/tag/Ghidra_12.2_build) and [Scoop Extras manifest](https://github.com/ScoopInstaller/Extras/blob/master/bucket/ghidra.json). Full-function pseudocode export is opt-in. It does not execute or modify the game. All downloads, reports, and Ghidra databases go under ignored `local/`.

## Requirements

- Windows PowerShell 5.1 or PowerShell 7
- Python 3.10 or newer available as `python` or `py`
- Internet access on the first run if Ghidra or JDK 25 is not installed
- A legally obtained game installation. Point to its executable directly.

## Run the basics

From the repository root:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\tools\windows\Start-BloodlineDecomp.ps1 -Executable 'C:\Games\Bloodline\Bloodline.exe'
```

This writes a metadata-only JSON report to `local/`, verifies the known Polish SHA-256, and proceeds into Ghidra auto-analysis. It creates a private project and exports a function CSV with exact raw function-body SHA-256 values. The automatic Ghidra download is pinned to release 12.2 and checked against its recorded SHA-256, so repeated runs use a stable analysis version. First-time tool downloads are about 700 MB combined. Each run gets a timestamped project and output files.

For function-focused runs, the helper disables Ghidra's `Embedded Media` analyzer before auto-analysis. That broad byte-signature scan can treat a false PNG signature in program data as malformed image data and log `Invalid PNG data`. Code, function, call-reference, and decompiler analysis remain enabled. To scan for embedded PNG, GIF, JPEG, WAV, and MIDI data as well, opt in with `-ScanEmbeddedMedia`. That mode can show the Ghidra warning again.

Request a full Ghidra pseudocode export explicitly with `-ExportPseudocode`:

```powershell
.\tools\windows\Start-BloodlineDecomp.ps1 `
  -Executable 'C:\Games\Bloodline\Bloodline.exe' `
  -ExportPseudocode
```

This decompiles every discovered function and can take substantially longer than inventory export. Keep the result private under `local/`.

Compare another edition against the selected baseline:

```powershell
.\tools\windows\Start-BloodlineDecomp.ps1 `
  -Executable 'C:\Games\Bloodline-Polish\Bloodline.exe' `
  -CompareExecutable 'D:\Games\Bloodline-Czech\Bloodline.exe','E:\Games\Bloodline-Russian\Bloodline.exe'
```

The comparison records section metadata and hashes. It does not establish ABI compatibility or prove that different sections have different behavior.

Use an existing Ghidra installation instead of the automatic local download:

```powershell
.\tools\windows\Start-BloodlineDecomp.ps1 `
  -Executable 'C:\Games\Bloodline\Bloodline.exe' `
  -GhidraHome 'C:\Tools\ghidra_12.2_PUBLIC'
```

To only fingerprint the file without running Ghidra, add `-InspectOnly`. Ghidra projects are saved under `local\ghidra-projects`, and CSV exports are saved directly under `local/`. Function discovery can miss functions. When requested, the generated C-like listing is Ghidra pseudocode and must not be counted as recovered source or committed to Git. Use it as private analysis material to guide reviewed, evidence-backed implementations.

After generating inventories for multiple verified executable builds, link unique exact-byte function matches with:

```powershell
python .\tools\link_function_inventories.py `
  .\local\functions-polish.csv `
  .\local\functions-czech.csv `
  --output .\local\polish-czech-links.json
```

The linker leaves repeated byte signatures unresolved instead of guessing between duplicate thunks. Exact matches can miss equivalent functions when code contains build-specific addresses or relocations. See [edition comparison](../../docs/editions.md) for current findings and limitations.

## Track progress

Create a private ledger CSV with columns `entry,status,evidence`. Use addresses exactly as they appear in the Ghidra inventory. Allowed statuses are `matched`, `first-pass`, and `reviewed`. Add a concise evidence reference such as a commit, test name, or comparison log path. Do not put decompiled game code or game data in the ledger.

Example `local\progress-ledger.csv`:

```csv
entry,status,evidence
00401000,reviewed,commit abc123 plus tests/test_example.py
00401040,first-pass,local comparison notes 2027-01-02
```

Generate a progress report:

```powershell
.\tools\windows\Update-BloodlineProgress.ps1 `
  -Inventory '.\local\functions-20270102-120000.csv' `
  -Ledger '.\local\progress-ledger.csv'
```

The report counts matching functions only when the entry is in the inventory and an evidence reference is present. `matched` must mean the reconstructed source compiles to identical function bytes with a documented, compatible compiler and settings. Until that method is established, use `reviewed` for source work that has not byte-matched. This is deliberately separate from Ghidra's decompiler output.

To update the top-level README badges and count table from the same local files, add `-UpdateReadme`:

```powershell
.\tools\windows\Update-BloodlineProgress.ps1 `
  -Inventory '.\local\functions-20270102-120000.csv' `
  -Ledger '.\local\progress-ledger.csv' `
  -UpdateReadme
```

Review the resulting README diff before committing. The inventory and ledger remain local, while the generated counts and percentages are public.

All original executables, Ghidra project data, inventory exports, and progress ledgers stay local and are ignored by Git. Share reviewed source and concise evidence notes only after checking the repository's [evidence policy](../../docs/evidence.md).
