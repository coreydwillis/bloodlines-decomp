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

A first-pass C candidate for the size helper is in [`src/candidates/pointer_array_size.c`](../src/candidates/pointer_array_size.c), with synthetic tests in [`tests/pointer_array_size_test.c`](../tests/pointer_array_size_test.c). Its 32-bit address view preserves the target's `+4`, `+8`, and `+0xC` member positions on a 64-bit host. The tests cover null begin, empty storage, a four-element range, and the target's integer division behavior. This candidate is based on the Polish assembly and is not recovered or byte-matched source.

The same candidate module now includes `PointerArray::begin` at `0x004020D0`. It returns the 32-bit value at the array object's `+4` field. Synthetic unit cases cover zero and representative nonzero pointer values. A controlled emulator comparison against the verified 17-byte target body matched four inputs, including `0xFFFFFFFF`. The candidate and this helper's ABI are behaviorally checked for those inputs, with no claim of source recovery or byte matching.

The original helper was also run in a local x86 emulator using only the 52-byte function body at `0x004020F0` from the verified Polish executable. Its function-body SHA-256 is `434781cedadcb8487b763c718460e12da53ea9715e868f3eeb37f95be2171822`, matching the target inventory. With synthetic object and stack memory, target results matched the candidate formula for null begin (`0`), an empty range (`0`), a 16-byte range (`4`), and a 17-byte range (`4`, confirming integer truncation). The local harness and emulator dependency stay under ignored `local/`; no game startup or live game state was involved. This is behavioral validation for these cases, not proof of compiler-level or byte-for-byte equivalence.

The light and particle lists use parallel helper families. Their count, begin, and unchecked-entry functions each have the same exact body hashes as the corresponding object-list helper. The checked-slot helpers are separate bodies, each calling its own out-of-range failure path. This supports sharing the pointer-array behavior and type hypothesis across the three scene collections while keeping their per-list failure handling distinct.

The scene loader at `0x0043ED90` calls list-growth helpers with `this + 0xA8`, `this + 0xB8`, and `this + 0x120` for objects, lights, and particles. Assembly in those growth helpers reads the list subobject's begin pointer at `+4`, end pointer at `+8`, and allocation-end pointer at `+0xC`. The matching size helpers compute the live element count from end minus begin. The growth helpers compare requested count with allocated capacity, allocate and copy storage when needed, then update those three pointers. This confirms a three-pointer storage layout for these three lists. Ownership and element semantics remain separate questions.

| Entry VA | Candidate | Body bytes | Observed behavior |
| --- | --- | ---: | --- |
| `0x004453A0` | `PointerArray::capacity` | 52 | Returns zero when begin is null, otherwise `(allocationEnd - begin) / 4`. The same body hash appears at `0x004453E0` and `0x00445530`. |
| `0x00444720` | `PointerArray::reserve` | 172 | Called with the object list at scene `+0xA8`; grows storage when requested count exceeds capacity. |
| `0x004447D0` | `PointerArray::reserve` | 172 | Called with the light list at scene `+0xB8`; same control flow with type-specific allocation/copy helpers. |
| `0x00444960` | `PointerArray::reserve` | 172 | Called with the particle list at scene `+0x120`; same control flow with type-specific allocation/copy helpers. |

Further loader cross-references tie the scene's `+0x140` list to `deleteSoundGroup` at `0x004017CB`. Its count and element helpers use that subobject, while the scene loader calls its capacity-growth helper at the same offset. The loader also grows array-like subobjects at `+0xC8` and `+0x3F8`. Their data roles are not yet identified, so they remain unnamed layout observations.

| Entry VA | Candidate | Body bytes | Observed behavior |
| --- | --- | ---: | --- |
| `0x00444880` | `PointerArray::reserve` | 172 | Scene loader grows an array-like subobject at `+0xC8`; element type is unknown. |
| `0x00444A10` | `PointerArray::reserve` | 172 | Scene loader grows the sound-group list at `+0x140`. |
| `0x00444F60` | `PointerArray::reserve` | 172 | Scene loader grows an array-like subobject at `+0x3F8`; element type is unknown. |

