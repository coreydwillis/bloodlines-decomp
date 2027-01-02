# Private Ghidra workflow

1. Run [the PowerShell workflow](../tools/windows/README.md) against your executable. It verifies the hash, prepares official Ghidra and JDK 25 under ignored `local/tools/` as needed, creates a private project, and runs headless auto-analysis.
2. The post-script exports a function inventory CSV with raw function-body SHA-256 fingerprints and Ghidra pseudocode under `local/`. Fingerprints support conservative exact-byte linking across builds. Pseudocode is analysis output, not recovered source. Both are excluded from Git.
3. Inspect the entry point, imports and cross-references. Mark inferred names as hypotheses until verified.
4. Select a small function, record its calling convention and evidence, and write a minimal implementation and synthetic tests. Compare against the original in an isolated local experiment.

## Initial local result

The recorded Polish executable (`d2ce3c0bb2b3efa69852ab0a0d237fd159f999cd24a5b71aa0aad4a5ba6781a6`) was imported and analyzed with Ghidra 12.2 on 2027-01-01. Default auto-analysis discovered 7,697 functions. The script exported function metadata and pseudocode locally. This count is provisional because Ghidra discovery can miss functions. No function has been reconstructed and byte-matched, and the compatible compiler has not been established.

Keep analysis databases and exports outside Git. Re-run the workflow when Ghidra options or target builds change, and record those changes before comparing counts.
