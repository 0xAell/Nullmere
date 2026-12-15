"""Exercise the public CLI in disposable repositories. Run with python3 -I agents/test_daily.py."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


def task(key, **changes):
    return {
        "id": key, "priority": "P0", "title": "Choose a troop count",
        "why": "Keep a reserve in the city.", "next": "Try dispatching 40 of 120.",
        "needs": ["swift"], "after": [], "paths": ["Sources/T.swift"],
        "accept": ["Send exactly 40 soldiers.", "Leave 80 soldiers at home."],
        "proof": ["test"], **changes,
    }


class DailyTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name) / "repo"
        self.agents = self.root / "agents"
        (self.agents / "results").mkdir(parents=True)
        shutil.copyfile(Path(__file__).with_name("daily.py"), self.agents / "daily.py")
        for name in ("Sources/T.swift", "Tests/t.swift"):
            path = self.root / name
            path.parent.mkdir()
            path.write_text("// Fixture\n", encoding="utf-8")
        self.first = task("FIELD-01")
        self.second = task("FIELD-02", after=["FIELD-01"])
        self.plan(self.first, self.second)

    def plan(self, *tasks):
        data = {"version": 1, "tasks": tasks}
        (self.agents / "roadmap.json").write_text(json.dumps(data), encoding="utf-8")

    def result(self, key="FIELD-01", state="done", **changes):
        data = {
            "version": 1, "id": key, "state": state, "revision": "a" * 40,
            "summary": "Tested a partial march.", "next": "" if state == "done" else "Retry the march.",
            "evidence": {"test": {"ref": "Tests/t.swift", "result": "80 soldiers stayed home."}},
            **changes,
        }
        (self.agents / "results" / (key + ".json")).write_text(json.dumps(data), encoding="utf-8")

    def cli(self, *args, ok=True):
        proc = subprocess.run([sys.executable, "-I", "agents/daily.py", *args], cwd=self.root,
                              capture_output=True, text=True, timeout=10)
        self.assertNotIn("Traceback", proc.stderr)
        self.assertEqual(proc.returncode == 0, ok, (args, proc.stdout, proc.stderr))
        return proc.stdout

    def today(self, *args, tools="swift,rust"):
        report = json.loads(self.cli("today", "--tools", tools, "--json", *args))
        return report["state"], report["task"] and report["task"]["id"]

    def test_priority_then_queue_order_among_feasible_tasks(self):
        self.plan(task("LATE-01", priority="P1"), task("SHIP-01", needs=["swift", "mac"]),
                  self.first, task("CAMP-01", needs=["rust"]))
        self.assertEqual(self.today(), ("ready", "FIELD-01"))
        self.assertEqual(self.today("--skip", "FIELD-01"), ("ready", "CAMP-01"))
        self.assertEqual(self.today(tools="swift"), ("ready", "FIELD-01"))
        self.assertEqual(self.today(tools="swift,mac"), ("ready", "SHIP-01"))

    def test_only_completed_work_unlocks_dependents(self):
        self.assertEqual(self.today("--skip", "FIELD-01"), ("idle", None))
        self.result(state="blocked", evidence={})
        self.assertEqual(self.today(), ("idle", None))
        self.result(state="progress", evidence={})
        self.assertEqual(self.today(), ("progress", "FIELD-01"))
        self.result()
        self.assertEqual(self.today(), ("ready", "FIELD-02"))
        self.result("FIELD-02")
        self.assertEqual(self.today(), ("idle", None))

    def test_invalid_graphs_are_rejected_before_selection(self):
        for bad in ([self.first, self.first], [self.second],
                    [task("FIELD-01", after=["FIELD-02"]), self.second]):
            with self.subTest(tasks=bad):
                self.plan(*bad)
                self.cli("today", "--json", ok=False)

    def test_paths_stay_inside_the_repository(self):
        outside = self.root.parent / "other.swift"
        outside.touch()
        (self.root / "link.swift").symlink_to(outside)
        for path in ("missing.swift", "../other.swift", "link.swift"):
            with self.subTest(path=path):
                self.plan(task("FIELD-01", paths=[path]))
                self.cli("board", ok=False)

    def test_completion_needs_evidence_and_a_tested_revision(self):
        for bad in ({"evidence": {}}, {"revision": "HEAD"},
                    {"evidence": {"test": {"ref": "Tests/missing.swift", "result": "Passed."}}},
                    {"evidence": {"test": {"ref": "Tests/t.swift", "result": ""}}}):
            with self.subTest(fields=bad):
                self.result(**bad)
                self.cli("board", ok=False)

    def test_completion_cannot_skip_a_dependency(self):
        self.result("FIELD-02")
        self.cli("board", ok=False)

    def test_show_explains_waiting_and_does_not_assign_work(self):
        report = json.loads(self.cli("show", "FIELD-02", "--tools", "rust", "--json"))
        self.assertEqual(report["state"], "waiting")
        self.assertEqual(report["waiting_for"], ["FIELD-01"])
        self.assertEqual(report["missing_tools"], ["swift"])
        self.assertIn(self.second["next"], self.cli("show", "FIELD-02"))
        self.cli("today", "--tools", "xcode-typo", ok=False)
        self.cli("today", "--skip", "FIELD-77", ok=False)

    def test_handoff_retains_prior_proof_and_needs_every_kind_for_completion(self):
        self.plan(task("FIELD-01", proof=["test", "live"]))
        self.result(state="progress")
        path = self.agents / "results" / "FIELD-01.json"
        original = path.read_bytes()
        record = json.loads(self.cli("handoff", "FIELD-01"))
        self.assertEqual(path.read_bytes(), original)
        self.assertEqual(record["evidence"]["test"]["ref"], "Tests/t.swift")
        self.assertEqual(record["evidence"]["live"], {"ref": "", "result": ""})
        self.result()
        self.cli("board", ok=False)
        for ref, valid in (("https://", False), ("https://key@example.org/run", False),
                           ("https://example.org/runs/1", True)):
            record["evidence"]["live"] = {"ref": ref, "result": "Two clients agreed."}
            self.result(evidence=record["evidence"])
            self.cli("board", ok=valid)

    def test_board_is_reproducible_and_check_detects_drift(self):
        board = self.agents / "BOARD.md"
        original = self.cli("board")
        self.assertIn("FIELD-01", original)
        board.write_text(original, encoding="utf-8")
        self.cli("check")
        self.result()
        self.cli("check", ok=False)
        self.assertEqual(board.read_text(encoding="utf-8"), original)
        board.write_text(self.cli("board"), encoding="utf-8")
        self.cli("check")


if __name__ == "__main__":
    unittest.main()
