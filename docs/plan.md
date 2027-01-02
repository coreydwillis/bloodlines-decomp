# Recovery plan

## 1. Establish the baseline

Inventory legally obtained Polish, Czech and Russian executables and relevant modules. Record SHA-256, PE machine, image base, sections and version metadata where available. The Polish executable fingerprint is known from launcher research. Verify every other build independently. Keep inputs outside Git.

Capture a clean Windows baseline for startup, menu, loading, save and reload, focus changes and exit. Record environment, exact build and reproducible observations. Distinguish the original game from Sui hooks and optional text changes.

## 2. Identify the toolchain and boundaries

Inspect PE headers, imports, debug directory and compiler signatures. Treat compiler version and engine architecture as hypotheses until corroborated. Import the executable into a private Ghidra project. Annotate entry points, library code and module boundaries. Cross-reference Sui’s credited hooks as leads.

Inventory data formats and runtime dependencies. Prioritize non-gameplay infrastructure such as configuration, file paths, timing, window lifecycle and resource loading. Document offsets as build-specific until verified across editions.

## 3. Recover small modules

Start with pure utility functions and configuration parsing. Record original addresses, inputs, outputs, calling conventions, structure layouts and evidence. Review decompiler output against assembly and controlled observations. Write minimal source and synthetic unit tests.

If a compatible compiler can be established, trial function-level comparison with reccmp or a narrowly scoped comparator. Otherwise use behavioral equivalence tests and explicitly mark the work non-matching. Never count generated pseudocode as reviewed source.

## 4. Build a runnable boundary

Replace one verified subsystem at a time using the existing launcher or an isolated test harness. Compare behavior with the clean original. Preserve the original executable as the baseline and keep changes reversible. Measure regressions in loading, display, input, saves and audio.

## 5. Evaluate portability

Map platform dependencies and third-party middleware. Compare Wine/Proton testing, source-level ports and static recompilation. Prototype one host backend only after a viable route is measured. Native Linux and macOS are research goals. Windows x64 and ARM support require their own tests.

## 6. Integrate and maintain

Expose stable lifecycle and settings interfaces to the launcher. Keep original behavior as the default. Gate optional enhancements behind explicit settings and regression tests. Publish only evidence-backed coverage and platform results. Review redistribution rights before distributing any recovered material.

## First milestones

- Inventory the known Polish executable locally and confirm its fingerprint.
- Establish a private Ghidra analysis and a documented compiler hypothesis.
- Recover and test one small configuration or path-handling function.
- Document a reproducible comparison method and limitations.

## Current working slice

Start at the three scene-deletion entries recorded in [initial function notes](initial-function-notes.md). Their embedded error strings give strong candidate names, and the object variant calls four small helpers that behave like pointer-array accessors. This family is narrow enough to investigate without claiming that Ghidra pseudocode is source.

1. Use the mapped `TEscene` constructor at `0x005B29E0` and destructor at `0x005B35B4` to trace each subobject initializer and cleanup helper. Their 19 member-call offsets match in reverse order. The loader confirms object, light, and particle lists at `+0xA8`, `+0xB8`, and `+0x120`, plus the sound-group list at `+0x140`. It also grows array-like storage at `+0xC8` and `+0x3F8`, whose element types remain unknown. The confirmed list storage has begin, end, and allocation-end pointers at list offsets `+4`, `+8`, and `+0xC`, with reserve helpers that grow and copy when needed.
2. Follow the shared post-delete update path used by nine investigated deletion entries. Their recorded sparse category writes range from `0` through `12` at `0x006D1B50`, followed by a shifted-entry index at `0x006D1B54` before calling `0x00403EE0`. The separate `deleteSoundGroup` entry at `+0x140` does not show this shared update path in its current assembly evidence. Resolve the helper's data flow and all consumers before assigning semantic names to these globals.
3. Trace per-member construction, destruction, allocation, and ownership. Keep pointer ownership and element lifetime uncommitted until cross-references or runtime evidence confirm them.
4. Runtime-check the first-pass `PointerArray::size` candidate against the original, then choose the next leaf helper with simple inputs and outputs. Keep synthetic tests scoped to observed behavior.
5. Identify the compiler and flags before attempting byte matching. Keep behavioral reconstruction, first-pass pseudocode and exact matching as separate progress counts.

The new findings are name and behavior hypotheses tied to the Polish target hash and function-body hashes. The offsets and global writes above are assembly-confirmed for this executable. None is counted as reviewed source or a byte match yet.
