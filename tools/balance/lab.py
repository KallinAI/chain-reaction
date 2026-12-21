#!/usr/bin/env python3
"""Difficulty lab: the defense bot plays starting positions on fixed seeds, to measure how hard each
stage is, what swings it, and whether a balance change helped.

A position is a squad at the moment it starts a stage: from uploaded browser runs (where players
actually stood) or from campaign-bot runs. Plans:

  natural    each seed rolls its campaign modifiers, as in the game
  modifiers  no modifier, then each campaign modifier forced alone
  counters   no modifier, with the counter elements swapped out, as picked, and completed
  own-seed   each uploaded attempt on the seed the player had, to compare the bot with the player

Seeds are fixed. A seed generates the same waves under every condition, so conditions compare
paired, and a balance change is judged on the same battles before and after (--compare).

  python3 tools/web/logs.py --token-file TOKEN --dump runs/
  godot --headless --path . -- --autotest --test=campaign --positions=camp1.jsonl
  python3 tools/balance/lab.py positions --logs runs/ --campaign camp1.jsonl --out positions.json
  python3 tools/balance/lab.py run --positions positions.json --plan natural --out natural.jsonl
  python3 tools/balance/lab.py report natural.jsonl --positions positions.json
  python3 tools/balance/lab.py report after.jsonl --compare natural.jsonl
  python3 tools/balance/lab.py check --out /tmp/check  # the difficulty targets in tools/balance/targets.json
"""
import argparse
import ast
import json
import statistics
import subprocess
import tempfile
import time
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PLANS = ("natural", "modifiers", "counters", "own-seed")


def load_data():
    stages = json.loads((ROOT / "data/stages.json").read_text())
    types = json.loads((ROOT / "data/types.json").read_text())
    modifiers = json.loads((ROOT / "data/mutators.json").read_text())["mutators"]
    return {
        "stages": [s["id"] for s in stages["stages"]],
        "stage": {s["id"]: s for s in stages["stages"]},
        "region_type": {r["id"]: r["type"] for r in stages["regions"]},
        "order": types["order"],
        "types": types["types"],
        "defaults": json.loads((ROOT / "data/machines.json").read_text())["class_defaults"],
        "modifiers": [m["id"] for m in modifiers],
        "modifier_names": {m["id"]: m["name"] for m in modifiers},
    }


def stage_type(data, stage_id):
    return data["region_type"].get(data["stage"].get(stage_id, {}).get("region", ""), "")


def matchup(data, attacker, defender):
    t = data["types"].get(attacker, {})
    if defender in t.get("strong", []):
        return "strong"
    if defender in t.get("weak", []):
        return "weak"
    return "even"


def counters(data, rtype):
    return [t for t in data["order"] if rtype and matchup(data, t, rtype) == "strong"]


# --- positions ----------------------------------------------------------------

def _literal(v):
    return v if isinstance(v, (list, dict)) else ast.literal_eval(v)


def _events(path):
    out = []
    for line in path.read_text().splitlines():
        try:
            e = json.loads(line)
        except ValueError:
            continue
        if isinstance(e, dict):
            out.append(e)
    return out


def _bench(rows):
    return [{"model": b["model"], "type": b["type"], "level": int(b["level"]), "xp": float(b.get("xp", 0.0))} for b in rows]


