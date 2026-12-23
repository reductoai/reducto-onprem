"""Tests for azure_state.py. Run: python3 -m unittest discover -s scripts/migrate -p 'test_*.py'"""

import json
import tempfile
import textwrap
import unittest
from pathlib import Path

import azure_state


def state(lineage, *addresses):
    resources = []
    for address in addresses:
        mod, rest = None, address
        if address.startswith("module."):
            parts = address.split(".")
            mod, rest = ".".join(parts[:2]), ".".join(parts[2:])
        base, _, key = rest.partition("[")
        rtype, name = base.split(".", 1)
        inst = {"attributes": {}}
        if key:
            inst["index_key"] = json.loads(key.rstrip("]"))
        r = {"mode": "managed", "type": rtype, "name": name, "instances": [inst]}
        if mod:
            r["module"] = mod
        resources.append(r)
    return {"lineage": lineage, "resources": resources}


class BackendHolds(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.root = Path(self.dir.name)
        (self.root / "migrations.tf").write_text(textwrap.dedent("""
            moved {
              from = azurerm_private_dns_zone.onprem
              to   = azurerm_private_dns_zone.reducto
            }
            moved {
              from = azurerm_postgresql_flexible_server_configuration.pgbouncer_enabled
              to   = azurerm_postgresql_flexible_server_configuration.pgbouncer
            }
            moved {
              from = helm_release.reducto
              to   = module.reducto.helm_release.reducto
            }
        """))
        self.creates = ["azurerm_management_lock.postgres[0]", "module.addon_keda.helm_release.keda[0]"]
        self.split = state(
            "L1",
            "azurerm_kubernetes_cluster.main",
            "azurerm_private_dns_zone.onprem",
            "azurerm_postgresql_flexible_server_configuration.pgbouncer_enabled[0]",
            "helm_release.reducto",
        )

    def tearDown(self):
        self.dir.cleanup()

    def holds(self, current, extra=()):
        return azure_state.backend_holds(current, self.split, self.root, self.creates, extra)

    def test_empty(self):
        self.assertEqual(self.holds({}), "empty")
        self.assertEqual(self.holds({"lineage": "L1", "resources": []}), "empty")

    def test_exact_split(self):
        self.assertEqual(self.holds(json.loads(json.dumps(self.split))), "split")

    def test_after_an_apply(self):
        current = state(
            "L1",
            "azurerm_kubernetes_cluster.main",
            "azurerm_private_dns_zone.reducto",
            # a moved block's `to` covers the counted instance
            "azurerm_postgresql_flexible_server_configuration.pgbouncer[0]",
            "module.reducto.helm_release.reducto",
            "azurerm_management_lock.postgres[0]",
            "module.addon_keda.helm_release.keda[0]",
            "module.reducto.kubectl_manifest.namespace",
        )
        self.assertEqual(self.holds(current, ["module.reducto.kubectl_manifest.namespace"]), "migrating")

    def test_partly_moved(self):
        current = state("L1", "azurerm_kubernetes_cluster.main", "azurerm_private_dns_zone.reducto")
        self.assertEqual(self.holds(current), "migrating")

    def test_another_lineage(self):
        current = state("L2", "azurerm_kubernetes_cluster.main", "azurerm_private_dns_zone.reducto")
        self.assertEqual(self.holds(current), "other")

    def test_no_lineage(self):
        current = state(None, "azurerm_kubernetes_cluster.main")
        self.assertEqual(self.holds(current), "other")

    def test_stray_address(self):
        current = state("L1", "azurerm_kubernetes_cluster.main", "azurerm_storage_account.unrelated")
        self.assertEqual(self.holds(current), "other")

    def test_unlisted_create(self):
        current = state("L1", "azurerm_kubernetes_cluster.main", "azurerm_management_lock.other[0]")
        self.assertEqual(self.holds(current), "other")

    def test_extra_only_when_passed(self):
        current = state("L1", "azurerm_kubernetes_cluster.main", "module.reducto.kubectl_manifest.namespace")
        self.assertEqual(self.holds(current), "other")
        self.assertEqual(self.holds(current, ["module.reducto.kubectl_manifest.namespace"]), "migrating")


class PlatformLineage(unittest.TestCase):
    def test_stable_and_distinct(self):
        a = azure_state.platform_lineage("2dd2ca67-6b89-6575-802d-28e024b4d093")
        self.assertEqual(a, azure_state.platform_lineage("2dd2ca67-6b89-6575-802d-28e024b4d093"))
        self.assertNotEqual(a, azure_state.platform_lineage("39dceec5-46dc-fea3-291a-08ed825449af"))
        self.assertNotEqual(a, "2dd2ca67-6b89-6575-802d-28e024b4d093")


class KedaObjects(unittest.TestCase):
    @staticmethod
    def obj(kind, namespace, name, release=None, release_ns=None, deleting=False, finalizers=None):
        meta = {"namespace": namespace, "name": name}
        if release:
            meta["annotations"] = {
                "meta.helm.sh/release-name": release,
                "meta.helm.sh/release-namespace": release_ns or namespace,
            }
        if deleting:
            meta["deletionTimestamp"] = "2026-12-16T03:33:34Z"
        if finalizers:
            meta["finalizers"] = finalizers
        return {"kind": kind, "metadata": meta}

    def test_classifies(self):
        items = [
            self.obj("ScaledObject", "reducto", "reducto-reducto-worker-scaler", "reducto",
                     deleting=True, finalizers=["finalizer.keda.sh"]),
            self.obj("ScaledObject", "shop", "api", "shop"),
            self.obj("ScaledJob", "reducto", "batch"),  # no Helm owner
            self.obj("ScaledObject", "reducto", "x", "reducto", release_ns="other"),
        ]
        lines = azure_state.keda_objects({"items": items}, "reducto", "reducto")
        self.assertEqual(lines, [
            "reducto ScaledObject reducto reducto-reducto-worker-scaler deleting finalizer.keda.sh",
            "other ScaledObject shop api live -",
            "other ScaledJob reducto batch live -",
            "other ScaledObject reducto x live -",
        ])

    def test_none(self):
        self.assertEqual(azure_state.keda_objects({}, "reducto", "reducto"), [])


if __name__ == "__main__":
    unittest.main()
