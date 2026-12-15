#!/usr/bin/env python3
"""Select work, check evidence or render the Nullmere board. No network or writes."""
import argparse
import json
from collections import Counter
from pathlib import Path
import re
import shutil
import sys
from urllib.parse import urlsplit

HOME = Path(__file__).resolve().parent
ROOT = HOME.parent
TOOLS = {"rust", "swift", "mac", "realm", "players", "phone", "model", "device", "blender"}
PROOFS = {"test", "live", "capture", "measurement", "playtest", "hardware"}
PRIORITIES = ("P0", "P1", "P2")


def require(condition, problem):
    if not condition:
        raise ValueError(problem)


def fields(value, names, where):
    require(isinstance(value, dict), f"{where} must be an object")
    diff = set(names.split()) ^ set(value)
    require(not diff, f"{where} missing or unexpected fields {sorted(diff)}")


def unique_keys(pairs):
    data = {}
    for key, value in pairs:
        require(key not in data, f"Duplicate JSON key {key}")
        data[key] = value
    return data


def read(path, names):
    require(path.resolve() == path and path.is_file(), f"Missing or unsafe {path}")
    data = json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=unique_keys)
    fields(data, names, path.name)
    require(type(data["version"]) is int and data["version"] == 1, f"{path.name} needs version 1")
    return data


def line(value):
    return isinstance(value, str) and bool(value.strip()) and value.isprintable()


def file_ref(value, where):
    require(line(value), f"{where} needs a file path")
    path = Path(value)
    require(not path.is_absolute() and ".." not in path.parts and path.as_posix() == value,
            f"{where} path must be relative to the repo: {value}")
    target = ROOT / path
    require(target.resolve() == target and target.is_file(), f"{where} missing or unsafe file {value}")


def validate_task(task):
    fields(task, "id priority title why next needs after paths accept proof", "task")
    key = task["id"]
    require(line(key) and re.fullmatch(r"[A-Z][A-Z0-9]*-[0-9]{2,}", key), f"Invalid task id {key}")
    require(task["priority"] in PRIORITIES, f"{key} unknown priority")
    for name in ("title", "why", "next"):
        require(line(task[name]), f"{key} needs {name}")
    for name in ("needs", "after", "paths", "accept", "proof"):
        items = task[name]
        require(isinstance(items, list) and all(map(line, items)) and len(set(items)) == len(items),
                f"{key} needs a list of unique strings in {name}")
        require(len(items) >= {"after": 0, "accept": 2}.get(name, 1), f"{key} too few {name}")
    require(set(task["needs"]) <= TOOLS, f"{key} unknown capability")
    require(set(task["proof"]) <= PROOFS, f"{key} unknown proof type")
    for path in task["paths"]:
        file_ref(path, key)


def validate_result(task, record):
    key = task["id"]
    require(record["id"] == key, f"{key} result filename and id disagree")
    state = record["state"]
    require(state in ("progress", "blocked", "done"), f"{key} unknown result state")
    sha = record["revision"]
    require(line(sha) and re.fullmatch("[0-9a-f]{40}", sha) and sha != "0" * 40,
            f"{key} record the full tested revision")
    require(line(record["summary"]), f"{key} describe the observed result")
    require(record["next"] == "" if state == "done" else line(record["next"]),
            f"{key} give the next action unless done")
    proof = record["evidence"]
    require(isinstance(proof, dict) and set(proof) <= set(task["proof"]), f"{key} unexpected evidence")
    if state == "done":
        missing = sorted(set(task["proof"]) - set(proof))
        require(not missing, f"{key} missing evidence {missing}")
    for name, item in proof.items():
        fields(item, "ref result", f"{key} {name}")
        ref = item["ref"]
        require(line(item["result"]) and line(ref), f"{key} {name} needs a result and reference")
        if ref.startswith("https://"):
            url = urlsplit(ref)
            require(url.hostname and url.username is None and url.path.strip("/")
                    and not any(c.isspace() for c in ref), f"{key} invalid evidence URL")
        else:
            file_ref(ref, key)