The three category-specific erase helpers also share a clear behavior. Each copies the 4-byte entries after the removed slot one position toward the front, destroys the final slot, and decreases the end pointer by four bytes. Their body hashes differ because each uses category-specific assignment and destruction helpers. This is a candidate ordered-array erase, with ownership semantics still unresolved.

The post-delete loops write two globals before updating each later entry. `0x006D1B50` receives `0` for object deletion, `1` for light deletion, and `3` for particle deletion. `0x006D1B54` receives the current later-entry index. Those values flow through the shared update path at `0x00403EE0`, which reads the indexed entry and invokes `0x004085F0`. The writes and flow are directly visible in assembly. The semantic names and meaning outside this path remain unknown. `0x004085C0` is a bounds-checked accessor that returns the address of the selected 4-byte entry, or null for an invalid index. The lower-level update routine has multiple pointer-like inputs and allocation/reference-counting behavior, so its exact data model remains unresolved.

Expanding the same xref investigation shows that nine deletion entries share the post-delete update path. Each calls `0x00403EE0` while walking the remaining list and writes the category value and shifted-entry index shown below. `deleteSoundGroup` at `0x004017CB` is a separate deletion entry using scene `+0x140`. Its body updates sound references and removes the entry, with no write to these globals or call to `0x00403EE0` observed:

| Entry VA | Error-string operation | Scene offset passed to list helpers | Category value |
| --- | --- | ---: | ---: |
| `0x00401000` | `deleteObject` | `+0xA8` | 0 |
| `0x0040118C` | `deleteLight` | `+0xB8` | 1 |
| `0x0040138E` | `deleteParticle` | `+0x120` | 3 |
| `0x0040151A` | `deleteLocalFog` | `+0x130` | 6 |
| `0x00401619` | `deleteSound` | `+0x150` | 7 |
| `0x004018F2` | `deleteGroup` | `+0x308` | 4 |
| `0x00401A70` | `deleteStartPoint` | `+0x170` | 12 |
| `0x00401BC1` | `deleteSector` | `+0x2D4` | 11 |
| `0x00401DB2` | `deletePortal` | `+0x2E4` | 8 |

The operation labels come from embedded error strings. The offsets and values come from call-site assembly. Category values are sparse, and the table covers only the entries investigated so far. This strengthens the hypothesis that the globals form a shared update descriptor, though their names and all consumers remain undetermined.

## Scene constructor and teardown

The high-confidence `TEscene` constructor at `0x005B29E0` references the literal `TEscene() -> Logged user: "%s"` string and invokes subobject constructors for 19 members. Their offsets are `+0x30`, `+0x5C`, `+0x6C`, `+0x7C`, `+0xA8`, `+0xB8`, `+0xC8`, `+0x120`, `+0x130`, `+0x140`, `+0x150`, `+0x160`, `+0x170`, `+0x180`, `+0x2D4`, `+0x2E4`, `+0x308`, `+0x3F8`, and `+0x40C`.

The high-confidence `TEscene` destructor at `0x005B35B4` invokes cleanup for the same 19 offsets in exact reverse order. The scalar-deleting wrapper at `0x00417370` calls this destructor and conditionally frees the object when the low bit of its deletion flag is set. This constructor/destructor symmetry confirms initialization and cleanup call sites for the observed member offsets. It does not establish every member's element type or ownership semantics.

The constructor and destructor call-site pairs are listed below to make the next tracing pass reproducible. The helper addresses are call targets in the Polish build. The four list classifications are backed by the loader and deletion call sites described above. For the remaining members, the pair establishes only that the constructor initializes a subobject and the destructor calls a corresponding cleanup helper.