def positions_from_logs(data, dirs):
    """One position per distinct starting squad, with every attempt made from it. Daily runs are
    skipped: they have their own rules and squad."""
    runs = []
    for d in map(Path, dirs):
        index = {r["id"]: r for r in json.loads((d / "index.json").read_text())} if (d / "index.json").exists() else {}
        for f in d.glob("*.jsonl"):
            ev = _events(f)
            start = next((e for e in ev if e.get("ev") == "start"), None)
            if start is None:
                continue
            end = next((e for e in reversed(ev) if e.get("ev") == "end"), None)
            meta = index.get(f.stem, {})
            runs.append((meta.get("created_at", f.stat().st_mtime * 1000), f.stem, meta.get("build", ""), start, end))
    runs.sort(key=lambda r: r[0])
    positions, by_key, saves = [], {}, []
    for created, run_id, build, start, end in runs:
        bench = _bench(_literal(start["bench"]))
        # Uploads from several saves (devices or players) interleave. Each save numbers its runs
        # R-0001, R-0002..., so follow saves by that counter. Logs don't carry masteries: rebuild
        # them from wins on mastery stages within the save.
        counter = int(str(start.get("run", "")).rpartition("-")[2] or 0)
        models = {b["model"] for b in bench}
        options = [sv for sv in saves if 0 < counter - sv["last"] <= 3]
        save = min(options, key=lambda sv: (counter - sv["last"], -len(models & sv["models"])), default=None) if counter > 1 else None
        if save is None:
            save = {"n": len(saves) + 1, "last": 0, "models": set(), "mastery": set()}
            saves.append(save)
        save["last"], save["models"] = counter, models
        if start.get("plain"):
            continue
        key = json.dumps([save["n"], start["stage"], start.get("tier", 0), sorted((b["model"], b["level"]) for b in bench)])
        if key not in by_key:
            by_key[key] = {"id": f'real-{start["stage"]}-{len(positions) + 1}', "source": "real", "save": save["n"],
                           "stage": start["stage"], "tier": int(start.get("tier", 0)), "bench": bench,
                           "mastery": sorted(save["mastery"]), "attempts": []}
            positions.append(by_key[key])
        outcome = "incomplete" if end is None else "win" if end.get("victory") else "loss" if int(end.get("core", 1)) <= 0 else "quit"
        by_key[key]["attempts"].append({
            "run": run_id, "build": build, "at": created, "seed": int(start["seed"]), "mutators": start.get("mutators", []),
            "outcome": outcome, "core": (end or {}).get("core"), "core_max": (end or {}).get("core_max"),
            "waves": (end or {}).get("waves_cleared"), "waves_total": len(_literal(start.get("waves", []))),
            "wave_list": _literal(start.get("waves", []))})
        if outcome == "win" and data["stage"].get(start["stage"], {}).get("mastery"):
            save["mastery"].add(stage_type(data, start["stage"]))
    return positions


def positions_from_campaign(files):
    """Each stage's first try in each campaign-bot run: the squad a steady player arrives with."""
    positions = []
    for n, f in enumerate(files, 1):
        seen = set()
        for line in Path(f).read_text().splitlines():
            if not line.strip():
                continue
            p = json.loads(line)
            if p["tag"] == "grind" or p["stage"] in seen:
                continue
            seen.add(p["stage"])
            r = p.get("result", {})
            positions.append({"id": f'camp{n}-{p["stage"]}', "source": "campaign", "stage": p["stage"], "tier": int(p["tier"]),
                              "regions_done": int(p.get("regions_done", 0)), "bench": _bench(p["bench"]),
                              "mastery": sorted(p.get("mastery", [])),
                              "attempts": [{"seed": r.get("seed"), "mutators": r.get("mutators", []),
                                            "outcome": "win" if r.get("win") else "loss", "core": r.get("core"),
                                            "core_max": r.get("core_max"), "waves": r.get("waves"), "waves_total": r.get("waves_total")}]})
    return positions


# --- jobs ---------------------------------------------------------------------

def fixed_seeds(n):
    return [101 + 7919 * k for k in range(n)]


def _swaps(data, bench, rtype, variant):
    """(slot, element) pairs: no_counters gives each counter's slot a neutral element not already in
    the squad; full_counters gives each missing counter the slot of the worst-matched creature."""
    cs = counters(data, rtype)
    out = []
    if variant == "no_counters":
        even = [t for t in data["order"] if matchup(data, t, rtype) == "even"]
        have = {b["type"] for b in bench}
        for i, b in enumerate(bench):
            if b["type"] in cs:
                t = next((t for t in even if t not in have), even[0])
                have.add(t)
                out.append((i, t))
    elif variant == "full_counters":
        rank = {"weak": 0, "even": 1, "strong": 2}
        taken = set()
        for t in cs:
            others = [i for i, b in enumerate(bench) if b["type"] not in cs and i not in taken]
            if any(b["type"] == t for b in bench) or not others:
                continue
            worst = min(others, key=lambda i: (rank[matchup(data, bench[i]["type"], rtype)], -bench[i]["level"]))
            taken.add(worst)
            out.append((worst, t))
    return out


