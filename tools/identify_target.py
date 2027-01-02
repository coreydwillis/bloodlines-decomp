"""Identify a local executable against the reviewed target catalog."""
import argparse
import json
from pathlib import Path
import re

if __package__:
    from .inspect_pe import inspect
else:
    from inspect_pe import inspect

CATALOG = Path(__file__).resolve().parents[1] / "targets"


def load_catalog(folder):
    entries = {}
    ids = set()
    for path in sorted(Path(folder).glob("*.json")):
        entry = json.loads(path.read_text(encoding="utf-8"))
        if not isinstance(entry, dict):
            raise ValueError(f"Invalid target record: {path.name} must contain a JSON object")
        target_id, digest = entry.get("id"), entry.get("sha256")
        if (not isinstance(target_id, str) or not target_id or target_id in ids or
                not isinstance(digest, str) or not re.fullmatch(r"[0-9a-f]{64}", digest) or digest in entries):
            raise ValueError(f"Invalid or duplicate target record: {path.name}")
        if entry.get("machine") not in ("x86", "x64", "arm64"):
            raise ValueError(f"Invalid machine in target record: {path.name}")
        entries[digest] = entry
        ids.add(target_id)
    if not entries:
        raise ValueError("The target catalog is empty")
    return entries


def identify(path, catalog=CATALOG):
    entries = load_catalog(catalog)
    report = inspect(path)
    target = entries.get(report["sha256"])
    if target and target["machine"] != report["machine"]:
        raise ValueError("Catalog machine does not match the executable")
    return {"schemaVersion": 1, "status": "known" if target else "unknown",
            "targetId": target["id"] if target else None,
            "sha256": report["sha256"], "machine": report["machine"]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("executable", type=Path)
    parser.add_argument("--require-known", action="store_true")
    args = parser.parse_args()
    try:
        result = identify(args.executable)
    except (OSError, ValueError) as exc:
        parser.error(str(exc))
    print(json.dumps(result, indent=2))
    return 1 if args.require_known and result["status"] == "unknown" else 0


if __name__ == "__main__":
    raise SystemExit(main())
