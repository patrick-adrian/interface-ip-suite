#!/usr/bin/env python3
"""Report SVA cover-property hits from Verilator coverage files.

Builds with COV=1 (verilator --coverage-user) record every `cover property`
in coverage.dat. This script sums hits per cover over all given files and
flags covers that were never hit.

Usage: sva_cover_report.py <coverage.dat> [more files...]
"""

import re
import sys
from collections import OrderedDict

ENTRY = re.compile(r"C '([^']*)' (\d+)")
FIELD = re.compile(r"\x01(\w+)\x02([^\x01]*)")


def main(argv):
    if len(argv) < 2:
        print(__doc__.strip(), file=sys.stderr)
        return 1
    hits = OrderedDict()
    for path in argv[1:]:
        with open(path, encoding="latin-1") as f:
            for m in ENTRY.finditer(f.read()):
                fields = dict(FIELD.findall(m.group(1)))
                if not fields.get("page", "").startswith("v_user"):
                    continue
                name = fields.get("h", fields.get("o", "?"))
                hits[name] = hits.get(name, 0) + int(m.group(2))
    holes = [n for n, h in hits.items() if h == 0]
    print(f"SVA cover properties over {len(argv) - 1} run(s): "
          f"{len(hits) - len(holes)}/{len(hits)} hit")
    width = max((len(n) for n in hits), default=0)
    for name, h in hits.items():
        print(f"  {name:<{width}}  {h:>8}" + ("   <-- NEVER HIT" if h == 0 else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
