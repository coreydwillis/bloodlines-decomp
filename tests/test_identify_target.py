import hashlib
import json
from pathlib import Path
import tempfile
import unittest

from tools.identify_target import identify, load_catalog
from test_inspect_pe import fixture


class IdentifyTests(unittest.TestCase):
    def test_known_and_unknown(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            catalog = root / "targets"
            catalog.mkdir()
            data = fixture()
            exe = root / "sample.exe"
            exe.write_bytes(data)
            digest = hashlib.sha256(data).hexdigest()
            (catalog / "sample.json").write_text(json.dumps({
                "id": "sample", "sha256": digest, "machine": "x86"}), encoding="utf-8")
            self.assertEqual(identify(exe, catalog)["targetId"], "sample")
            data[-1] ^= 1
            exe.write_bytes(data)
            self.assertEqual(identify(exe, catalog)["status"], "unknown")

    def test_duplicate_records_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            entry = {"id": "sample", "sha256": "a" * 64, "machine": "x86"}
            for name in ("a.json", "b.json"):
                (root / name).write_text(json.dumps(entry), encoding="utf-8")
            with self.assertRaises(ValueError):
                load_catalog(root)

    def test_non_object_records_rejected(self):
        for value in ([], None, "sample", 7):
            with self.subTest(value=value), tempfile.TemporaryDirectory() as tmp:
                root = Path(tmp)
                (root / "invalid.json").write_text(json.dumps(value), encoding="utf-8")
                with self.assertRaisesRegex(ValueError, "must contain a JSON object"):
                    load_catalog(root)
