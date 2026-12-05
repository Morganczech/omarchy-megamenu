import importlib.util
import json
import os
import stat
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest import mock


SCRIPT = Path(__file__).resolve().parents[1] / "scripts" / "install-browser-host.py"
HOST = "gruut.megamenu.json"


class InstallBrowserHostTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.home = Path(self.temp.name)
        self.firefox = self.home / ".mozilla" / "native-messaging-hosts" / HOST

    def run_host(self, *args):
        env = os.environ.copy()
        env["HOME"] = str(self.home)
        completed = subprocess.run(
            ["python3", str(SCRIPT), *args],
            env=env,
            text=True,
            capture_output=True,
            check=False,
        )
        payload = json.loads(completed.stdout) if completed.stdout.strip() else {}
        return completed.returncode, payload

    def test_register_accepts_ours_and_refuses_foreign_registration(self):
        code, payload = self.run_host("--firefox-only", "--json")
        self.assertEqual(code, 0, payload)
        self.assertTrue(payload["registered"])
        original = self.firefox.read_text(encoding="utf-8")
        ours = json.loads(original)
        self.assertTrue(ours["path"].endswith("/scripts/native-host.py"))

        code, payload = self.run_host("--firefox-only", "--json")
        self.assertEqual(code, 0, payload)
        self.assertEqual(json.loads(self.firefox.read_text(encoding="utf-8"))["path"], ours["path"])

        foreign = {
            "name": "gruut.megamenu",
            "description": "user wrapper",
            "path": "/tmp/not-megamenu-host.py",
            "type": "stdio",
            "allowed_extensions": ["someone-else@example"],
        }
        self.firefox.write_text(json.dumps(foreign), encoding="utf-8")
        code, payload = self.run_host("--firefox-only", "--json")
        self.assertEqual(code, 1, payload)
        self.assertIn(str(self.firefox), payload["refused"])
        self.assertEqual(json.loads(self.firefox.read_text(encoding="utf-8")), foreign)

        code, payload = self.run_host("--remove", "--firefox-only", "--json")
        self.assertEqual(code, 1, payload)
        self.assertTrue(self.firefox.is_file())
        self.assertEqual(json.loads(self.firefox.read_text(encoding="utf-8")), foreign)

        code, status = self.run_host("--status", "--firefox-only", "--json")
        self.assertEqual(code, 0, status)
        self.assertFalse(status["registered"])

    def test_remove_deletes_only_our_regular_file(self):
        code, payload = self.run_host("--firefox-only", "--json")
        self.assertEqual(code, 0, payload)
        code, payload = self.run_host("--remove", "--firefox-only", "--json")
        self.assertEqual(code, 0, payload)
        self.assertFalse(self.firefox.exists())
        self.assertFalse(payload["registered"])

        self.firefox.parent.mkdir(parents=True, exist_ok=True)
        target = self.home / "elsewhere.json"
        target.write_text('{"name":"gruut.megamenu","path":"/tmp/other.py"}\n', encoding="utf-8")
        self.firefox.symlink_to(target)
        code, payload = self.run_host("--remove", "--firefox-only", "--json")
        self.assertEqual(code, 1, payload)
        self.assertTrue(self.firefox.is_symlink())
        self.assertTrue(target.is_file())
        code, payload = self.run_host("--firefox-only", "--json")
        self.assertEqual(code, 1, payload)
        self.assertTrue(stat.S_ISLNK(self.firefox.lstat().st_mode))
        self.assertEqual(target.read_text(encoding="utf-8"), '{"name":"gruut.megamenu","path":"/tmp/other.py"}\n')

    def load_module(self):
        spec = importlib.util.spec_from_file_location("install_browser_host", SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        return module

    def test_register_leaves_existing_manifest_untouched(self):
        code, payload = self.run_host("--firefox-only", "--json")
        self.assertEqual(code, 0, payload)
        original = self.firefox.stat()
        code, payload = self.run_host("--firefox-only", "--json")
        self.assertEqual(code, 0, payload)
        self.assertEqual(self.firefox.stat().st_ctime_ns, original.st_ctime_ns)

        customized = json.loads(self.firefox.read_text())
        customized["allowed_extensions"].append("user@example.com")
        self.firefox.write_text(json.dumps(customized))
        for args in ((), ("--remove",)):
            code, payload = self.run_host("--firefox-only", "--json", *args)
            self.assertEqual(code, 1, payload)
            self.assertEqual(json.loads(self.firefox.read_text()), customized)

    def test_register_refuses_manifest_created_during_install(self):
        self.firefox.parent.mkdir(parents=True)
        module = self.load_module()
        manifest = module.firefox_manifest("/tmp/host.py")
        rename = module._rename_noreplace
        foreign = '{"name":"other","path":"/tmp/not-ours.py"}\n'

        def create_then_rename(src, dest):
            self.firefox.write_text(foreign)
            return rename(src, dest)

        with mock.patch.object(module, "_rename_noreplace", side_effect=create_then_rename):
            result = module.write_json(str(self.firefox), manifest, False, quiet=True)
        self.assertIsNone(result)
        self.assertEqual(self.firefox.read_text(), foreign)
        self.assertEqual(list(self.firefox.parent.iterdir()), [self.firefox])

    def test_remove_preserves_manifest_swapped_before_removal(self):
        for concurrent in (False, True):
            with self.subTest(concurrent=concurrent):
                self.firefox.unlink(missing_ok=True)
                code, payload = self.run_host("--firefox-only", "--json")
                self.assertEqual(code, 0, payload)
                module = self.load_module()
                host_path = json.loads(self.firefox.read_text())["path"]
                foreign = '{"name":"other","path":"/tmp/not-ours.py"}\n'
                rename = module._rename_noreplace

                def swap_then_rename(src, dest, src_fd, dst_fd):
                    if src_fd != parent_fd:
                        return rename(src, dest, src_fd, dst_fd)
                    replacement = self.firefox.with_suffix(".replacement")
                    replacement.write_text(foreign)
                    replacement.replace(self.firefox)
                    rename(src, dest, src_fd, dst_fd)
                    if concurrent:
                        self.firefox.write_text("new registration")

                def capture_parent(src, dest, src_fd, dst_fd):
                    nonlocal parent_fd
                    if parent_fd is None:
                        parent_fd = src_fd
                    return swap_then_rename(src, dest, src_fd, dst_fd)

                parent_fd = None
                with mock.patch.object(module, "_rename_noreplace", side_effect=capture_parent):
                    outcome = module.remove_path(str(self.firefox), False, host_path, quiet=True)
                self.assertEqual(outcome, "foreign")
                backups = list(self.firefox.parent.glob(".megamenu-*/" + HOST))
                if concurrent:
                    self.assertEqual(self.firefox.read_text(), "new registration")
                    self.assertEqual(len(backups), 1)
                    self.assertEqual(backups[0].read_text(), foreign)
                else:
                    self.assertEqual(self.firefox.read_text(), foreign)
                    self.assertEqual(backups, [])


if __name__ == "__main__":
    unittest.main()
