import os
from pathlib import Path
import subprocess
import tempfile
import unittest


SCRIPT = Path(__file__).with_name("check-update.sh").resolve()


class UpdateCheckTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.remote = self.root / "upstream"
        self.repo = self.root / "personal"
        self.git(self.root, "init", "-q", str(self.remote))
        (self.remote / "version.txt").write_text("162.0")
        (self.remote / "common file").write_text("base")
        self.commit(self.remote, "base")
        self.git(self.remote, "tag", "firefox-v162.0")
        self.git(self.root, "clone", "-qo", "upstream", str(self.remote), str(self.repo))
        (self.repo / "common file").write_text("personal")
        self.commit(self.repo, "local")

    def git(self, folder, *args):
        return subprocess.check_output(
            ["git", "-c", "user.name=Test", "-c", "user.email=test@example.com",
             "-c", "commit.gpgsign=false", "-c", "tag.gpgsign=false", *args],
            cwd=folder, text=True, env={k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
        ).strip()

    def commit(self, repo, name):
        self.git(repo, "add", ".")
        self.git(repo, "commit", "-qm", name)

    def check(self, code, *args):
        def state():
            return (self.git(self.repo, "rev-parse", "HEAD"), self.git(self.repo, "write-tree"),
                    self.git(self.repo, "diff"), self.git(self.repo, "status", "--porcelain"))

        before = state()
        result = subprocess.run([SCRIPT, *args], cwd=self.repo, text=True, capture_output=True,
                                env={k: v for k, v in os.environ.items() if not k.startswith("GIT_")})
        self.assertEqual(result.returncode, code, result.stdout + result.stderr)
        self.assertEqual(state(), before)
        return result.stdout

    def test_selects_latest_numeric_tag_and_preserves_local_edits(self):
        (self.remote / "version.txt").write_text("162.10")
        self.commit(self.remote, "update")
        for version in ("162.2", "162.10", "163.0b1", "164.0-rc.1"):
            self.git(self.remote, "tag", "firefox-v" + version)
        (self.repo / "common file").write_text("pending")
        self.assertIn("Trial merge of firefox-v162.10", self.check(0))
        self.assertEqual(self.git(self.repo, "tag").splitlines(), ["firefox-v162.0", "firefox-v162.10"])

    def test_conflict_is_reported_without_merging(self):
        (self.remote / "common file").write_text("mozilla")
        self.commit(self.remote, "conflict")
        self.git(self.remote, "tag", "firefox-v163.0")
        self.assertIn("common file", self.check(1))

    def test_rejects_mismatched_tags_and_invalid_targets(self):
        self.git(self.repo, "tag", "firefox-v163.0")
        self.git(self.remote, "tag", "firefox-v163.0")
        self.git(self.repo, "tag", "firefox-v161.0")
        self.check(2)
        for tag in ("firefox-v161.0", "firefox-v164.0", "firefox-v163.0-beta", "main"):
            self.check(2, tag)
        self.check(0, "firefox-v162.0")


if __name__ == "__main__":
    unittest.main()
