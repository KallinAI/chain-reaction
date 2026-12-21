import json, os, random, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_stages import snake, second_lane, pads_for, render, path_len

ROOT='/Users/kallin/Documents/towers'
types=json.load(open(ROOT+'/data/types.json'))['types']
d=json.load(open(ROOT+'/data/stages.json'))
regions={r['id']: r for r in d['regions']}
by_id={s['id']: s for s in d['stages']}

TEXT = {
 "n":  [("Brine Pans", "Shallow evaporation pans where the volatile swarms nest.", "Brine Pans. The swarms nest in the evaporation pans. Everything here wants to explode."),
        ("Crystal Shelf", "A shelf of salt crystal over the flats, thick with elites.", "Crystal Shelf. The salt crystals ring when the natives walk on them. I can hear them coming now."),
        ("Sodium Scar", "Two columns march across a burned scar in the salt. Deep territory.", "Sodium Scar. Two columns at once. The squad held both lanes. Barely."),
        ("The White Furnace", "The Behemoth of the Salt Flats waits in the furnace at the region's heart.", "The White Furnace is quiet. Every Alkali machine I own seems to burn a little brighter now.")],
 "ne": [("Limestone Steps", "Terraced limestone; the flare-walkers blind anything that lingers.", "Limestone Steps. My eyes are still ringing from the flashes."),
        ("Flashpoint Ridge", "A narrow ridge where magnesium fires never go out.", "Flashpoint Ridge. Fires that never go out. The machines didn't seem to mind."),
        ("The Bleached Spires", "Two paths wind between towers of bleached rock.", "The Bleached Spires. Two paths, one squad. Placement was everything."),
        ("Magnesium Crown", "The Behemoth of the Cliffs nests in a crown of burning metal.", "Magnesium Crown. The Behemoth went out like a spent flare. Alkaline machines feel lighter, quicker.")],
 "e":  [("Glass Dunes", "Dunes of fused glass. The natives here relay signals to each other.", "Glass Dunes. The natives hum before they move. I've started humming back."),
        ("Signal Wastes", "Broken relay towers still broadcast. Elites answer.", "Signal Wastes. The towers still broadcast something. The beacon is listening."),
        ("The Lattice Array", "A crystalline array split by two approach lanes.", "The Lattice Array. Two lanes of signal-walkers. Arcs kept them from syncing."),
        ("The Mainframe", "The Behemoth of the Barrens guards the planet's oldest signal.", "The Mainframe went silent. My Metalloid machines started transmitting on their own.")],
 "se": [("Soot Basin", "A basin of black soot that smears everything it touches.", "Soot Basin. I will never be clean again."),
        ("Diamond Pits", "Open pits glittering with diamond. The lattice-walkers here are armored.", "Diamond Pits. Armored walkers everywhere. Acid and blasts cracked them open."),
        ("The Black Lattice", "Two lanes crossing a field of graphite pillars.", "The Black Lattice. Graphite pillars, two lanes, and a lot of shrapnel."),
        ("Carbon Throne", "The Behemoth of the Wastes sits on a throne of compressed carbon.", "Carbon Throne. The Behemoth cracked like a geode. Carbon machines cut cleaner now.")],
 "s":  [("Bromine Bog", "A red-brown bog. Every step stings.", "Bromine Bog. My boots dissolved. The machines are fine."),
        ("Chlorine Fens", "Green fog over the fens; the acid-walkers move in packs.", "Chlorine Fens. Packs of acid-walkers in the fog. Alkali blasts turned them to salt."),
        ("The Acid Sea", "Two shores of an acid sea, both of them hostile.", "The Acid Sea. Two shorelines, two lanes. The core held."),
        ("Fluorine Maw", "The Behemoth of the Marsh waits in a maw of fluorine vapor.", "Fluorine Maw. The Behemoth dissolved in its own vapor. Halogen machines bite harder now.")],
 "sw": [("Ember Gullies", "Gullies that glow like embers after dark.", "Ember Gullies. They glow after dark. So do my hands, a little."),
        ("Half-Life Hollow", "A hollow where everything decays except the natives.", "Half-Life Hollow. Everything decays here except the natives."),
        ("The Glowing Deep", "Two descents into the glowing deep.", "The Glowing Deep. Two descents, both glowing. I counted the cores twice."),
        ("Critical Heart", "The Behemoth of the Basin sleeps at the critical heart.", "Critical Heart. The Behemoth went critical and then went quiet. Radioactive machines run hotter.")],
 "w":  [("Argon Meadow", "A meadow of dim violet grass. Quiet, until it isn't.", "Argon Meadow. Quiet, violet, and then suddenly not quiet at all."),
        ("Krypton Glade", "A glade where the light hums at a pitch you can feel.", "Krypton Glade. The light hums. I hum back. The machines seem to like it."),
        ("The Silent Lights", "Two paths through a forest of silent, glowing stalks.", "The Silent Lights. Two paths through the glowing stalks. Not one native got through."),
        ("Xenon Bloom", "The Behemoth of the Fields rises from the brightest bloom on the planet.", "Xenon Bloom. The Behemoth faded with the bloom. Noble beams burn brighter now.")],
 "nw": [("Scrap Gulch", "A gulch full of rusted scrap the natives build themselves from.", "Scrap Gulch. They build themselves out of the scrap. So do I."),
        ("Copper Run", "A long copper-green run, crackling with stray current.", "Copper Run. Stray current everywhere. The Transition machines drank it."),
        ("The Rust Engine", "Two lanes feed a vast rusting engine.", "The Rust Engine. Two lanes feeding one engine. We jammed it."),
        ("Iron Heart", "The Behemoth of the Hollow guards the iron heart of the region.", "Iron Heart. The Behemoth seized up like old machinery. Transition machines hit harder now.")],
}
SUFFIX = ["1b", "2b", "3", "3b"]
RING = {"1b": 1, "2b": 2, "3": 3, "3b": 3}
WAVES = {"1b": "ring1", "2b": "ring2", "3": "ring3", "3b": "ring3"}
LEN = {"1b": (55, 75), "2b": (50, 66), "3": (44, 58), "3b": (40, 54)}
HP = {"1b": 0.1, "2b": 1.4, "3": 1.55, "3b": 1.7}
BOSS = {"2b": "titan", "3": "warden"}


