#!/usr/bin/env python3
"""Run the Chain Reaction test suites, only as much as the change needs. Progress prints live.

  python3 tools/test.py                  # quick: suites affected by files changed since the last passing run
  python3 tools/test.py unit creatures   # specific suites
  python3 tools/test.py creatures --creature=K   # one creature (after editing data/creatures/K.json)
  python3 tools/test.py balance --stage=n2 --runs=8 --squad=Na:6,Cu:5,Cl:6
  python3 tools/test.py balance --ring=2 --tier=3 --squad=...   # one process per stage, in parallel
                                                     # (--tier=N picks the region wave set; default 0)
  python3 tools/test.py all              # everything, including the campaign and the UI playtest
  python3 tools/test.py ui --window      # the UI playtest in a real game window, with screenshots

Suites
  unit      creature data validation, every attack building block, upgrades, draft timing,
            unlocks, regional encounters, reactions, replay, saves (~3s)
  creatures every creature x both capstones + its active, in a short fight (~3s)
  balance   the bot plays full stages; one Godot process per stage, run in parallel
  campaign  the bot plays the campaign one region at a time, recruiting after wins
  ui        click-through playtest of the real screens (~40s). Runs without a window, so the
            computer stays usable; --window opens one, also tests Godot's own drag-and-drop
            and saves screenshots

The bare (automatic) run stays fast: balance becomes a 1-run spot check of ring 1, and the
campaign and the UI playtest only run when named (it tells you when UI files changed).
Any "SCRIPT ERROR" or "ERROR:" line fails a run. After a passing run, file timestamps are saved
in .godot/test_stamp.json so the next bare run only covers new changes.
"""
import glob, json, os, subprocess, sys, threading, time
from concurrent.futures import ThreadPoolExecutor, as_completed

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STAMP = os.path.join(ROOT, ".godot", "test_stamp.json")
GODOT = os.environ.get("GODOT", "godot")
ORDER = ["unit", "creatures", "balance", "campaign", "ui"]
ALIASES = {"machines": "creatures"}
T0 = time.time()
# Wall-clock limits per Godot process. A run past its limit is killed and reported as a failure,
# so a hang (e.g. an engine left idling after an error) can never stall the runner.
LIMITS = {"unit": 180, "creatures": 180, "balance": 900, "campaign": 1200, "ui": 300}

# Most specific prefix wins. Screens and UI code are also compiled by every headless run,
# so a parse error there still fails "unit"; the "ui" suite checks behavior in a real window.
RULES = [
    ("scripts/battle/map_view.gd", ["ui"]),
    ("scripts/battle/battlefield_trail.gd", ["ui"]),
    ("scripts/battle/reactor_view.gd", ["ui"]),
    ("scripts/battle/", ["unit", "creatures"]),
    ("scripts/game.gd", ["unit"]),
    ("scripts/evolution.gd", ["unit", "creatures", "ui"]),
    ("scripts/creature_schema.gd", ["unit", "creatures"]),
    ("scripts/dev/autotest.gd", ["unit", "creatures"]),
    ("scripts/dev/bot.gd", ["unit"]),
    ("scripts/dev/replay.gd", ["unit"]),
    ("scripts/dev/playtest.gd", ["ui"]),
    ("scripts/screens/", ["unit", "ui"]),
    ("scripts/presentation/", ["ui"]),
    ("scripts/ui.gd", ["unit", "ui"]),
    ("scripts/art.gd", ["ui"]),
    ("scripts/creature_animation.gd", ["unit", "creatures", "ui"]),
    ("scripts/creature_fx.gd", ["unit", "creatures", "ui"]),
    ("scripts/icons.gd", ["ui"]),
    ("scripts/main.gd", ["unit", "ui"]),
    ("data/elements.json", ["unit"]),
    ("data/creatures/", ["unit", "creatures"]),
    ("data/machines.json", ["unit", "creatures"]),
    ("data/upgrades.json", ["unit", "creatures"]),
    ("data/reactions.json", ["unit", "creatures"]),
    ("data/mutators.json", ["unit"]),
    ("data/types.json", ["unit", "creatures"]),
    ("data/cards.json", ["unit"]),
    ("data/names.json", ["unit"]),
    ("data/economy.json", ["unit", "balance"]),
    ("data/enemies.json", ["unit", "balance"]),
    ("data/waves.json", ["unit", "balance"]),
    ("data/stages.json", ["unit", "balance"]),
    ("project.godot", ["unit", "ui"]),
]


def say(msg):
    print(f"[{time.time() - T0:5.1f}s] {msg}", flush=True)


def watched_files():
    out = {}
    for base in ("scripts", "data"):
        for dirpath, _, files in os.walk(os.path.join(ROOT, base)):
            for f in files:
                if f.endswith((".gd", ".json")):
                    p = os.path.relpath(os.path.join(dirpath, f), ROOT)
                    out[p] = os.path.getmtime(os.path.join(ROOT, p))
    out["project.godot"] = os.path.getmtime(os.path.join(ROOT, "project.godot"))
    return out