def squad(data, pos, how):
    """The position's squad, or a counters variant. A swapped slot gets the new element's default
    creature at the same level. Battles take a creature's element from its model, so a swap also
    changes how strong the creature is; the *_element conditions keep the player's creature and
    count it as the new element, and a variant against as_is measures the element alone."""
    bench = [dict(b) for b in pos["bench"]]
    rtype = stage_type(data, pos["stage"])
    if how == "as_is" or not rtype:
        return bench
    for i, t in _swaps(data, bench, rtype, how.removesuffix("_element")):
        if how.endswith("_element"):
            bench[i]["element"] = t
        else:
            bench[i].update(model=data["defaults"][t], type=t)
    return bench


COUNTER_CONDITIONS = ("as_is", "no_counters", "no_counters_element", "full_counters", "full_counters_element")


def make_jobs(data, positions, plan, n_seeds, conditions=None):
    """Jobs for a plan; `conditions` keeps only those of the plan's conditions."""
    if plan == "natural":
        conds = [("natural", None, "as_is")]
    elif plan == "modifiers":
        conds = [("none", [], "as_is")] + [(m, [m], "as_is") for m in data["modifiers"]]
    elif plan == "counters":
        conds = [(c, [], c) for c in COUNTER_CONDITIONS]
    if conditions is not None and plan != "own-seed":
        conds = [c for c in conds if c[0] in conditions]
    jobs = []
    for pos in positions:
        base = {"stage": pos["stage"], "tier": pos["tier"], "mastery": pos["mastery"]}
        if plan == "own-seed":
            for a in pos["attempts"]:
                if a.get("seed") and a["outcome"] != "incomplete":
                    jobs.append({**base, "id": f'{pos["id"]}|own:{a.get("run", "bot")[:8]}|{a["seed"]}',
                                 "seed": a["seed"], "bench": pos["bench"], "mutators": None, "waves": a.get("wave_list")})
            continue
        for name, mutators, how in conds:
            bench = squad(data, pos, how)
            # A swap that changes nothing (no counter to remove, none missing) would replay as_is.
            if how != "as_is" and not _swaps(data, pos["bench"], stage_type(data, pos["stage"]), how.removesuffix("_element")):
                continue
            for seed in fixed_seeds(n_seeds):
                jobs.append({**base, "id": f'{pos["id"]}|{name}|{seed}', "seed": seed, "bench": bench, "mutators": mutators})
    return jobs


def _lines(path):
    try:
        with open(path) as f:
            return sum(1 for _ in f)
    except OSError:
        return 0


def run_jobs(jobs, workers, godot, bot_every):
    """Plays the jobs in `workers` Godot processes and returns their results."""
    shards = [jobs[i::workers] for i in range(workers)]
    results = []
    with tempfile.TemporaryDirectory() as tmp:
        procs = []
        for i, shard in enumerate(s for s in shards if s):
            jobs_file, out_file, err_file = (Path(tmp) / f"{name}{i}.jsonl" for name in ("jobs", "out", "err"))
            jobs_file.write_text("".join(json.dumps(j) + "\n" for j in shard))
            cmd = [godot, "--headless", "--path", str(ROOT), "--script", "tools/balance/lab.gd", "--",
                   f"--jobs={jobs_file}", f"--out={out_file}", f"--bot-every={bot_every}"]
            with open(err_file, "w") as err:
                procs.append((subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=err), out_file, err_file))
        started, last = time.time(), 0.0
        while any(p.poll() is None for p, _, _ in procs):
            time.sleep(2)
            if time.time() - last >= 60:
                last = time.time()
                done = sum(_lines(o) for _, o, _ in procs)
                print(f"  {done}/{len(jobs)} battles, {time.time() - started:.0f}s", flush=True)
        for p, out_file, err_file in procs:
            if p.returncode != 0:
                raise SystemExit(f"lab.gd exited {p.returncode}:\n{err_file.read_text()[-2000:]}")
            results += [json.loads(l) for l in out_file.read_text().splitlines() if l.strip()]
    return results