new = []
for rid in ["n", "ne", "e", "se", "s", "sw", "w", "nw"]:
    for k, suf in enumerate(SUFFIX):
        sid = rid + suf
        rng = random.Random(sid)
        lo, hi = LEN[suf]
        lanes = suf in ("3", "3b")
        best = None
        for attempt in range(4000):
            p = snake(rng, lo, hi)
            if not p:
                continue
            paths = [p]
            if lanes:
                l2 = second_lane(rng, p)
                if not l2:
                    continue
                paths.append(l2)
            pads = pads_for(paths, 13 if lanes else 12)
            if len(pads) < (12 if lanes else 11):
                continue
            turns = len(p) - 2
            score = turns * 3 + len(pads)
            if best is None or score > best[0]:
                best = (score, paths, pads)
            if attempt > 400 and best:
                break
        assert best, sid
        _, paths, pads = best
        name, blurb, _ = TEXT[rid][k]
        base = by_id[rid + "1"]["hp_mult"] if suf == "1b" else 0
        s = {"id": sid, "region": rid, "ring": RING[suf], "name": name, "waves": WAVES[suf],
             "hp_mult": round(base + HP[suf], 2) if suf == "1b" else HP[suf], "blurb": blurb,
             "path": paths[0]}
        if lanes:
            s["extra_paths"] = paths[1:]
        if suf in BOSS:
            s["boss"] = BOSS[suf]
        if suf == "3b":
            s["mastery"] = True
        new.append(s)

# Existing stages: unlock chain, ring-2 HP (difficulty comes from stage settings and the region wave set).
order = {}
for rid in regions:
    chain = [rid + "1", rid + "1b", rid + "2", rid + "2b", rid + "3", rid + "3b"]
    for a, b in zip(chain, chain[1:]):
        order[b] = a
for s in d['stages']:
    if s['id'] == 'beacon':
        continue
    if s['ring'] == 2:
        s['hp_mult'] = 1.3
for s in d['stages'] + new:
    if s['id'] in order:
        s['requires'] = order[s['id']]

ids = {s['id'] for s in d['stages']}
d['stages'] = [s for s in d['stages'] if s['id'] != 'beacon'] + [s for s in new if s['id'] not in ids] + [s for s in d['stages'] if s['id'] == 'beacon']
for s in new[:2] + new[2:4] + new[30:32]:
    print("==", s['id'], s['name'], "len", path_len(s['path']), "lanes", 1 + len(s.get('extra_paths', [])))
    print(render([s['path']] + s.get('extra_paths', [])))
txt = json.dumps(d, indent=2)
txt = re.sub(r'\[\s+(-?\d+),\s+(-?\d+)\s+\]', r'[\1, \2]', txt)
txt = re.sub(r'\[\s+(\d+),\s+"(\w+)"\s+\]', r'[\1, "\2"]', txt)
txt = re.sub(r'"(path)": \[\s+((?:\[[^\[\]]+\],?\s*)+)\]', lambda m: '"%s": [%s]' % (m.group(1), re.sub(r'\s+', ' ', m.group(2)).strip()), txt)
txt = re.sub(r'"extra_paths": \[\s+\[\s+((?:\[-?\d+, -?\d+\],?\s*)+)\]\s+\]', lambda m: '"extra_paths": [[%s]]' % re.sub(r'\s+', ' ', m.group(1)).strip(), txt)
open(ROOT + '/data/stages.json', 'w').write(txt + "\n")
print(len(d['stages']), "stages total")
