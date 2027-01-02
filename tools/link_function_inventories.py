"""Link exact function-byte matches between local Ghidra inventories."""
import argparse
import csv
import json
from collections import defaultdict
from pathlib import Path


def read_inventory(path):
    path = Path(path)
    with path.open("r", encoding="utf-8-sig", newline="") as stream:
        reader = csv.DictReader(stream)
        required = {"entry", "name", "bodyAddresses", "bodySha256"}
        missing = required - set(reader.fieldnames or ())
        if missing:
            raise ValueError(f"{path} is missing columns: {', '.join(sorted(missing))}")
        rows = list(reader)
    grouped = defaultdict(list)
    for row in rows:
        digest = row["bodySha256"].strip().lower()
        if len(digest) != 64 or any(c not in "0123456789abcdef" for c in digest):
            continue
        size = int(row["bodyAddresses"])
        grouped[(size, digest)].append({"entry": row["entry"], "name": row["name"]})
    return path, rows, grouped


def link(paths):
    if len(paths) < 2:
        raise ValueError("Provide at least two Ghidra function inventory CSV files")
    inventories = [read_inventory(path) for path in paths]
    targets = []
    for path, rows, grouped in inventories:
        targets.append({
            "inventory": path.name,
            "discoveredFunctions": len(rows),
            "functionsWithReadableBytes": sum(len(group) for group in grouped.values()),
        })

    comparisons = []
    baseline_path, _, baseline = inventories[0]
    for path, _, candidate in inventories[1:]:
        shared = sorted(set(baseline) & set(candidate))
        unique_links = []
        ambiguous = []
        for size, digest in shared:
            left, right = baseline[(size, digest)], candidate[(size, digest)]
            if len(left) == 1 and len(right) == 1:
                unique_links.append({
                    "bodyBytes": size,
                    "bodySha256": digest,
                    "baseline": left[0],
                    "target": right[0],
                })
            else:
                ambiguous.append({
                    "bodyBytes": size,
                    "bodySha256": digest,
                    "baselineEntries": left,
                    "targetEntries": right,
                })
        comparisons.append({
            "baselineInventory": baseline_path.name,
            "targetInventory": path.name,
            "uniqueExactFunctionLinks": len(unique_links),
            "ambiguousSharedSignatures": len(ambiguous),
            "uniqueLinks": unique_links,
            "ambiguousSignatures": ambiguous,
        })
    return {"schemaVersion": 1, "method": "exact raw function-body bytes plus body length",
            "targets": targets, "comparisons": comparisons}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("inventories", type=Path, nargs="+")
    parser.add_argument("--output", type=Path, help="Write a new JSON report")
    args = parser.parse_args()
    try:
        report = json.dumps(link(args.inventories), indent=2) + "\n"
        if args.output:
            with args.output.open("x", encoding="utf-8") as stream:
                stream.write(report)
        else:
            print(report, end="")
    except (OSError, ValueError) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    main()
