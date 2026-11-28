#!/usr/bin/env python3
"""Check that a block's tests detect deliberately injected RTL bugs.

Reads <ip>/tb/<block>/mutations.txt, builds one mutated copy of the RTL per
entry (under build/mutants/, the real sources are never modified), and runs
the block's regression list against each until a test fails. A mutant is
"killed" when some test fails; a "survivor" means the tests cannot tell the
bug apart from the correct design.

mutations.txt format:
    [ID] one-line description
    file: <path relative to repo root>
    - <exact line to replace, compared with leading/trailing space stripped>
    + <replacement line>

Each "-" line must match exactly one line of the file. An entry may have
several -/+ pairs.

Usage: run_mutations.py <block> [ID ...]
"""

import os
import re
import shutil
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def make_var(block, var):
    out = subprocess.run(["make", "-s", f"print-{var}", f"BLOCK={block}"],
                         cwd=ROOT, capture_output=True, text=True, check=True)
    return out.stdout.strip()


def parse_mutations(path):
    mutants, cur = [], None
    with open(path) as f:
        for n, raw in enumerate(f, 1):
            line = raw.rstrip("\n")
            if not line.strip() or line.lstrip().startswith("#"):
                continue
            m = re.match(r"\[(\S+)\]\s*(.*)", line)
            if m:
                cur = {"id": m.group(1), "desc": m.group(2), "file": None, "edits": []}
                mutants.append(cur)
            elif line.startswith("file:"):
                cur["file"] = line[5:].strip()
            elif line.startswith("- "):
                cur["edits"].append([line[2:].strip(), None])
            elif line.startswith("+ "):
                cur["edits"][-1][1] = line[2:]
            else:
                sys.exit(f"{path}:{n}: cannot parse: {line}")
    return mutants


def apply(mutant, out_path):
    with open(os.path.join(ROOT, mutant["file"])) as f:
        lines = f.readlines()
    for find, repl in mutant["edits"]:
        hits = [i for i, l in enumerate(lines) if l.strip() == find]
        if len(hits) != 1:
            return f"'{find}' matches {len(hits)} lines"
        i = hits[0]
        indent = lines[i][:len(lines[i]) - len(lines[i].lstrip())]
        lines[i] = indent + repl.strip() + "\n"
    with open(out_path, "w") as f:
        f.writelines(lines)
    return None


def read_list(path):
    runs = []
    with open(path) as f:
        for raw in f:
            tok = raw.split("#")[0].split()
            if not tok:
                continue
            run = {"test": tok[0], "cfg": "default", "seed": "1", "plusargs": []}
            for t in tok[1:]:
                if t.startswith("CFG="):
                    run["cfg"] = t[4:]
                elif t.startswith("SEED=") or t.startswith("SEEDS="):
                    run["seed"] = t.split("=", 1)[1].split(",")[0]
                elif t.startswith("+"):
                    run["plusargs"].append(t)
            runs.append(run)
    return runs


def main(argv):
    if len(argv) < 2:
        print(__doc__.strip(), file=sys.stderr)
        return 1
    block, only = argv[1], set(argv[2:])
    block_mk = make_var(block, "BLOCK_MK")
    tb_dir = os.path.dirname(block_mk)
    ip_dir = os.path.dirname(os.path.dirname(tb_dir))
    mut_file = os.path.join(ROOT, tb_dir, "mutations.txt")
    list_file = os.path.join(ROOT, ip_dir, "regressions", f"{block}.list")
    rtl = make_var(block, "BLOCK_RTL").split()
    mutants = [m for m in parse_mutations(mut_file) if not only or m["id"] in only]
    runs = read_list(list_file)
    print(f"{block}: {len(mutants)} mutant(s), up to {len(runs)} run(s) each "
          f"from {os.path.relpath(list_file, ROOT)}\n")

    results = []
    for m in mutants:
        mdir = os.path.join("build", "mutants", block, m["id"])
        shutil.rmtree(os.path.join(ROOT, mdir), ignore_errors=True)
        os.makedirs(os.path.join(ROOT, mdir))
        mpath = os.path.join(mdir, os.path.basename(m["file"]))
        err = apply(m, os.path.join(ROOT, mpath))
        label = f"[{m['id']}] {m['desc']}"
        if err:
            results.append((m, "INVALID", err))
            print(f"{label}\n    INVALID: {err}")
            continue
        mrtl = " ".join(mpath if r == m["file"] else r for r in rtl)
        common = [f"BLOCK={block}", f"BUILD_ROOT={mdir}", f"BLOCK_RTL={mrtl}"]

        status, detail, t0 = "SURVIVED", "", time.time()
        built = set()
        for run in runs:
            if run["cfg"] not in built:
                b = subprocess.run(["make", "build", f"CFG={run['cfg']}"] + common,
                                   cwd=ROOT, capture_output=True, text=True)
                if b.returncode != 0:
                    status, detail = "INVALID", f"build failed (CFG={run['cfg']})"
                    break
                built.add(run["cfg"])
            r = subprocess.run(["make", "run", f"TEST={run['test']}", f"CFG={run['cfg']}",
                                f"SEED={run['seed']}", f"PLUSARGS={' '.join(run['plusargs'])}"]
                               + common, cwd=ROOT, capture_output=True, text=True)
            log = r.stdout + r.stderr
            if r.returncode != 0 or "\nTEST PASSED" not in log:
                first = next((l for l in log.splitlines()
                              if re.search(r"\] (ERROR|FATAL) |%Error|Assertion failed", l)), "")
                status = "KILLED"
                detail = f"by {run['test']} CFG={run['cfg']}: {first.strip()[:150]}"
                break
        results.append((m, status, detail))
        print(f"{label}\n    {status} ({time.time() - t0:.0f}s) {detail}")

    killed = sum(1 for _, s, _ in results if s == "KILLED")
    survived = [m["id"] for m, s, _ in results if s == "SURVIVED"]
    invalid = [m["id"] for m, s, _ in results if s == "INVALID"]
    print(f"\nKilled {killed}/{len(results)}"
          + (f"; survived: {', '.join(survived)}" if survived else "")
          + (f"; invalid: {', '.join(invalid)}" if invalid else ""))
    return 0 if not survived and not invalid else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
