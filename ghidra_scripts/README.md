# Local Ghidra scripts

`ExportFunctionInventory.java` writes a local function inventory with raw body hashes. `ExportCallContext.java` writes assembly, function xrefs, and data xrefs for selected addresses. These reports can contain information derived from a locally supplied executable, so write them under the ignored `local/` directory and review them before publishing.

Run `ExportCallContext.java` from an existing Ghidra project using `analyzeHeadless` with `-noanalysis` and the `-postScript` option. Pass the output path first, followed by one or more addresses in the program's default address space. For example:

```powershell
analyzeHeadless.bat .\local\ghidra-projects Bloodline-Project `
  -process Bloodline.exe -noanalysis `
  -scriptPath .\ghidra_scripts `
  -postScript ExportCallContext.java .\local\scene-context.txt `
  00401000 0040118c 0040138e 00403ee0 004085c0 004085f0
```

The output path must not already exist. Use a new filename for each export. Addresses and conclusions remain specific to the executable analyzed unless cross-edition evidence supports a broader claim.
