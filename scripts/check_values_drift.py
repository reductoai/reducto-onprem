#!/usr/bin/env python3
"""
Fails if values files contain keys the upstream chart doesn't know about.

Helm silently ignores unknown values keys, so a rename or removal in the
upstream chart leaves our overrides dead without any visible error. This
script walks the upstream chart's default values.yaml and each of our
override files, and fails if any of our key paths have no corresponding
path in the chart defaults.

Usage: check_values_drift.py <chart_values.yaml> <our_file1> [<our_file2> ...]

Freeform maps (chart defaults of {} or explicit empty dicts for user-provided
fields like env, podAnnotations, annotations) are treated as opaque: any
child under them is considered valid. Same for lists.
"""

from __future__ import annotations

import sys
from pathlib import Path

import yaml


def key_in_chart(path: list[str], chart: object) -> tuple[bool, str]:
    """Walk `path` against `chart`. Return (ok, reason)."""
    node = chart
    for i, part in enumerate(path):
        if isinstance(node, dict):
            if not node:
                # empty dict in upstream = user-provided freeform map
                return True, ""
            if part not in node:
                return False, (
                    f"key not in chart defaults: {'.'.join(path[: i + 1])}"
                )
            node = node[part]
        elif isinstance(node, list):
            # lists in chart are opaque — anything goes under them
            return True, ""
        else:
            # scalar / null in upstream but we have sub-keys — probably a drift
            return False, (
                f"chart defaults has scalar at {'.'.join(path[:i])}, "
                f"but our file drills into {'.'.join(path)}"
            )
    return True, ""


def walk_paths(data: object, prefix: list[str] | None = None):
    """Yield every leaf-or-branch path in `data`."""
    prefix = prefix or []
    if isinstance(data, dict):
        if not data:
            yield prefix
            return
        for k, v in data.items():
            yield from walk_paths(v, [*prefix, str(k)])
    else:
        yield prefix


# Paths we intentionally don't want to spend drift-check time on: fields
# terraform injects that may not appear in the chart defaults verbatim.
EXEMPT_PREFIXES: tuple[tuple[str, ...], ...] = (
    ("ingress", "host"),
    ("ingress", "annotations"),  # overlays add nginx annotations; opaque
    ("env",),                    # freeform user env
    ("envFrom",),
    ("http", "podLabels"),
    ("http", "podAnnotations"),
    ("http", "nodeSelector"),
    ("http", "service", "annotations"),
    ("worker", "podLabels"),
    ("worker", "podAnnotations"),
    ("worker", "nodeSelector"),
    # Optional fixed-replica key is documented but commented out in chart
    # defaults, so PyYAML cannot observe it during the drift check.
    ("worker", "replicaCount"),
    ("gpuOcr", "podLabels"),
    ("gpuOcr", "podAnnotations"),
    ("gpuOcr", "nodeSelector"),
    ("serviceAccount", "annotations"),
)


def is_exempt(path: list[str]) -> bool:
    for exempt in EXEMPT_PREFIXES:
        if tuple(path[: len(exempt)]) == exempt:
            return True
    return False


def check_file(values_file: Path, chart: object) -> list[str]:
    with values_file.open() as f:
        data = yaml.safe_load(f) or {}

    errors: list[str] = []
    for path in walk_paths(data):
        if not path or is_exempt(path):
            continue
        ok, reason = key_in_chart(path, chart)
        if not ok:
            errors.append(f"{values_file}: {reason}")
    return errors


def main() -> int:
    if len(sys.argv) < 3:
        print(__doc__, file=sys.stderr)
        return 2

    chart_path = Path(sys.argv[1])
    our_paths = [Path(p) for p in sys.argv[2:]]

    with chart_path.open() as f:
        chart = yaml.safe_load(f) or {}

    all_errors: list[str] = []
    for p in our_paths:
        if not p.is_file():
            continue
        all_errors.extend(check_file(p, chart))

    if all_errors:
        print("values-schema drift detected:", file=sys.stderr)
        for e in all_errors:
            print(f"  - {e}", file=sys.stderr)
        print(
            "\nIf a key was intentionally added, bump the chart version in "
            "helm/reducto-values/CHART_VERSION or add it to EXEMPT_PREFIXES in "
            "scripts/check_values_drift.py.",
            file=sys.stderr,
        )
        return 1

    print("values-schema drift check: OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
