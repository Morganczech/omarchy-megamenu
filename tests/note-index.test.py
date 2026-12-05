import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


class IndexTest(unittest.TestCase):
    def test_worker_lifecycle(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            cache = root / "cache"
            folder = root / "notes"
            folder.mkdir()
            path = folder / "test.md"
            path.write_text("# Title\nPříliš žluťoučký kůň")
            script = Path(__file__).resolve().parents[1] / "scripts/notes-index.py"
            with subprocess.Popen([sys.executable, "-B", str(script)], stdin=subprocess.PIPE,
                                  stdout=subprocess.PIPE, text=True,
                                  env={**os.environ, "XDG_CACHE_HOME": str(cache)}) as worker:
                def request(action, **kw):
                    print(json.dumps(dict(action=action, id=1, **kw)), file=worker.stdin, flush=True)
                    result = json.loads(worker.stdout.readline())
                    self.assertTrue(result["ok"], result)
                    return result

                def sync(roots):
                    return request("sync", roots=roots, entries=[dict(path=str(path), title="Title")])

                try:
                    sync([str(folder)])
                    db = next(cache.rglob("index.sqlite"))
                    self.assertEqual(db.stat().st_mode & 0o777, 0o600)
                    hits = request("query", text='"prilis zlutoucky" ku')["hits"]
                    self.assertEqual(hits[0]["path"], str(path))
                    self.assertIn("⟦", hits[0]["snippet"])
                    path.write_text("New body")
                    sync([str(folder)])
                    self.assertFalse(request("query", text="prilis")["hits"])
                    self.assertTrue(request("query", text="new")["hits"])
                    sync([])
                    self.assertFalse(request("query", text="new")["hits"])
                    path.unlink()
                    outside = root / "private.md"
                    outside.write_text("private")
                    path.symlink_to(outside)
                    self.assertEqual(sync([str(folder)])["count"], 0)
                    request("clear")
                    self.assertFalse(db.exists())
                    self.assertEqual(outside.read_text(), "private")
                finally:
                    worker.stdin.close()


if __name__ == "__main__":
    unittest.main()
