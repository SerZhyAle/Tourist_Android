#!/usr/bin/env python3
"""Capture the closest committed destination snapshots without changing either source tree."""

import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import subprocess
import sys


def git(repo, *args):
    return subprocess.check_output(["git", "-C", str(repo), *args])


def main():
    root = Path(__file__).resolve().parents[2]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, default=root)
    parser.add_argument("--ledger", type=Path, default=root / "docs/port-ledger.jsonl")
    parser.add_argument("--output", type=Path, default=root / "docs/port-history-baseline.jsonl")
    args = parser.parse_args()
    if args.output.exists():
        raise ValueError(f"{args.output} already exists; preserve the historical baseline")
    rows = [json.loads(line) for line in args.ledger.read_text(encoding="utf-8").splitlines() if line.strip()]
    commits = git(args.repo, "log", "--reverse", "--format=%H%x09%as").decode().splitlines()
    snapshots = []
    for item in commits:
        commit, date = item.split("\t")
        tree = {}
        for entry in git(args.repo, "ls-tree", "-rz", "--full-tree", commit).split(b"\0"):
            if entry:
                meta, name = entry.split(b"\t", 1)
                mode, kind, oid = meta.split(b" ")
                if kind == b"blob":
                    tree[name.decode("utf-8")] = oid.decode("ascii")
        old_rows = {}
        if "docs/port-ledger.jsonl" in tree:
            data = git(args.repo, "show", f"{commit}:docs/port-ledger.jsonl").decode("utf-8-sig")
            old_rows = {r["destination"]: r for r in (json.loads(x) for x in data.splitlines() if x.strip())}
        snapshots.append((commit, date, tree, old_rows))

    selected = []
    missing = []
    for row in rows:
        dest = row["destination"]
        anchor = row.get("carriedOn", row["portedOn"])
        candidates = [(c, d, t[dest], old.get(dest)) for c, d, t, old in snapshots if dest in t]
        if not candidates:
            missing.append(dest)
            continue
        def matches(item):
            _, date, _, old = item
            return bool(old and date == anchor and old.get("source") == row["source"]
                        and old.get("sourceSha256") == row["sourceSha256"]
                        and old.get("carriedOn", old.get("portedOn")) == anchor)
        exact_day = [item for item in candidates if matches(item)]
        before = [item for item in candidates if item[1] <= anchor]
        chosen = exact_day[0] if exact_day else (before[-1] if before else candidates[0])
        selected.append((row, anchor, chosen, bool(exact_day)))

    oids = sorted({item[2][2] for item in selected})
    payload = "".join(f"{oid}\n" for oid in oids).encode("ascii")
    batch = subprocess.run(["git", "-C", str(args.repo), "cat-file", "--batch"], input=payload,
                           stdout=subprocess.PIPE, check=True).stdout
    stream = io.BytesIO(batch)
    hashes = {}
    for expected in oids:
        header = stream.readline().decode("ascii").strip().split()
        if len(header) != 3 or header[0] != expected or header[1] != "blob":
            raise ValueError(f"unexpected git object response: {header}")
        data = stream.read(int(header[2]))
        if stream.read(1) != b"\n":
            raise ValueError(f"truncated git object: {expected}")
        hashes[expected] = hashlib.sha256(data).hexdigest()

    output = []
    for row, anchor, (commit, date, oid, _), same_day in selected:
        output.append({"source": row["source"], "sourceSha256": row["sourceSha256"],
                       "destination": row["destination"], "anchorOn": anchor, "commit": commit,
                       "snapshotOn": date, "destinationSha256": hashes[oid],
                       "sameDayLedgerMatch": same_day})
    args.output.parent.mkdir(parents=True, exist_ok=True)
    staging = args.output.with_name(args.output.name + ".writetmp")
    try:
        with staging.open("x", encoding="utf-8", newline="\n") as file:
            for row in output:
                file.write(json.dumps(row, ensure_ascii=False, separators=(",", ":")) + "\n")
        if args.output.exists():
            raise ValueError(f"{args.output} appeared during the run; not replacing it")
        os.replace(staging, args.output)
    finally:
        if staging.exists():
            staging.unlink()
    print(f"history-baseline: {len(output)} snapshots, {sum(r['sameDayLedgerMatch'] for r in output)} same-day matches, {len(missing)} without history")
    for dest in missing:
        print(f"  NO HISTORY {dest}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError, json.JSONDecodeError) as exc:
        print(f"history-baseline: {exc}", file=sys.stderr)
        sys.exit(2)
