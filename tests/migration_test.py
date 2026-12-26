import contextlib
import copy
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import migration


class Audit(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.home = Path(temp.name)
        self.workspace = self.home / "private-project-name"
        self.workspace.mkdir()
        (self.home / ".codex").mkdir()
        auth = self.home / ".codex/auth.json"
        auth.write_text("secret-token")
        auth.chmod(0o600)
        self.current = migration.snapshot(self.home, self.workspace, Path("/bin/bash"))

    def test_roundtrip(self):
        text = json.dumps(self.current)
        self.assertNotIn("secret-token", text)
        self.assertNotIn(self.workspace.name, text)
        report = self.home / "export.json"
        report.write_text(text)
        previous = migration.load_report(report)
        self.assertEqual(migration.compare(self.current, previous, {}, os.getuid()), 0)
        report.write_text('{"version":1,"paths":{},"uid":"123"}')
        with self.assertRaises(ValueError):
            migration.load_report(report)

    def test_scan(self):
        (self.home / "broken").symlink_to("missing")
        counts = migration.scan(self.home, os.getuid(), os.getgid())
        self.assertGreater(counts["old_uid"], 0)
        self.assertGreater(counts["old_gid"], 0)
        self.assertEqual(counts["broken_links"], 1)
        self.assertEqual(counts["unreadable"], 0)

    def test_numeric_acl_in_agent_probe(self):
        uid = str(os.getuid())
        subprocess.run(["setfacl", "-m", f"u:{uid}:r-x", self.workspace], check=True)
        helper = Path(migration.__file__).read_bytes()
        raw = subprocess.check_output(
            [sys.executable, "-I", "-S", "-", "probe", self.home, self.workspace,
             "/bin/bash", uid, "-1", "--migration"], input=helper)
        current, counts = json.loads(raw)
        self.assertIn(f"user:{uid}:r-x", current["paths"]["workspace"]["acl"])
        self.assertEqual(counts["old_acl"], 1)

    def test_permissions(self):
        previous = copy.deepcopy(self.current)
        self.current["paths"]["auth"]["mode"] = 0o644
        with contextlib.redirect_stdout(io.StringIO()) as output:
            self.assertEqual(migration.compare(self.current, previous, {}, os.getuid()), 1)
        self.assertIn("Credentials accessible", output.getvalue())


if __name__ == "__main__":
    unittest.main()