def suites_for(path):
    best = None
    for prefix, suites in RULES:
        if path.startswith(prefix) and (best is None or len(prefix) > len(best[0])):
            best = (prefix, suites)
    return best[1] if best else ["unit"]


def load_stamp():
    try:
        with open(STAMP) as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def is_error(line):
    return "SCRIPT ERROR" in line or line.startswith("ERROR:")


def compile_failed(line):
    return "Failed to load script" in line or "Compilation failed" in line


def explain_compile_error():
    """Godot only says a script failed to load; parse each script (newest edit first) to find why."""
    paths = sorted(glob.glob(os.path.join(ROOT, "scripts", "**", "*.gd"), recursive=True), key=os.path.getmtime, reverse=True)
    for path in paths:
        out = subprocess.run([GODOT, "--headless", "--path", ROOT, "--check-only", "--script", path],
                             stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=60).stdout
        found = [l.strip() for l in out.splitlines() if "SCRIPT ERROR" in l or l.strip().startswith("at:")]
        if found:
            say(f"  compile error in {os.path.relpath(path, ROOT)}:")
            for l in found[:6]:
                say("    " + l)
            return
    say("  (no script reported a parse error on its own; check the output above)")


def watch(p, label, limit):
    """Kills p after limit seconds. Returns a flag that is set if that happened."""
    fired = threading.Event()

    def kill():
        fired.set()
        p.kill()
        say(f"  {label}: TIMED OUT after {limit}s, stopped")
    timer = threading.Timer(limit, kill)
    timer.daemon = True
    timer.start()
    return timer, fired


def run_headless(args, label, on_line=None, limit=180):
    """Runs one headless Godot process; streams each output line to on_line as it arrives."""
    t0 = time.time()
    p = subprocess.Popen([GODOT, "--headless", "--path", ROOT, "--", "--autotest"] + args,
                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1)
    timer, timed_out = watch(p, label, limit)
    lines = []
    broken = False
    for line in p.stdout:
        line = line.rstrip("\n")
        lines.append(line)
        if on_line:
            on_line(line)
        # A script that fails to compile leaves Godot idling forever; stop it instead of hanging.
        if compile_failed(line):
            broken = True
            p.kill()
            break
    p.wait()
    timer.cancel()
    if broken:
        explain_compile_error()
    errors = [l for l in lines if is_error(l)] + (["TIMED OUT"] if timed_out.is_set() else [])
    return {"label": label, "ok": p.returncode == 0 and not errors, "lines": lines, "errors": errors, "secs": time.time() - t0}


def stage_ids(opts):
    with open(os.path.join(ROOT, "data", "stages.json")) as f:
        stages = json.load(f)["stages"]
    return [s["id"] for s in stages
            if ("stage" not in opts or s["id"] == opts["stage"]) and ("ring" not in opts or str(s["ring"]) == opts["ring"])]


def suite_fast(names, passthru, verbose):
    label = " + ".join(names)
    say(f"{label}: running")

    def on_line(l):
        if l.startswith("=== ") or l.startswith("--- ") or "FAIL" in l or "WARNING: Creature data" in l or is_error(l) or (verbose and "PASS" in l):
            say("  " + l.strip())
    r = run_headless(["--test=" + ",".join(names)] + passthru, label, on_line, sum(LIMITS[n] for n in names))
    say(f"{label}: {'ok' if r['ok'] else 'FAILED'} ({r['secs']:.1f}s)")
    return r


def suite_balance(opts, passthru):
    ids = stage_ids(opts)
    extra = [a for a in passthru if not a.startswith(("--stage=", "--ring="))]
    say(f"balance: {len(ids)} stages in parallel ({' '.join(extra) or 'fresh level-1 starters, 5 runs'})")
    t0 = time.time()
    results = []
    with ThreadPoolExecutor(max_workers=os.cpu_count() or 4) as pool:
        futs = {pool.submit(run_headless, ["--test=balance", "--stage=" + sid] + extra, "balance " + sid, None, LIMITS["balance"]): sid for sid in ids}
        for f in as_completed(futs):
            r = f.result()
            line = next((l for l in r["lines"] if " wins " in l), "(no result)")
            say(("  " if r["ok"] else "  FAILED ") + line.strip())
            for e in r["errors"][:3]:
                say("    " + e)
            results.append(r)
    say(f"balance: {'ok' if all(r['ok'] for r in results) else 'FAILED'} ({time.time() - t0:.1f}s wall)")
    return {"label": "balance", "ok": all(r["ok"] for r in results), "secs": time.time() - t0, "errors": []}


