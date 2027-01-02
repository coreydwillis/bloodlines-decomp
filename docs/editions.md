# Edition support strategy

Aim to share one recovered core across editions where evidence supports it. A decompilation of one executable alone cannot establish compatibility with every release. Executable builds, data formats, localized text, scripts, audio, installer layouts and patches can differ.

## Current evidence

| Edition | Evidence | Support |
| --- | --- | --- |
| Polish | SHA-256 `d2ce3c0bb2b3efa69852ab0a0d237fd159f999cd24a5b71aa0aad4a5ba6781a6`, x86 PE | Baseline for research. Ghidra 12.2 discovered 7,697 functions. Launcher hooks are gated to this hash. |
| Czech | SHA-256 `5120c615375023dfc1638919de26ed242196192e2612ece56262c3b761deb09d`, x86 PE. Extracted `app/Bloodline.exe` from the Inno Setup 4.0.9 package. Ghidra 12.2 discovered 7,616 functions. | Function inventory available for comparison. Runtime compatibility unverified. |
| Russian | SHA-256 `cd8a8bb0fb1e05a64031dd66278e4102177274376b4531c62122d25dba8cde38`, x86 PE. Extracted `DefaultComponent/Bloodline.exe` from the local InstallShield CABs. Ghidra 12.2 discovered 7,697 functions. | Function inventory available for comparison. Runtime compatibility unverified. |
| English-labelled patch | Launcher disc comparison found matching Polish/English-labelled MSI, `DATA1.CAB` and `SETUP.EXE` hashes. | Treat as a Polish-derived installer for source grouping. Installed executable fingerprint is still needed to confirm. |
| Other revisions | No verified inventory yet | Unknown. |

## Workspace comparison

Eight local `Bloodline.exe` copies were found in launcher test/build folders. Every copy has the Polish baseline SHA-256 above. They are test and packaging copies of the same executable build, not independent edition samples. A single Ghidra inventory can be reused for all eight copies because their executable bytes are identical.

The English-labelled BIN/CUE is a raw-sector disc image. The [launcher disc inventory](https://github.com/coreydwillis/Bloodline-Launcher/blob/main/docs/discs.md) reports that its selected MSI and cabinet contents match the Polish ISO. This is strong installer-level evidence of a shared executable payload. Keep the installed executable hash as the deciding fingerprint once a clean English-patched install is available.

The Russian executable was extracted from local InstallShield CABs with unshield 1.8.0. The Czech executable was extracted from its local Inno Setup package with innoextract 1.9. Neither installer was run. The existing Polish extraction routine validates Polish-specific cabinet and executable hashes, so it must not be used to certify or extract another edition. Edition media and extraction outputs remain local.

## Cross-edition function links

The Polish inventory has 7,697 functions, Russian has 7,697, and Czech has 7,616. All three pairs have distinct executable hashes and differ in their `.text`, `.rdata`, `.data`, and `.rsrc` raw sections. Pairwise unique exact-body counts are 3,128 for Polish–Russian, 2,240 for Polish–Czech, and 2,241 for Russian–Czech. Each pair also has 176 ambiguous shared signatures. These counts are conservative byte links, not measures of source recovery or compatibility.

Among 26 named Polish scene functions, 12 have unique exact-body links in Russian. These are six `PointerArray::reserve`, three `PointerArray::eraseAt`, and three `PointerArray::slotAtChecked` entries. Six have exact links in Czech, comprising the three `eraseAt` and three `slotAtChecked` entries. None of the named reserve functions link exactly into Czech. The three scene deletion wrappers and `deleteSoundGroup` have no exact links in either other build. The Polish scene loader at `0x0043ED90` is 22,656 bytes in both Polish and Russian but its Russian body hash differs.

The Polish `TEscene` constructor at `0x005B29E0` and destructor at `0x005B35B4` initialize and clean up the same 19 members in reverse order. Neither has a unique exact-body link in the Russian or Czech inventory, so cross-build identity is unresolved.

The reviewed named exact links are published in the [Polish–Russian table](../targets/polish-russian-function-links.csv) and the [Polish–Czech table](../targets/polish-czech-function-links.csv). Full inventories and raw link reports remain local. Matching bytes provide candidate correspondences, not proof of shared source, ABI compatibility or equivalent behavior. Differing bytes can still represent related code when addresses or constants affect the body.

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

Only unique signatures become links. If one signature appears multiple times in either build, the report marks it ambiguous and leaves the mapping unresolved. Exact raw-body matches are conservative evidence. Relocation-dependent bytes can hide equivalent functions, and identical short thunks can occur at many entries. This does not establish source identity, ABI compatibility or behavior equivalence. Keep full inventories and link reports local. The Polish and Russian inventories contain 7,697 discovered functions each. The Czech inventory contains 7,616.