| Scene offset | Constructor helper | Destructor helper | Current classification |
| ---: | --- | --- | --- |
| `+0x30` | `0x005B3D20` | `0x005B3D60` | 28-byte record array; per-record cleanup ends at an empty stub |
| `+0x5C` | `0x005B3DD0` | `0x005B3E10` | 8-byte record array; per-record cleanup ends at an empty stub |
| `+0x6C` | `0x005B3DD0` | `0x005B3E10` | 8-byte record array; per-record cleanup ends at an empty stub |
| `+0x7C` | `0x005B3E70` | `0x005B3EB0` | 20-byte record array; per-record nested cleanup updates a control byte and can release storage |
| `+0xA8` | `0x005B3970` | `0x005B3990` | Object pointer array; scene-level deletion walk is separate from array cleanup |
| `+0xB8` | `0x005B39B0` | `0x005B39D0` | Light pointer array, storage/element ownership unresolved |
| `+0xC8` | `0x005B39F0` | `0x005B3A10` | Four-byte array-like storage; element meaning unresolved |
| `+0x120` | `0x005B3A30` | `0x005B3A50` | Particle pointer array, storage/element ownership unresolved |
| `+0x130` | `0x005B3A70` | `0x005B3A90` | Unresolved subobject |
| `+0x140` | `0x005B3AB0` | `0x005B3AD0` | Sound-group pointer array; subobject cleanup does not destroy slot values |
| `+0x150` | `0x005B3AF0` | `0x005B3B10` | Unresolved subobject |
| `+0x160` | `0x005B3B30` | `0x005B3B50` | Unresolved subobject |
| `+0x170` | `0x005B3B70` | `0x005B3B90` | Unresolved subobject |
| `+0x180` | `0x00567B10` | `0x00567B60` | Constructor builds a nested subobject at member-relative `+0xAC`; destructor helper has no cleanup calls |
| `+0x2D4` | `0x005B3BB0` | `0x005B3BD0` | Four-byte array storage; per-entry cleanup stub is empty |
| `+0x2E4` | `0x005B3BF0` | `0x005B3C10` | Four-byte array storage; per-entry cleanup stub is empty |
| `+0x308` | `0x005B3C30` | `0x005B3C50` | Four-byte array storage; per-entry cleanup stub is empty |
| `+0x3F8` | `0x005B3C70` | `0x005B3C90` | Four-byte array-like storage; element meaning unresolved |
| `+0x40C` | `0x005B3CB0` | `0x005B3CD0` | Four-byte array storage; per-entry cleanup stub is empty |

The helper pairs are not all unique by body. For example, the constructor reuses `0x005B3DD0` and the destructor reuses `0x005B3E10` for both `+0x5C` and `+0x6C`. The `+0x140` pointer-array classification is supported by `deleteSoundGroup` and loader growth evidence. Its element lifetime still needs separate analysis.

The inner cleanup calls for the four pointer arrays at `+0xA8`, `+0xB8`, `+0x120`, and `+0x140` clarify the distinction between array storage and the pointed-to values. Each subobject destructor walks the live slots and passes each slot address to a category-specific `destroy` wrapper. The wrappers call leaf functions at `0x004057B0`, `0x004057C0`, `0x004057D0`, or `0x004057F0`, respectively. Each leaf function contains only a prologue and return. The destructor then passes the array's begin pointer through a category-specific wrapper to `0x0065FD60`, and resets the three storage fields to zero. This establishes no per-slot destruction in these four subobject cleanup paths and a separate buffer-release call path. It does not establish whether the pointed-to values are owned elsewhere or reference-counted through other operations. For `+0xA8`, the scene destructor also has the earlier reverse walk through `0x0044AF00` that calls the `deleteObject` path for qualifying entries. That separate path must be traced before describing object ownership. No corresponding scene-level light or particle deletion walk has been established yet.

The array-like subobjects at `+0xC8` and `+0x3F8` also use begin, end, and allocation-end fields, iterate live entries at four-byte strides, and pass their backing pointer to `0x0065FD60` through category-specific wrappers before zeroing the three fields. Their per-entry cleanup paths end at `0x004098A0` and `0x0043ED80`, each a five-byte prologue-and-return function. This supports an array-storage classification with no per-entry cleanup in these destructor paths. The element meanings remain unknown.

The subobjects at `+0x130`, `+0x150`, `+0x160`, and `+0x170` have the same three-pointer storage layout. Their destructor helpers compute capacity as `(allocationEnd - begin) / 4`, walk the live entries in four-byte steps, call category-specific cleanup wrappers, send the backing pointer to `0x0065FD60`, and zero the three fields. The per-entry wrapper leaves at `0x004057E0`, `0x00405800`, `0x00467060`, and `0x00405810` are all five-byte prologue-and-return functions. This confirms array storage with no per-entry destruction in those member cleanup paths. The existing delete-function evidence identifies roles for `+0x130`, `+0x150`, and `+0x170`; the role of `+0x160` and all element semantics remain unresolved.

