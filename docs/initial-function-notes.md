# Initial function investigation

These are address/name hypotheses from the verified Polish executable, not recovered source. Each row is tied to the exact Ghidra function-body hash in [`targets/polish-function-notes.csv`](../targets/polish-function-notes.csv). The raw pseudocode and executable remain local.

## Scene deletion family

| Entry VA | Candidate | Body bytes | Confidence |
| --- | --- | ---: | --- |
| `0x00401000` | `TEscene::deleteObject` | 396 | High |
| `0x0040118c` | `TEscene::deleteLight` | 514 | High |
| `0x0040138e` | `TEscene::deleteParticle` | 396 | High |

Each function's invalid-index branch refers to a distinct embedded message naming the matching `TEscene` operation and reporting an attempt to delete a missing object, light, or particle system. The Ghidra signatures use `__thiscall` for these entries. This supports the candidate names and address linkage without proving parameter types or class layout.

The pseudocode shows repeated structure across the three functions. Each checks an index against a category-specific count, fetches category-specific records, clears or destroys associated state, and iterates later entries to notify or update them. The light variant has additional cleanup. These similarities make the family a useful first slice for mapping scene storage and its update path.

Direct call-site assembly confirms the embedded array-subobject addresses relative to the scene `this` pointer. `deleteObject` passes `this + 0xA8` to the object-list helpers, `deleteLight` passes `this + 0xB8`, and `deleteParticle` passes `this + 0x120`. These are confirmed offsets in this executable. They describe the starts of the observed array-like subobjects, not a complete scene class layout.

Four helpers used by the object variant are now mapped behaviorally:

| Entry VA | Candidate | Observed behavior |
| --- | --- | --- |
| `0x004020f0` | `PointerArray::size` | Reads begin and end pointers at offsets `+4` and `+8`, returning `(end - begin) / 4` or zero for a null begin pointer. |
| `0x004020d0` | `PointerArray::begin` | Returns the pointer at offset `+4`. |
| `0x004020b0` | `PointerArray::atUnchecked` | Loads a 4-byte entry from `begin + index * 4`. |
| `0x00402130` | `PointerArray::slotAtChecked` | Checks the index against the count and returns the address of the 4-byte entry slot. |

This is evidence for a pointer-array-like member layout used by the object list. It does not identify the owning class's complete layout or the lifetime rules for pointed-to objects. The hashes and evidence references are in the same target notes CSV.

The light and particle lists use parallel helper families. Their count, begin, and unchecked-entry functions each have the same exact body hashes as the corresponding object-list helper. The checked-slot helpers are separate bodies, each calling its own out-of-range failure path. This supports sharing the pointer-array behavior and type hypothesis across the three scene collections while keeping their per-list failure handling distinct.

The three category-specific erase helpers also share a clear behavior. Each copies the 4-byte entries after the removed slot one position toward the front, destroys the final slot, and decreases the end pointer by four bytes. Their body hashes differ because each uses category-specific assignment and destruction helpers. This is a candidate ordered-array erase, with ownership semantics still unresolved.

The post-delete loops write two globals before updating each later entry. `0x006D1B50` receives `0` for object deletion, `1` for light deletion, and `3` for particle deletion. `0x006D1B54` receives the current later-entry index. Those values flow through the shared update path at `0x00403EE0`, which reads the indexed entry and invokes `0x004085F0`. The writes and flow are directly visible in assembly. The semantic names and meaning outside this path remain unknown. `0x004085C0` is a bounds-checked accessor that returns the address of the selected 4-byte entry, or null for an invalid index. The lower-level update routine has multiple pointer-like inputs and allocation/reference-counting behavior, so its exact data model remains unresolved.

## Evidence still needed

- Inspect constructors and other methods that initialize or access the scene subobjects at `+0xA8`, `+0xB8`, and `+0x120`, then corroborate these offsets across another executable edition.
- Trace callers and callees of `0x00403EE0` and `0x004085F0` to determine the data represented by the globals at `0x006D1B50` and `0x006D1B54`.
- Confirm which object pointers are owned, borrowed, or reference-counted before reconstructing destruction behavior or the erase helper.
- Compare nearby constructors and add synthetic tests for invalid indices, final-entry deletion, and deletion from the middle of each category.
- Keep these names as analysis labels until the evidence is corroborated by xrefs, data layout, and runtime observations.

## Next implementation gate

Do not move these functions into recovered source yet. First map the small accessor and notification helpers they call. Once a leaf helper has clear inputs and outputs, write a minimal implementation with synthetic tests. Byte matching remains blocked on identifying a compatible compiler and settings.