def suite_campaign(passthru):
    say("campaign: running (prints each stage as the bot finishes it)")
    r = run_headless(["--test=campaign"] + passthru, "campaign",
                     lambda l: say("  " + l.strip()) if (" WIN " in l or " LOSS " in l or "-> region" in l or "creatures " in l or l.startswith("  chapter ") or is_error(l)) else None,
                     LIMITS["campaign"])
    say(f"campaign: {'ok' if r['ok'] else 'FAILED'} ({r['secs']:.1f}s)")
    return r


def suite_ui(verbose, window=False):
    shots = "/tmp/towers_shots"
    if window:
        say(f"ui: opening a game window for the click-through playtest (screenshots in {shots})")
    else:
        say("ui: click-through playtest without a window (--window to watch it and save screenshots)")
    t0 = time.time()
    p = subprocess.Popen([GODOT] + ([] if window else ["--headless"]) + ["--path", ROOT, "--fixed-fps", "30", "--", "--playtest=" + shots],
                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1)
    timer, timed_out = watch(p, "ui", LIMITS["ui"])
    errors, passes, fails = [], 0, 0
    broken = False
    seen_fails = {}
    for line in p.stdout:
        line = line.rstrip("\n")
        # Every check prints as it happens, so a long run never looks stalled.
        if "PASS" in line:
            passes += 1
            say(f"  {passes:3d} " + line.strip()[:110])
        elif "FAIL" in line or is_error(line):
            fails += 1
            key = line.strip()
            seen_fails[key] = seen_fails.get(key, 0) + 1
            if seen_fails[key] == 1:  # a check that fails in a loop prints once
                say("  " + key)
            if is_error(line):
                errors.append(line)
            # A script error stops the playtest mid-way and leaves the window idling; close it.
            if "SCRIPT ERROR" in line or compile_failed(line):
                broken = compile_failed(line)
                p.kill()
                break
        elif "PLAYTEST:" in line:
            say("  " + line.strip())
    for key, n in seen_fails.items():
        if n > 1:
            say(f"  (failed {n} times) {key[:100]}")
    p.wait()
    timer.cancel()
    if broken:
        explain_compile_error()
    if timed_out.is_set():
        errors.append("TIMED OUT")
    ok = p.returncode == 0 and not errors
    say(f"ui: {'ok' if ok else 'FAILED'} ({time.time() - t0:.1f}s)")
    return {"label": "ui", "ok": ok, "secs": time.time() - t0, "errors": errors}


def main():
    args = sys.argv[1:]
    verbose = "-v" in args
    opts = dict(a[2:].split("=", 1) for a in args if a.startswith("--") and "=" in a)
    passthru = [a for a in args if a.startswith("--") and "=" in a]
    names = [ALIASES.get(a, a) for a in args if not a.startswith("-")]

    current = watched_files()
    stamp = load_stamp()
    changed = [p for p, m in current.items() if stamp.get(p) != m]
    auto = not names
    if auto:
        wanted = set()
        for p in changed:
            wanted.update(suites_for(p))
        names = [s for s in ORDER if s in wanted and s not in ("ui", "campaign")]
        ui_changed = sorted(p for p in changed if "ui" in suites_for(p))
        if not names and not ui_changed:
            say("Nothing changed since the last passing run. (Run 'unit creatures' to test anyway.)")
            return 0
        say(f"{len(changed)} file(s) changed since the last pass; running: {' '.join(names) or '(nothing headless)'}")
        if "balance" in names and not any(k in opts for k in ("stage", "ring", "runs", "squad")):
            opts.update({"ring": "1"})
            passthru += ["--runs=1"]
            say("balance: quick spot check (ring 1, 1 run each). Name the suite for a full pass.")
        if ui_changed:
            say("UI files changed (%s%s): run 'python3 tools/test.py ui' to check them."
                % (", ".join(ui_changed[:4]), " ..." if len(ui_changed) > 4 else ""))
    elif names == ["all"]:
        names = ORDER[:]

    results = []
    fast = [n for n in names if n in ("unit", "creatures")]
    if fast:
        results.append(suite_fast(fast, passthru, verbose))
    if "balance" in names:
        results.append(suite_balance(opts, passthru))
    if "campaign" in names:
        results.append(suite_campaign(passthru))
    if "ui" in names:
        results.append(suite_ui(verbose, "--window" in args))

    ok = all(r["ok"] for r in results)
    say(f"{'ALL PASSED' if ok else 'FAILURES'}: " + ", ".join(f"{r['label']} {r['secs']:.1f}s" for r in results))
    if ok and results:
        # Record files whose suites all passed in this run (a spot-check balance counts as balance).
        ran = set(names)
        for p, m in current.items():
            if set(suites_for(p)) <= ran:
                stamp[p] = m
        os.makedirs(os.path.dirname(STAMP), exist_ok=True)
        with open(STAMP, "w") as f:
            json.dump(stamp, f, indent=1)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
