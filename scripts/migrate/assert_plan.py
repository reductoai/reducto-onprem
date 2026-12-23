#!/usr/bin/env python3
"""
Fails when a saved migration plan would delete, replace or create something unexpected.

Reads the JSON of a saved plan (`terraform show -json migration.tfplan`) made
after the legacy state was moved into an onprem-infra root, and checks the
PRD's migration criteria:

- no resource is deleted or replaced
- every create matches a line in the --allow-creates file (a documented new
  feature); with no file, any create fails
- the plan didn't error and has no deferred changes

Updates, moves, imports and `removed` forgets don't fail the check. They're
listed so the reviewer can confirm each one. Only addresses and action names
are printed, never attribute values: plan JSON holds secrets in plain text.

Usage:
  terraform show -json migration.tfplan > plan.json
  assert_plan.py plan.json --allow-creates tests/migration/expected-creates/gcp.txt
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path


def read_patterns(path: Path | None) -> list[str]:
    """One address per line; `*` matches anything and `#` starts a comment."""
    if path is None:
        return []
    patterns = []
    for line in path.read_text().splitlines():
        line = line.split("#", 1)[0].strip()
        if line:
            patterns.append(line)
    return patterns


def matches(pattern: str, address: str) -> bool:
    """Literal match except `*`, so `x[0]` and `x["a"]` need no escaping."""
    regex = ".*".join(re.escape(part) for part in pattern.split("*"))
    return re.fullmatch(regex, address) is not None


def classify(change: dict) -> str:
    actions = change["change"]["actions"]
    if "delete" in actions and "create" in actions:
        return "replace"
    if actions in (["no-op"], ["read"]):
        return "no-op"
    return actions[0]  # create, update, delete, forget


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("plan", type=Path, help="output of `terraform show -json <saved plan>`")
    parser.add_argument(
        "--allow-creates",
        type=Path,
        metavar="FILE",
        help="addresses that may be created, one per line (`*` is a wildcard)",
    )
    args = parser.parse_args(argv)

    plan = json.loads(args.plan.read_text())
    patterns = read_patterns(args.allow_creates)
    used: set[str] = set()
    groups: dict[str, list[str]] = {}
    moved: list[str] = []
    imported: list[str] = []
    errors: list[str] = []

    if plan.get("errored"):
        errors.append("the plan errored")
    if plan.get("complete") is False:
        errors.append("the plan has deferred changes; it isn't complete")

    for change in plan.get("resource_changes", []):
        address = change["address"]
        kind = classify(change)
        groups.setdefault(kind, []).append(address)
        if change.get("previous_address"):
            moved.append(f"{change['previous_address']} -> {address}")
        if change["change"].get("importing"):
            imported.append(address)
        if kind in ("delete", "replace"):
            errors.append(f"{kind}: {address}")
        elif kind == "create":
            match = next((p for p in patterns if matches(p, address)), None)
            if match is None:
                errors.append(f"create not in the allow list: {address}")
            else:
                used.add(match)

    counts = ", ".join(
        f"{len(groups.get(k, []))} {k}"
        for k in ("create", "update", "delete", "replace", "forget", "no-op")
    )
    print(f"{args.plan}: {counts}, {len(moved)} moved, {len(imported)} imported")
    for title, items in (
        ("Moved", moved),
        ("Imported", imported),
        ("Forgotten (removed blocks)", groups.get("forget", [])),
        ("Updated in place (review each)", groups.get("update", [])),
        ("Created", groups.get("create", [])),
    ):
        if items:
            print(f"\n{title}:")
            for item in items:
                print(f"  {item}")

    unused = [p for p in patterns if p not in used]
    if unused:
        print("\nAllowed creates that this plan doesn't make:")
        for pattern in unused:
            print(f"  {pattern}")

    if errors:
        print("\nFAIL")
        for error in errors:
            print(f"  - {error}")
        return 1
    print("\nPASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
