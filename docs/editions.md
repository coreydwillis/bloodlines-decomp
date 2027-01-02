# Edition support strategy

Aim to share one recovered core across editions where evidence supports it. A decompilation of one executable alone cannot establish compatibility with every release. Executable builds, data formats, localized text, scripts, audio, installer layouts and patches can differ.

## Current evidence

| Edition | Evidence | Support |
| --- | --- | --- |
| Polish | Inspected executable SHA-256 in `targets/polish-1000000.json`, x86 PE | Baseline for research. Launcher hooks are gated to this hash. Source recovery is not yet complete. |
| Czech | Local disc inventory identifies a Czech-labelled ISO | Executable fingerprint and runtime compatibility unverified. |
| Russian | Local inventory identifies a two-disc MDF/MDS set | Executable fingerprint and runtime compatibility unverified. |
| English-labelled patch | Selected MSI, CAB and setup files matched the Polish disc | Likely based on the Polish installer. Installed executable and changed data require comparison. |
| Other revisions | No verified inventory yet | Unknown. |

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
