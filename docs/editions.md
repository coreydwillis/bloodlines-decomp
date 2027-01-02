# Edition support strategy

Aim to share one recovered core across editions where evidence supports it. A decompilation of one executable alone cannot establish compatibility with every release. Executable builds, data formats, localized text, scripts, audio, installer layouts and patches can differ.

## Current evidence

| Edition | Evidence | Support |
| --- | --- | --- |
| Polish | SHA-256 `d2ce3c0bb2b3efa69852ab0a0d237fd159f999cd24a5b71aa0aad4a5ba6781a6`, x86 PE | Baseline for research. Ghidra 12.2 discovered 7,697 functions. Launcher hooks are gated to this hash. |
| Czech | Czech-labelled UDF image. Root contains a 723 MB `Setup.exe`. | Game executable not extracted. Fingerprint, compiler and runtime compatibility unverified. |
| Russian | SHA-256 `cd8a8bb0fb1e05a64031dd66278e4102177274376b4531c62122d25dba8cde38`, x86 PE. Extracted `DefaultComponent/Bloodline.exe` from the local InstallShield CABs. Ghidra 12.2 discovered 7,697 functions. | Function inventory available for comparison. Runtime compatibility unverified. |
| English-labelled patch | Launcher disc comparison found matching Polish/English-labelled MSI, `DATA1.CAB` and `SETUP.EXE` hashes. | Treat as a Polish-derived installer for source grouping. Installed executable fingerprint is still needed to confirm. |
| Other revisions | No verified inventory yet | Unknown. |

## Workspace comparison

Eight local `Bloodline.exe` copies were found in launcher test/build folders. Every copy has the Polish baseline SHA-256 above. They are test and packaging copies of the same executable build, not independent edition samples. A single Ghidra inventory can be reused for all eight copies because their executable bytes are identical.

The English-labelled BIN/CUE is a raw-sector disc image. The [launcher disc inventory](https://github.com/coreydwillis/Bloodline-Launcher/blob/main/docs/discs.md) reports that its selected MSI and cabinet contents match the Polish ISO. This is strong installer-level evidence of a shared executable payload. Keep the installed executable hash as the deciding fingerprint once a clean English-patched install is available.

The Russian executable was extracted from the local InstallShield CABs with unshield 1.8.0. The Czech image exposes only its setup executable at disc root, so a Czech game executable and fingerprint remain unavailable. The existing Polish extraction routine validates Polish-specific cabinet and executable hashes, so it must not be used to certify or extract another edition. Russian and Czech media and extraction outputs remain local.

## Polish and Russian function links

The Polish baseline and Russian executable each have 7,697 Ghidra-discovered functions. Their private inventories produce 3,128 unique exact-body links and 176 ambiguous shared signatures. The unique links are 40.64% of either inventory. The reviewed named scene subset has 12 exact links among 26 Polish scene functions. These are six `PointerArray::reserve`, three `PointerArray::eraseAt`, and three `PointerArray::slotAtChecked` entries. The 22,656-byte scene loader at Polish `0x0043ED90` has the same length in both builds but a different body hash. The three scene deletion wrappers and `deleteSoundGroup` do not have exact links. Other shared pointer-array helpers remain ambiguous across repeated signatures.

The published [Polish–Russian named scene links](../targets/polish-russian-function-links.csv) contain only the reviewed exact links. Full inventories and raw link reports remain local. Matching bytes provide a candidate correspondence, not proof of shared source, ABI compatibility or equivalent behavior. Differing bytes can still represent related code when addresses or constants affect the body.

## Shared core and edition adapters

1. Obtain each edition from a user-owned copy and inventory installed executables and data separately. Keep files private.
2. Compare PE metadata and section hashes with `tools/compare_targets.py`. Identical sections are useful leads. Different hashes can reflect relocation, compiler changes or actual behavior changes.
3. Recover common functions and document per-build addresses, calling conventions, structure layouts and format differences. Keep edition-specific code behind narrow adapters.
4. Separate text, fonts, encoding, voice and resource lookup from engine logic. Preserve each edition’s original assets and use optional translations only where validated.
5. Run the same synthetic tests and a clean-game behavior matrix per build. Test startup, menus, loading, saves, focus and exit. Confirm content and language selection on each edition.
6. Enable a target only after its fingerprint and required interfaces are verified. Unknown builds remain visible as unverified.

## Local comparison

```sh
python tools/compare_targets.py /private/polish/Bloodline.exe /private/czech/Bloodline.exe
```

The first file is the baseline. Section comparisons are by table index and raw file bytes. They do not prove ABI or gameplay compatibility. No executable contents are exported. Record the source and edition of each input separately.

Use `python tools/identify_target.py /private/Bloodline.exe` to check the reviewed catalog. Add `--require-known` when a script should fail for an unknown build. A catalog match identifies a build and does not establish runtime compatibility. Add records only after reviewing the fingerprint and its provenance.

## Link shared function evidence

Ghidra inventories now include `bodySha256`, the SHA-256 of each function's raw body bytes in address order, along with its body length. After separately importing two verified executable targets, link one-to-one exact byte matches with:

```sh
python tools/link_function_inventories.py local/polish-functions.csv local/czech-functions.csv --output local/polish-czech-links.json
```

Only unique signatures become links. If one signature appears multiple times in either build, the report marks it ambiguous and leaves the mapping unresolved. Exact raw-body matches are conservative evidence. Relocation-dependent bytes can hide equivalent functions, and identical short thunks can occur at many entries. This does not establish source identity, ABI compatibility or behavior equivalence. Keep full inventories and link reports local. The initial Polish inventory contains 7,697 functions. A Russian inventory is now available, while a Czech inventory remains pending an extracted Czech game executable.
