import importlib.util
import json
import os
import struct
import sys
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
        self.data = self.home / "data.json"
        self.firefox = self.home / ".mozilla" / "native-messaging-hosts" / HOST

    def run_host(self, *args):
        env = os.environ.copy()
        env["HOME"] = str(self.home)
        env["MEGAMENU_DATA_FILE"] = str(self.data)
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
        self.assertEqual(code, 0, payload)
        self.assertFalse(payload["enabled"])
        self.assertEqual(payload["manualRemovalPaths"], [])
        self.assertEqual(json.loads(self.firefox.read_text(encoding="utf-8")), foreign)

        code, status = self.run_host("--status", "--firefox-only", "--json")
        self.assertEqual(code, 0, status)
        self.assertFalse(status["registered"])

    def test_disable_and_reenable_existing_native_session(self):
        self.data.write_text(json.dumps({"spaces": [{"id": "personal", "name": "Personal"}]}))
        code, page_save = self.run_host("--firefox-only", "--json")
        self.assertEqual(code, 0, page_save)
        initial = self.firefox.stat()
        host = subprocess.Popen(
            ["python3", str(SCRIPT.with_name("native-host.py"))],
            env={**os.environ, "MEGAMENU_DATA_FILE": str(self.data)},
            stdin=subprocess.PIPE, stdout=subprocess.PIPE,
        )

        def request(action):
            message = json.dumps({
                "action": action, "url": "https://example.org", "title": "Example",
                "spaceId": "personal",
            }).encode()
            host.stdin.write(struct.pack("=I", len(message)) + message)
            host.stdin.flush()
            size = struct.unpack("=I", host.stdout.read(4))[0]
            return json.loads(host.stdout.read(size))

        try:
            self.assertTrue(request("list")["ok"])
            original_data = self.data.read_bytes()
            code, payload = self.run_host("--disable", "--dry-run", "--firefox-only", "--json")
            self.assertEqual(code, 0, payload)
            self.assertTrue(payload["enabled"])
            for flag in ("--disable", "--remove"):
                code, payload = self.run_host(flag, "--firefox-only", "--json")
                self.assertEqual(code, 0, payload)
                self.assertTrue(payload["registered"])
                self.assertFalse(payload["enabled"])
                self.assertEqual(payload["manualRemovalPaths"], [str(self.firefox)])
            self.assertEqual(request("list")["error"], "disabled")
            self.assertEqual(request("save")["error"], "disabled")
            self.assertEqual(self.data.read_bytes(), original_data)

            code, payload = self.run_host("--firefox-only", "--json")
            self.assertEqual(code, 0, payload)
            self.assertTrue(payload["enabled"])
            self.assertEqual(self.firefox.stat().st_ctime_ns, initial.st_ctime_ns)
            self.assertTrue(request("list")["ok"])
            self.assertTrue(request("save")["ok"])
        finally:
            host.stdin.close()
            host.wait(timeout=5)
            host.stdout.close()

    def test_disable_leaves_symlink_and_target_intact(self):
        self.firefox.parent.mkdir(parents=True)
        target = self.home / "external.json"
        target.write_text('{"name":"gruut.megamenu","path":"/tmp/other.py"}')
        self.firefox.symlink_to(target)
        before = target.read_bytes()
        code, payload = self.run_host("--disable", "--firefox-only", "--json")
        self.assertEqual(code, 0, payload)
        self.assertEqual(payload["manualRemovalPaths"], [])
        self.assertTrue(self.firefox.is_symlink())
        self.assertEqual(target.read_bytes(), before)

    def load_module(self):
        spec = importlib.util.spec_from_file_location("install_browser_host", SCRIPT)
        module = importlib.util.module_from_spec(spec)
        with mock.patch.object(sys, "path", [str(SCRIPT.parent), *sys.path]):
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
            self.assertEqual(code, 0 if args else 1, payload)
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

if __name__ == "__main__":
    unittest.main()