The same pattern appears at `+0x2D4`, `+0x2E4`, `+0x308`, and `+0x40C`. Each helper divides capacity by four, walks four-byte live entries, routes them to a per-entry wrapper ending at an empty five-byte leaf, passes the backing pointer through a category-specific wrapper to `0x0065FD60`, and clears begin, end, and allocation-end. Existing delete-function evidence identifies roles for `+0x2D4`, `+0x2E4`, and `+0x308`; the role of `+0x40C` remains unresolved. This describes storage teardown only and does not establish what the entries represent or their lifetime elsewhere.

Three earlier members also use begin, end, and allocation-end fields, with distinct record strides. The destructor at `+0x30` divides capacity by `0x1C` and walks live records by `0x1C`; its per-record path ends at the empty leaf `0x0041B7F0`. The shared destructor for `+0x5C` and `+0x6C` uses an 8-byte stride and reaches the empty leaf `0x0041B980`. Their element meanings remain unresolved. The `+0x7C` destructor uses a 20-byte stride and walks records through `0x0041A550`, `0x0041BAC0`, `0x00417490`, and `0x00402C30`. The final helper calls `0x00403160` with flag `1`. That routine checks a field at `+4`, reads a byte at one byte before its stored pointer, decrements values other than `0` and `0xFF`, and routes the `0` or `0xFF` cases to `0x0065FD60` with the preceding address. This is a byte-based reference or allocation-control path inside each record. The byte's exact meaning and the record type remain unresolved.

The constructor for the member at `+0x180` calls `0x004E67E0` with `this + 0xAC`, then writes scalar values at member-relative offsets `+0`, `+4`, `+8`, `+0xA0`, and `+0xA8`. Its destructor helper at `0x00567B60` only establishes a stack frame and returns. This records the observed initialization and teardown shape without assigning a type to the nested subobject or the scalar fields.

The cleanup chain includes `0x0044C870`, which calls `0x0044AF00` with the same `this` pointer. `0x0044AF00` walks the object list at `this + 0xA8` in reverse and calls the named `TEscene::deleteObject` wrapper for qualifying entries. The constructor and destructor have no unique exact-body links in the available Russian or Czech inventories, so their cross-build identities remain unresolved. Function hashes and evidence notes are in [the Polish target notes](../targets/polish-function-notes.csv).

Within `deleteObject`, the selected pointer is read from the `+0xA8` slot. If it is non-null, the function loads the object's first vtable entry and calls it with the pointer as `this` and deletion flag `1`, then removes the list slot. The scene-wide walk at `0x0044AF00` reaches this path only when the per-entry checks at `+0x324` and `+0x325` pass. This is direct evidence of a conditional deleting-destructor call for object-list entries. The exact meaning of those two flags and whether every scene object is covered remain unresolved.

## Evidence still needed

- Corroborate the constructor and destructor candidates against other executable editions. Trace ownership and element types for each scene subobject. The Polish build has matched constructor/destructor call sequences, while object, light, particle, and sound-group storage has pointer-array evidence.
- Trace callers and callees of `0x00403EE0` and `0x004085F0` to determine the data represented by the globals at `0x006D1B50` and `0x006D1B54`. Nine investigated deletion entries use this shared path. The separate `deleteSoundGroup` entry at `+0x140` does not appear to use it.
- Confirm which object pointers are owned, borrowed, or reference-counted before reconstructing destruction behavior or the erase helper.
- Compare nearby constructors and add synthetic tests for invalid indices, final-entry deletion, and deletion from the middle of each category.
- Keep these names as analysis labels until the evidence is corroborated by xrefs, data layout, and runtime observations.

## Next implementation gate

The size helper has a first-pass candidate, synthetic tests, and a four-case controlled comparison with the original target. Other accessors, deletion helpers, and notification paths still need their own narrow interfaces and tests. Byte matching remains blocked on identifying a compatible compiler and settings.