def play(data, positions, plan, n_seeds, out, workers=4, godot="godot", bot_every=6, conditions=None):
    """Plays a plan over the positions, writes one result line per battle to `out` and returns them."""
    jobs = make_jobs(data, positions, plan, n_seeds, conditions)
    print(f"{plan}: {len(jobs)} battles over {len(positions)} positions, {workers} processes", flush=True)
    started = time.time()
    results = run_jobs(jobs, workers, godot, bot_every)
    meta = {j["id"]: j for j in jobs}
    with open(out, "w") as f:
        for res in results:
            pid, cond, seed = res["id"].split("|")
            res.update(position=pid, condition=cond, seed=int(seed), stage=meta[res["id"]]["stage"],
                       tier=meta[res["id"]]["tier"], plan=plan, bot_every=bot_every)
            f.write(json.dumps(res) + "\n")
    print(f"{len(results)} results in {time.time() - started:.0f}s -> {out}", flush=True)
    return results


# --- report -------------------------------------------------------------------

def core_left(r):
    return r["core"] / r["core_max"] if r["win"] else 0.0


def _pct(x):
    return f"{100 * x:3.0f}%"


def _summary(rs):
    n = len(rs)
    wins = sum(r["win"] for r in rs)
    leaks = [r["first_leak"] for r in rs if r["first_leak"]]
    return {"n": n, "win": wins / n if n else 0.0, "core": sum(core_left(r) for r in rs) / n if n else 0.0,
            "flawless": sum(r["win"] and r["core"] >= r["core_max"] for r in rs) / n if n else 0.0,
            "leak": statistics.median(leaks) if leaks else None}


def swing(rs):
    """Median over positions of the standard deviation of core left across the position's seeds: how
    far the waves, modifiers and card offers a seed brings move the same squad's result. Unlike a
    range, it doesn't grow with the number of seeds. None with a single seed per position."""
    by_pos = defaultdict(list)
    for r in rs:
        by_pos[r["position"]].append(core_left(r))
    spreads = [statistics.pstdev(v) for v in by_pos.values() if len(v) > 1]
    return statistics.median(spreads) if spreads else None


def _swing(rs):
    s = swing(rs)
    return "-" if s is None else _pct(s)


def _record(pos):
    c = Counter(a["outcome"] for a in pos.get("attempts", []))
    return f'{c["win"]}W {c["loss"]}L {c["quit"]}Q' if pos.get("source") == "real" else ("bot won" if c["win"] else "bot lost")


def _squad_text(data, pos):
    lv = [b["level"] for b in pos["bench"]]
    rtype = stage_type(data, pos["stage"])
    have = {b["type"] for b in pos["bench"]} & set(counters(data, rtype))
    return f'L{min(lv)}-{max(lv)} x{len(lv)} counters {len(have)}/{len(counters(data, rtype))}'


