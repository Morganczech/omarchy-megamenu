import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "scripts" / "read-clipboard.py"


class ClipboardTest(unittest.TestCase):
    def read(self, source, limit=32, *args):
        with tempfile.TemporaryDirectory() as folder:
            helper = Path(folder) / "wl-paste"
            helper.write_text(f"#!{sys.executable}\n{source}\n")
            helper.chmod(0o700)
            result = subprocess.run(
                [sys.executable, str(SCRIPT), str(limit), *args],
                env={**os.environ, "PATH": folder + os.pathsep + os.environ["PATH"]},
                text=True, capture_output=True, check=True, timeout=4,
            )
            return json.loads(result.stdout)

    def test_reads_utf8_text_at_exact_byte_limit(self):
        self.assertEqual(self.read("print('ž', end='')", 2), {"text": "ž"})
        self.assertEqual(self.read("print('ž', end='')", 1), {"error": "too-large"})

    def test_selects_primary_when_requested(self):
        self.assertEqual(
            self.read("import sys; print(sys.argv[-1], end='')", 32, "--primary"),
            {"text": "--primary"},
        )

    def test_rejects_large_stream_without_waiting_for_eof(self):
        self.assertEqual(
            self.read("import os\nwhile True: os.write(1, b'x' * 65536)"),
            {"error": "too-large"},
        )

    def test_slow_provider_times_out(self):
        self.assertEqual(self.read("import time; time.sleep(20)"), {"error": "timeout"})


if __name__ == "__main__":
    unittest.main()