def pending(task, results):
    return [k for k in task["after"] if results.get(k, {}).get("state") != "done"]


def state(task, results):
    if pending(task, results):
        return "waiting"
    return results.get(task["id"], {}).get("state", "ready")


def load():
    ordered = read(HOME / "roadmap.json", "version tasks")["tasks"]
    require(isinstance(ordered, list) and ordered, "Expected a nonempty list of tasks")
    tasks = {}
    for task in ordered:
        validate_task(task)
        key = task["id"]
        require(key not in tasks, f"Duplicate task {key}")
        tasks[key] = task

    seen = set()

    def visit(key, chain):
        require(key in tasks, f"Unknown dependency {key} in {chain}")
        require(key not in chain, f"Dependency cycle {' -> '.join(chain + [key])}")
        if key not in seen:
            for dep in tasks[key]["after"]:
                visit(dep, chain + [key])
            seen.add(key)

    for key in tasks:
        visit(key, [])

    results = {}
    directory = HOME / "results"
    require(not directory.is_symlink() and (not directory.exists() or directory.is_dir()), "Bad results folder")
    for path in sorted(directory.glob("*.json")):
        key = path.stem
        require(key in tasks, f"Result for unknown task {key}")
        record = read(path, "version id state revision summary next evidence")
        validate_result(tasks[key], record)
        results[key] = record
    for key, record in results.items():
        if record["state"] == "done":
            require(not pending(tasks[key], results), f"{key} has unfinished dependencies")
    return sorted(ordered, key=lambda t: PRIORITIES.index(t["priority"])), results


def board(tasks, results):
    counts = Counter(state(t, results) for t in tasks)
    lines = ["# Nullmere Online · development board", "",
             "[Daily checklist](../AGENTS.md) · [Quality targets and proof](README.md) · [Source](roadmap.json)",
             "", "Generated from the roadmap and handoffs. See [how to update this page](README.md#handoff).",
             "", " · ".join(f"{counts[s]} {s}" for s in ("ready", "progress", "waiting", "blocked", "done")),
             "", "Ready means prerequisites are met. Each card lists the tools and people it still needs.",
             "", "| Order | Work | State | Needs |", "| --- | --- | --- | --- |"]
    for t in tasks:
        key = t["id"]
        title = t["title"].replace("|", r"\|")
        lines.append(f"| {t['priority']} | [{key}](#{key.lower()}) {title} | {state(t, results)} | {', '.join(t['needs'])} |")
    for t in tasks:
        key = t["id"]
        lines += ["", "## " + key, "", "**" + t["title"] + "**", "", t["why"], ""]
        if t["after"]:
            lines += ["After " + ", ".join(f"[{d}](#{d.lower()})" for d in t["after"]) + ".", ""]
        lines += ["**First change**", "", t["next"], ""]
        lines += ["- " + check for check in t["accept"]]
        lines += ["", "**Evidence** · " + ", ".join(t["proof"]), "",
                  " · ".join(f"[{Path(p).name}](../{p})" for p in t["paths"])]
        if key in results:
            lines += ["", f"[Latest handoff](results/{key}.json) · {results[key]['state']}"]
    return "\n".join(lines)


def report(task, results, tools):
    return {"version": 1, "state": state(task, results), "task": task,
            "waiting_for": pending(task, results), "missing_tools": sorted(set(task["needs"]) - tools),
            "previous": results.get(task["id"])}


def choose(tasks, results, tools, skip):
    reasons = {}
    for task in tasks:
        brief = report(task, results, tools)
        key = task["id"]
        if key in skip:
            reasons[key] = "skipped"
        elif brief["state"] not in ("ready", "progress"):
            reasons[key] = brief["state"]
        elif brief["missing_tools"]:
            reasons[key] = "needs " + ", ".join(brief["missing_tools"])
        else:
            return brief
    return {"version": 1, "task": None, "state": "idle", "reasons": reasons}