def report(args):
    data = load_data()
    results = [json.loads(l) for f in args.results for l in Path(f).read_text().splitlines() if l.strip()]
    errors = [r for r in results if "error" in r]
    results = [r for r in results if "error" not in r]
    positions = {p["id"]: p for f in (args.positions or []) for p in json.loads(Path(f).read_text())}
    order = {s: i for i, s in enumerate(data["stages"])}
    print(f"{len(results)} battles" + (f", {len(errors)} errors: {errors[:3]}" if errors else ""))
    timeouts = [r["id"] for r in results if r.get("timeout")]
    if timeouts:
        print(f"  {len(timeouts)} battles hit the tick limit: {timeouts[:5]}")

    by_cond = defaultdict(list)
    for r in results:
        by_cond[r["condition"]].append(r)
    base_cond = "natural" if "natural" in by_cond else "none" if "none" in by_cond else "as_is" if "as_is" in by_cond else None

    if base_cond:
        base = by_cond[base_cond]
        print(f"\nBY STAGE ({base_cond}; core = share of the reactor left, 0 on a loss; swing = median standard deviation of"
              " core over each position's seeds; leak = median wave of the first leak)")
        print(f'{"stage":7} {"tiers":7} {"pos":>3} {"battles":>7} {"bot win":>7} {"core":>5} {"swing":>5} {"flawless":>8} {"leak":>4}  players')
        stage_rows = defaultdict(list)
        for r in base:
            stage_rows[r["stage"]].append(r)
        for st in sorted(stage_rows, key=lambda s: order.get(s, 999)):
            rs = stage_rows[st]
            s = _summary(rs)
            pids = sorted({r["position"] for r in rs})
            tiers = sorted({r["tier"] for r in rs})
            players = Counter(a["outcome"] for p in pids for a in positions.get(p, {}).get("attempts", [])
                              if positions.get(p, {}).get("source") == "real")
            ptext = f'{players["win"]}W {players["loss"]}L {players["quit"]}Q' if players else ""
            print(f'{st:7} {",".join(map(str, tiers)):7} {len(pids):>3} {s["n"]:>7} {_pct(s["win"]):>7} {_pct(s["core"]):>5} '
                  f'{_swing(rs):>5} {_pct(s["flawless"]):>8} {s["leak"] or "-":>4}  {ptext}')

        if args.positions_detail:
            print(f"\nBY POSITION ({base_cond})")
            pos_rows = defaultdict(list)
            for r in base:
                pos_rows[r["position"]].append(r)
            for pid in sorted(pos_rows, key=lambda p: (order.get(pos_rows[p][0]["stage"], 999), p)):
                rs, pos = pos_rows[pid], positions.get(pid, {})
                s = _summary(rs)
                mods = Counter(m for r in rs for m in r["mutators"])
                print(f'{pid:24} tier {rs[0]["tier"]} {_squad_text(data, pos) if pos else "":28} bot {sum(r["win"] for r in rs)}/{len(rs)} '
                      f'core {_pct(s["core"])} leak {s["leak"] or "-"}  {_record(pos) if pos else ""}  rolled {dict(mods) if mods else "-"}')

    if "none" in by_cond and len(by_cond) > 2:
        print("\nMODIFIERS (each forced alone, paired with no modifier on the same positions and seeds)")
        print(f'{"modifier":10} {"bot win":>7} {"change":>7} {"core":>5} {"change":>7} {"wins lost":>9} {"wins gained":>11}')
        none = {(r["position"], r["seed"]): r for r in by_cond["none"]}
        s0 = _summary(by_cond["none"])
        print(f'{"none":10} {_pct(s0["win"]):>7} {"":>7} {_pct(s0["core"]):>5}')
        rows = []
        for cond, rs in by_cond.items():
            if cond in ("none", "natural") or cond not in data["modifiers"]:
                continue
            s = _summary(rs)
            lost = sum(1 for r in rs if not r["win"] and none.get((r["position"], r["seed"]), {}).get("win"))
            gained = sum(1 for r in rs if r["win"] and not none.get((r["position"], r["seed"]), {"win": True})["win"])
            rows.append((s["win"] - s0["win"], cond, s, lost, gained))
        for dw, cond, s, lost, gained in sorted(rows):
            print(f'{cond:10} {_pct(s["win"]):>7} {100 * dw:+6.0f}% {_pct(s["core"]):>5} {100 * (s["core"] - s0["core"]):+6.0f}% {lost:>9} {gained:>11}')

    if {"no_counters", "full_counters"} & set(by_cond):
        print("\nCOUNTER ELEMENTS (no modifier; paired on the same positions and seeds where the swap changed the squad)")
        print(f'{"":48} {"pos":>3} {"battles":>7} {"bot win":>13} {"core":>11} {"wins lost":>9} {"gained":>6}')
        keyed = {c: {(r["position"], r["seed"]): r for r in rs} for c, rs in by_cond.items()}
        for label, before, after in (("remove counters: element only", "as_is", "no_counters_element"),
                                     ("remove counters: element and default creature", "as_is", "no_counters"),
                                     ("complete counters: element only", "as_is", "full_counters_element"),
                                     ("complete counters: element and default creature", "as_is", "full_counters")):
            pairs = [(b, keyed[after][k]) for k, b in keyed.get(before, {}).items() if k in keyed.get(after, {})]
            if not pairs:
                continue
            wb, wa = (sum(x["win"] for x in side) / len(pairs) for side in zip(*pairs))
            cb, ca = (sum(core_left(x) for x in side) / len(pairs) for side in zip(*pairs))
            lost = sum(b["win"] and not a["win"] for b, a in pairs)
            gained = sum(a["win"] and not b["win"] for b, a in pairs)
            print(f'{label:48} {len({b["position"] for b, _ in pairs}):>3} {len(pairs):>7} {_pct(wb):>5} -> {_pct(wa):>4} '
                  f'{_pct(cb):>4} -> {_pct(ca):>4} {lost:>9} {gained:>6}')

    own = [r for r in results if r["condition"].startswith("own:")]
    if own:
        print("\nCALIBRATION: the bot on each uploaded attempt's own seed, against what the player did")
        attempts = {}
        for p in positions.values():
            for a in p.get("attempts", []):
                if a.get("run"):
                    attempts[(p["id"], a["run"][:8])] = a
        # A seed only reproduces the player's battle while wave generation is unchanged since the
        # attempt; after a change the bot plays other waves, so those attempts are listed apart.
        tables = {True: defaultdict(Counter), False: defaultdict(Counter)}
        same_roll = 0
        for r in own:
            a = attempts.get((r["position"], r["condition"][4:]))
            if a is None:
                continue
            tables[bool(r.get("same_waves"))][a["outcome"]]["bot win" if r["win"] else "bot loss"] += 1
            same_roll += sorted(a["mutators"]) == sorted(r["mutators"])
        for same, label in ((True, "the same waves the player had"), (False, "waves changed since the attempt (not like for like)")):
            table = tables[same]
            n = sum(sum(c.values()) for c in table.values())
            if not n:
                continue
            agree = sum(c["bot win"] if o == "win" else c["bot loss"] for o, c in table.items())
            print(f"  {label}: {n} attempts, the bot's result matched the player's (a win, or a loss or quit) on {agree}")
            for outcome in ("win", "loss", "quit"):
                c = table[outcome]
                print(f'    player {outcome:5} {sum(c.values()):3} attempts: bot won {c["bot win"]}, lost {c["bot loss"]}')
        print(f"  {same_roll}/{len(own)} attempts rolled the same modifiers today as when played")
        nat = defaultdict(list)
        for r in by_cond.get("natural", []):
            nat[r["position"]].append(r["win"])
        if nat:
            print("  bot win rate over the fixed seeds, by how the player's first attempt from that position went:")
            groups = defaultdict(list)
            for pid, wins in nat.items():
                p = positions.get(pid, {})
                if p.get("source") == "real" and p.get("attempts"):
                    groups[p["attempts"][0]["outcome"]].append(sum(wins) / len(wins))
            for k, v in sorted(groups.items()):
                print(f"    first attempt {k:10} {len(v):3} positions, bot wins {_pct(sum(v) / len(v))} on average")

    if args.compare:
        before = {}
        for f in args.compare:
            for l in Path(f).read_text().splitlines():
                if l.strip():
                    r = json.loads(l)
                    before[r["id"]] = r
        paired = [(before[r["id"]], r) for r in results if r["id"] in before]
        print(f"\nCOMPARE: {len(paired)} paired battles (same position, condition and seed)")
        per = defaultdict(list)
        for b, a in paired:
            per[a["stage"]].append((b, a))
        print(f'{"stage":7} {"battles":>7} {"win before":>10} {"after":>6} {"core before":>11} {"after":>6}')
        for st in sorted(per, key=lambda s: order.get(s, 999)):
            ps = per[st]
            wb = sum(b["win"] for b, _ in ps) / len(ps)
            wa = sum(a["win"] for _, a in ps) / len(ps)
            cb = sum(core_left(b) for b, _ in ps) / len(ps)
            ca = sum(core_left(a) for _, a in ps) / len(ps)
            print(f"{st:7} {len(ps):>7} {_pct(wb):>10} {_pct(wa):>6} {_pct(cb):>11} {_pct(ca):>6}")


