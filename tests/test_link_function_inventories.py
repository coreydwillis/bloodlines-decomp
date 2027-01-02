import csv
from pathlib import Path
import tempfile
import unittest

from tools.link_function_inventories import link


def write_inventory(path, rows):
    fields = ["entry", "name", "bodyAddresses", "bodySha256", "thunk", "symbolSource"]
    with path.open("w", newline="", encoding="utf-8") as stream:
        writer = csv.DictWriter(stream, fieldnames=fields)
        writer.writeheader()
        writer.writerows(rows)


class LinkInventoriesTests(unittest.TestCase):
    def test_links_unique_exact_bodies_and_reports_ambiguous_signatures(self):
        one = "1" * 64
        two = "2" * 64
        three = "3" * 64
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            baseline = root / "polish.csv"
            target = root / "czech.csv"
            write_inventory(baseline, [
                {"entry": "00401000", "name": "Alpha", "bodyAddresses": 4,
                 "bodySha256": one, "thunk": "false", "symbolSource": "DEFAULT"},
                {"entry": "00402000", "name": "ThunkA", "bodyAddresses": 2,
                 "bodySha256": two, "thunk": "true", "symbolSource": "DEFAULT"},
                {"entry": "00403000", "name": "ThunkB", "bodyAddresses": 2,
                 "bodySha256": two, "thunk": "true", "symbolSource": "DEFAULT"},
            ])
            write_inventory(target, [
                {"entry": "00501000", "name": "RenamedAlpha", "bodyAddresses": 4,
                 "bodySha256": one, "thunk": "false", "symbolSource": "DEFAULT"},
                {"entry": "00502000", "name": "ThunkC", "bodyAddresses": 2,
                 "bodySha256": two, "thunk": "true", "symbolSource": "DEFAULT"},
                {"entry": "00504000", "name": "OnlyHere", "bodyAddresses": 3,
                 "bodySha256": three, "thunk": "false", "symbolSource": "DEFAULT"},
            ])

            report = link([baseline, target])

        comparison = report["comparisons"][0]
        self.assertEqual(comparison["uniqueExactFunctionLinks"], 1)
        self.assertEqual(comparison["ambiguousSharedSignatures"], 1)
        self.assertEqual(comparison["uniqueLinks"][0]["baseline"]["entry"], "00401000")
        self.assertEqual(comparison["uniqueLinks"][0]["target"]["entry"], "00501000")

    def test_requires_hash_column_and_two_inventories(self):
        with tempfile.TemporaryDirectory() as temp:
            invalid = Path(temp) / "invalid.csv"
            invalid.write_text("entry,name,bodyAddresses\n00401000,Function,4\n", encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "bodySha256"):
                link([invalid, invalid])
            with self.assertRaisesRegex(ValueError, "at least two"):
                link([invalid])


if __name__ == "__main__":
    unittest.main()
