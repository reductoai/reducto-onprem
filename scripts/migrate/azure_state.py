#!/usr/bin/env python3
"""State and KEDA checks for scripts/migrate/azure.sh.

  backend-holds CURRENT SPLIT --root DIR --allow-creates FILE [--extra ADDRESS ...]
      Prints what a root's backend holds, compared with the split this run
      would push:
        empty      no resources: push the split
        split      exactly the split: an earlier run stopped after the push
        migrating  the split's lineage, and only addresses a migration can
                   leave there (the split's, migrations.tf's targets, the
                   allowed creates, --extra): an earlier run stopped after an
                   apply, so carry on from the plans
        other      anything else: stop

  keda-objects OBJECTS_JSON --release NAME --namespace NAMESPACE
      Reads `kubectl get scaledobjects.keda.sh,scaledjobs.keda.sh -A -o json`
      and prints one line per object: "<owner> <kind> <namespace> <name>
      <deleting|live> <finalizers>", where owner is "reducto" for objects the
      Reducto Helm release made and "other" for the rest.

  platform-lineage LEGACY_LINEAGE
      Prints the lineage the platform split gets, derived from the legacy
      state's, so a later run recognizes the state an earlier run pushed.
"""

import argparse
import json
import re
import sys
import uuid
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from assert_plan import matches, read_patterns  # noqa: E402  same allow-list rules as the plan check


def managed_addresses(state):
    out = set()
    for r in state.get("resources", []):
        if r.get("mode") != "managed":
            continue
        base = (r["module"] + "." if r.get("module") else "") + f'{r["type"]}.{r["name"]}'
        for inst in r.get("instances", []):
            key = inst.get("index_key")
            out.add(base if key is None else f"{base}[{json.dumps(key)}]")
    return out


def moved_targets(root):
    """The `to` address of every moved block in the root's migrations.tf."""
    path = Path(root) / "migrations.tf"
    if not path.exists():
        return set()
    return set(re.findall(r"^\s*to\s*=\s*(\S+)", path.read_text(), re.M))


def is_known(address, known):
    """An exact address, or an instance of a known resource (a moved block's
    `to` names the resource, so `x` covers `x[0]`)."""
    return address in known or address.split("[", 1)[0] in known


def backend_holds(current, split, root, creates, extra=()):
    if not current.get("resources"):
        return "empty"
    if current["resources"] == split.get("resources"):
        return "split"
    if not current.get("lineage") or current.get("lineage") != split.get("lineage"):
        return "other"
    known = managed_addresses(split) | moved_targets(root) | set(extra)
    for address in managed_addresses(current):
        if not is_known(address, known) and not any(matches(p, address) for p in creates):
            return "other"
    return "migrating"


def platform_lineage(legacy_lineage):
    return str(uuid.uuid5(uuid.NAMESPACE_URL, f"reducto-migrate-azure/platform/{legacy_lineage}"))


def keda_objects(objects, release, namespace):
    lines = []
    for item in objects.get("items", []):
        meta = item.get("metadata", {})
        notes = meta.get("annotations") or {}
        ours = (
            meta.get("namespace") == namespace
            and notes.get("meta.helm.sh/release-name") == release
            and notes.get("meta.helm.sh/release-namespace") == namespace
        )
        lines.append(" ".join([
            "reducto" if ours else "other",
            item.get("kind", "?"),
            meta.get("namespace", "?"),
            meta.get("name", "?"),
            "deleting" if meta.get("deletionTimestamp") else "live",
            ",".join(meta.get("finalizers") or []) or "-",
        ]))
    return lines


def main(argv=None):
    p = argparse.ArgumentParser()
    sub = p.add_subparsers(dest="cmd", required=True)
    b = sub.add_parser("backend-holds")
    b.add_argument("current")
    b.add_argument("split")
    b.add_argument("--root", required=True)
    b.add_argument("--allow-creates", required=True)
    b.add_argument("--extra", action="append", default=[])
    k = sub.add_parser("keda-objects")
    k.add_argument("objects")
    k.add_argument("--release", required=True)
    k.add_argument("--namespace", required=True)
    l = sub.add_parser("platform-lineage")
    l.add_argument("legacy_lineage")
    a = p.parse_args(argv)

    if a.cmd == "backend-holds":
        raw = Path(a.current).read_text().strip()
        current = json.loads(raw) if raw else {}
        split = json.loads(Path(a.split).read_text())
        print(backend_holds(current, split, a.root, read_patterns(Path(a.allow_creates)), a.extra))
    elif a.cmd == "keda-objects":
        raw = Path(a.objects).read_text().strip()
        for line in keda_objects(json.loads(raw) if raw else {}, a.release, a.namespace):
            print(line)
    else:
        print(platform_lineage(a.legacy_lineage))
    return 0


if __name__ == "__main__":
    sys.exit(main())