# --- check --------------------------------------------------------------------

# The plans the targets are measured on; counters needs only the squads missing a counter, as picked
# and with the missing counter's element.
CHECK_PLANS = (("natural", None), ("modifiers", None), ("counters", ("as_is", "full_counters_element")))


def _points(x):
    """Whole percentage points, as the report prints them, so a target reads the same numbers."""
    return round(100 * x)


def _paired(rs, before, after):
    """(before, after) results of the same position and seed."""
    base = {(r["position"], r["seed"]): r for r in rs if r["condition"] == before}
    return [(base[(r["position"], r["seed"])], r) for r in rs
            if r["condition"] == after and (r["position"], r["seed"]) in base]


def _change(pairs, measure):
    return sum(measure(a) - measure(b) for b, a in pairs) / len(pairs)


def check(args):
    """Plays or reads the check battles and tests them against the targets. Returns the exit code:
    0 when every target holds, 1 when one fails, 2 when saved results are missing battles."""
    data = load_data()
    targets = json.loads(args.targets.read_text())
    positions = json.loads((ROOT / targets["positions"]).read_text())
    results = {}
    missing_counter = [p for p in positions if stage_type(data, p["stage"])
                       and _swaps(data, p["bench"], stage_type(data, p["stage"]), "full_counters")]
    for plan, conds in CHECK_PLANS:
        seeds = int(targets["seeds"][plan])
        squads = missing_counter if plan == "counters" else positions
        if args.out:
            args.out.mkdir(parents=True, exist_ok=True)
            got = play(data, squads, plan, seeds, args.out / f"{plan}.jsonl", args.workers, args.godot, conditions=conds)
        else:
            path = args.results / f"{plan}.jsonl"
            got = [json.loads(l) for l in path.read_text().splitlines() if l.strip()] if path.exists() else []
        expected = {j["id"] for j in make_jobs(data, squads, plan, seeds, conds)}
        results[plan] = [r for r in got if r["id"] in expected and "error" not in r]
        missing = len(expected) - len({r["id"] for r in results[plan]})
        if missing:
            print(f"LAB CHECK: {plan} is missing {missing} of {len(expected)} battles; play them with --out")
            return 2
    hashes = sorted({str(r.get("data_hash", "unknown")) for rs in results.values() for r in rs})
    print(f"\nLAB CHECK: {len(positions)} squads from {targets['positions']}, data {', '.join(hashes)}")
    failed = 0

    def verdict(ok, text, detail):
        nonlocal failed
        failed += not ok
        print(f"  {'PASS' if ok else 'FAIL'}  {text}: {detail}")

    order = {s: i for i, s in enumerate(data["stages"])}
    stages = defaultdict(list)
    for r in results["natural"]:
        stages[r["stage"]].append(r)

    cap = int(targets["swing_max"])
    spread = {st: swing(rs) for st, rs in stages.items()}
    swings = sorted(((st, _points(v)) for st, v in spread.items() if v is not None),
                    key=lambda x: (-x[1], order.get(x[0], 999)))
    over = [f"{st} {v}" for st, v in swings if v > cap]
    verdict(not over, f"swing at most {cap} on every stage",
            ", ".join(over) if over else f"highest {swings[0][0]} {swings[0][1]}")

    floor = int(targets["stage_win_min"])
    skip = targets.get("stage_win_except", {})
    wins = sorted(((st, _points(_summary(rs)["win"])) for st, rs in stages.items() if st not in skip),
                  key=lambda x: (x[1], order.get(x[0], 999)))
    under = [f"{st} {v}%" for st, v in wins if v < floor]
    verdict(not under, f"bot wins at least {floor}% on every stage" + (f" except {', '.join(sorted(skip))}" if skip else ""),
            ", ".join(under) if under else f"lowest {wins[0][0]} {wins[0][1]}%")

    win_cap, core_cap = int(targets["modifier_win_change_max"]), int(targets["modifier_core_change_max"])
    rows, worst = [], (0, "")
    for m in data["modifiers"]:
        pairs = _paired(results["modifiers"], "none", m)
        dw, dc = _points(_change(pairs, lambda r: r["win"])), _points(_change(pairs, core_left))
        name = data["modifier_names"].get(m, m)
        if abs(dw) > win_cap:
            rows.append(f"{name} wins {dw:+d}")
        if abs(dc) > core_cap:
            rows.append(f"{name} reactor {dc:+d}")
        worst = max(worst, (abs(dw), f"{name} wins {dw:+d}"), (abs(dc), f"{name} reactor {dc:+d}"))
    verdict(not rows, f"each modifier within {win_cap} points of bot wins and {core_cap} of reactor left",
            ", ".join(rows) if rows else f"largest {worst[1]}")

    gain_cap = int(targets["counter_win_gain_max"])
    pairs = _paired(results["counters"], "as_is", "full_counters_element")
    before = _points(sum(b["win"] for b, _ in pairs) / len(pairs))
    after = _points(sum(a["win"] for _, a in pairs) / len(pairs))
    gain = _points(_change(pairs, lambda r: r["win"]))
    verdict(gain <= gain_cap, f"completing counters adds at most {gain_cap} points of bot wins",
            f"{gain:+d} ({before}% to {after}% over {len({b['position'] for b, _ in pairs})} squads)")

    print(f"LAB CHECK: {failed} of 4 targets failed" if failed else "LAB CHECK: all 4 targets hold")
    return 1 if failed else 0


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("positions", help="Build starting positions from run logs and campaign-bot dumps")
    p.add_argument("--logs", nargs="*", default=[], help="Directories of run logs (tools/web/logs.py --dump)")
    p.add_argument("--campaign", nargs="*", default=[], help="autotest --test=campaign --positions=FILE outputs")
    p.add_argument("--out", required=True, type=Path)
    r = sub.add_parser("run", help="Play a plan over the positions")
    r.add_argument("--positions", required=True, type=Path)
    r.add_argument("--plan", required=True, choices=PLANS)
    r.add_argument("--seeds", type=int, default=8, help="Fixed seeds per position and condition (not own-seed)")
    r.add_argument("--source", choices=("real", "campaign"), help="Only positions from this source")
    r.add_argument("--stage", nargs="*", help="Only these stages")
    r.add_argument("--workers", type=int, default=4)
    r.add_argument("--godot", default="godot")
    r.add_argument("--bot-every", type=int, default=6, help="Ticks between bot decisions (60 a second); slower plays more like a person")
    r.add_argument("--out", required=True, type=Path)
    q = sub.add_parser("report", help="Summarise result files")
    q.add_argument("results", nargs="+")
    q.add_argument("--positions", nargs="*", help="Positions files, for squads and player records")
    q.add_argument("--positions-detail", action="store_true", help="Also list every position")
    q.add_argument("--compare", nargs="*", help="Earlier results of the same jobs to compare with")
    c = sub.add_parser("check", help="Test the difficulty targets in tools/balance/targets.json; exits 1 if one fails")
    where = c.add_mutually_exclusive_group(required=True)
    where.add_argument("--out", type=Path, help="Play the check battles (about 35 minutes with 4 processes) and save them here")
    where.add_argument("--results", type=Path, help="Test the battles an earlier check saved here, without playing")
    c.add_argument("--targets", type=Path, default=ROOT / "tools/balance/targets.json")
    c.add_argument("--workers", type=int, default=4)
    c.add_argument("--godot", default="godot")
    args = ap.parse_args()

    if args.cmd == "positions":
        data = load_data()
        positions = positions_from_logs(data, args.logs) + positions_from_campaign(args.campaign)
        args.out.write_text(json.dumps(positions, indent=1) + "\n")
        real = [p for p in positions if p["source"] == "real"]
        print(f"{len(positions)} positions: {len(real)} from {sum(len(p['attempts']) for p in real)} uploaded attempts, "
              f"{len(positions) - len(real)} from campaign-bot runs")
    elif args.cmd == "run":
        data = load_data()
        positions = json.loads(args.positions.read_text())
        positions = [p for p in positions if (not args.source or p["source"] == args.source)
                     and (not args.stage or p["stage"] in args.stage)]
        play(data, positions, args.plan, args.seeds, args.out, args.workers, args.godot, args.bot_every)
    elif args.cmd == "check":
        raise SystemExit(check(args))
    else:
        report(args)


if __name__ == "__main__":
    main()