def show(brief):
    t = brief["task"]
    if t is None:
        print("No eligible task. Check tools, other branches, pending proof and blocked work.")
        for key, reason in brief["reasons"].items():
            print(f"  {key}  {reason}")
        return
    key = t["id"]
    print(f"{t['priority']}  {key}  {t['title']}  [{brief['state']}]")
    if brief["waiting_for"] or brief["missing_tools"]:
        print("Still needed:", ", ".join(brief["waiting_for"] + brief["missing_tools"]))
    print("\n" + t["why"])
    print("\n[ ] Check the current branch, failing checks and open work for " + key)
    print("[ ] Reproduce the player experience before making changes")
    previous = brief["previous"]
    if previous:
        print(f"Last result at {previous['revision'][:12]}: {previous['summary']}")
    if brief["state"] in ("ready", "progress") and not brief["missing_tools"]:
        print("[ ] " + (previous or t)["next"])
    elif brief["state"] != "done":
        print("Planned step:", (previous or t)["next"])
    print("\nAcceptance")
    for item in t["accept"]:
        print("[ ] " + item)
    print("\nStart in\n  " + "\n  ".join(t["paths"]))
    print("\nRequired evidence:", ", ".join(t["proof"]))
    print("Review agents/README.md for checks. Verify each result and record skips.")
    print(f"Handoff template: python3 -I agents/daily.py handoff {key}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", nargs="?", default="today", choices=["today", "show", "handoff", "board", "check"])
    parser.add_argument("id", nargs="?")
    parser.add_argument("--tools", help="Comma-separated capabilities, replacing automatic Rust/Swift detection")
    parser.add_argument("--skip", action="append", default=[], help="Exclude an occupied ID from today. Repeat as needed.")
    parser.add_argument("--json", action="store_true", help="Machine-readable today or show output")
    args = parser.parse_args()
    tasks, results = load()
    index = {t["id"]: t for t in tasks}
    if args.command in ("show", "handoff"):
        require(args.id in index, "Supply a known task id")
    else:
        require(args.id is None, "Only show and handoff take a task id")
    require(not args.skip or args.command == "today", "Use --skip with today")
    require(set(args.skip) <= set(index), "Unknown --skip id")
    require(not (args.json or args.tools is not None) or args.command in ("today", "show"),
            "Use --json and --tools with today or show")
    if args.command == "board":
        print(board(tasks, results))
    elif args.command == "check":
        require((HOME / "BOARD.md").read_text(encoding="utf-8") == board(tasks, results) + "\n",
                "Stale board. Regenerate with python3 -I agents/daily.py board")
        print(f"Validated {len(tasks)} tasks, {len(results)} handoffs and the board.")
    elif args.command == "handoff":
        template = {"version": 1, "id": args.id, "state": "progress", "revision": "",
                    "summary": "", "next": "", "evidence": {}}
        record = results.get(args.id, template)
        for kind in index[args.id]["proof"]:
            record["evidence"].setdefault(kind, {"ref": "", "result": ""})
        print(json.dumps(record, indent=2, ensure_ascii=False))
    else:
        tools = {tag for tag, exe in (("swift", "swift"), ("rust", "cargo")) if shutil.which(exe)}
        if args.tools is not None:
            tools = {t.strip() for t in args.tools.split(",") if t.strip()}
        require(tools <= TOOLS, f"Unknown tools {sorted(tools - TOOLS)}")
        brief = (report(index[args.id], results, tools) if args.id
                 else choose(tasks, results, tools, args.skip))
        if args.json:
            print(json.dumps(brief, indent=2, ensure_ascii=False))
        else:
            show(brief)


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, RuntimeError) as error:
        sys.exit(f"daily: {error}")
