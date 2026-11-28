#!/usr/bin/env python3
"""Merge functional-coverage CSV files written by the testbenches.

Each file has rows "group,point,bin,hits" (see common/tb/ip_coverage.svh).
Hits are summed per (group, point, bin) over all files; a bin present in any
file counts as declared. Prints per-point coverage and lists the bins that no
run hit.

Usage: merge_coverage.py <func_cov.csv> [more files...]
"""

import csv
import sys
from collections import OrderedDict


def merge(paths):
    hits = OrderedDict()  # group -> point -> bin -> hits
    for path in paths:
        with open(path, newline="") as f:
            for row in csv.DictReader(f):
                points = hits.setdefault(row["group"], OrderedDict())
                bins = points.setdefault(row["point"], OrderedDict())
                bins[row["bin"]] = bins.get(row["bin"], 0) + int(row["hits"])
    return hits


def main(argv):
    if len(argv) < 2:
        print(__doc__.strip(), file=sys.stderr)
        return 1
    hits = merge(argv[1:])
    print(f"Merged functional coverage over {len(argv) - 1} run(s)")
    for group, points in hits.items():
        pcts = []
        lines = []
        for point, bins in points.items():
            n_hit = sum(1 for h in bins.values() if h > 0)
            pct = 100.0 * n_hit / len(bins) if bins else 100.0
            pcts.append(pct)
            lines.append(f"  {point:<34} {pct:6.2f}%  ({n_hit}/{len(bins)} bins)")
            lines += [f"      {b:<40} HOLE" for b, h in bins.items() if h == 0]
        group_pct = sum(pcts) / len(pcts) if pcts else 100.0
        print(f"Merged {group}: {group_pct:.2f}%")
        print("\n".join(lines))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
