"""Print code coverage for one design file from a Verilator coverage.dat file.

Verilator also counts the UVM library. This script keeps only the design, and
adds up the four copies of it (one per SPI mode).

Usage: python3 scripts/design_coverage.py coverage.dat design_fixed.sv
"""
import collections
import re
import sys

data_file, design = sys.argv[1:3]
hits = collections.Counter()
for line in open(data_file, errors="replace"):
    match = re.match(r"C '(.*)' (\d+)\s*$", line)
    if not match:
        continue
    # Each point is a list of key/value pairs split by control characters
    point = dict(p.split("\x02", 1) for p in match[1].split("\x01") if "\x02" in p)
    if point.get("f", "").endswith(design):
        kind = point["page"].split("/")[0][2:]  # "v_line/..." becomes "line"
        hits[(kind, int(point["l"]), point.get("n"), point.get("o"), point.get("S"))] += int(match[2])

for kind in sorted({key[0] for key in hits}):
    counts = [n for key, n in hits.items() if key[0] == kind]
    covered = sum(n > 0 for n in counts)
    print(f"{kind:7} {covered}/{len(counts)} = {100 * covered / len(counts):.1f}%")
for key, n in sorted(hits.items()):
    if n == 0:
        print(f"not covered: line {key[1]}, {key[0]} {key[3]}")
