# Designing creatures

Every creature is one JSON file in `data/creatures/`. The file name is the creature's id
(`data/creatures/K.json` has `"id": "K"`). Files starting with `_` are ignored, so
`_TEMPLATE.json` is a safe starting point.

[The element roster](../data/elements.json) lists all 118 species in atomic-number order with
their symbol, board class, rarity, and combat role. Each entry's `models` list points to its
playable builds. The first build supplies the element's default presentation in the field guide.
Carbon has four builds: Sootling, Buckyorb, Needletail, and Crownfang. Each keeps its original
model ID and progress. The save's `element` field stores the actual element symbol.

All 121 builds have painted sprites for every form. The original 32 builds use drawn attack cels.
The 89 expansion builds animate their painted sprites with the game's deforming mesh. Use the development squad to try any build in combat:

```sh
godot --path . -- --screen=stage --squad=Al,Tc,Og
```

See the [bestiary](BESTIARY.md) for creature kits and the [artwork notes](../assets/art/CREATURES.md)
for atlas layouts. Element names and atomic numbers follow the [IUPAC periodic table](https://iupac.org/what-we-do/periodic-table-of-elements/).

## Workflow

1. Copy `data/creatures/_TEMPLATE.json` to `data/creatures/<ID>.json` and set `"id"` to `<ID>`.
2. Author the kit and link its ID in the element's `models` list in `data/elements.json`. Use the
   entry's board class and, for the primary build, its rarity.
3. Check it: `python3 tools/test.py creatures --creature=<ID>`. This validates the file, then fights
   with it at level 5 with each available capstone and fires its active. Problems print as
   `file: path: message`, for example
   `res://data/creatures/K.json: attack.effects[0].radius: must be a number`.
4. For combat development, use `--screen=stage --squad=<ID>` or provide up to a full squad of
   comma-separated IDs. Recruitment uses the local class and the rarity gates in `data/economy.json`.
   Starters come from `data/machines.json`.

The game also prints validation problems when it starts (in the Godot output). An invalid file is
skipped, and a save that owns it falls back to its class's first creature.

## What the class decides, and what the creature decides

The **class** (`"class"`) sets the creature's board interactions:

- its color
- the type chart (who it is strong or weak against)
- elemental reactions with other classes
- its home region for Common and Uncommon finds. Rare and Legendary creatures roam
- mastery (+10% damage after the region's Behemoth)
- which class cards the field draft offers

Class themes, from `data/types.json`:

| class | theme | strong vs |
| --- | --- | --- |
| alkali | Burst: unstable shells explode in an area | halogen, carbon |
| alkaline | Flare: bright flashes slow or stun groups | halogen, radioactive |
| transition | Conduct: chain lightning between enemies | metalloid, radioactive |
| metalloid | Signal: support, boosts neighbors, marks targets | alkali, noble |
| carbon | Lattice: shards pierce lines of enemies | transition, alkaline |
| halogen | Corrode: acid shreds armor, damage over time | transition, noble |
| noble | Glow: a beam that ramps up on one target | alkali, alkaline |
| radioactive | Decay: lingering fields, kills spread damage | metalloid, carbon |

The themes are guidance, not rules. Any class can use any delivery and effect.

The **creature** decides everything else: stats, attack, effects, active ability, passives, upgrade
paths and look.

## Top-level keys

| key | required | meaning |
| --- | --- | --- |
| `id` | yes | Matches the file name and the element's model reference. The registry supplies the actual symbol. |
| `class` | yes | One of the 8 classes above. |
| `name` | yes | Display name. |
| `rarity` | yes | `common`, `uncommon`, `rare`, or `legendary`. All gain XP and level up. Rare and Legendary have one form. |
| `desc` | yes | Player-facing description. |
| `look` | no | Painted atlas and procedural fallback parameters (see Look). |
| `stats` | yes | Base numbers (see Stats). |
| `attack` | yes | How it attacks (see Attack). |
| `active` | yes | The ability on its button and the Q key (see Active). |
| `passives` | no | Always-on traits (see Passives). |
| `upgrades` | yes | Two four-tier paths. Use an empty array for a Legendary kit. |
| `evolutions` | no | Four named forms at levels 1, 25, 50 and 75 for Common and Uncommon creatures. |
| `placeholder` | no | `true` marks a stand-in that isn't a finished design. |

Any parameter you leave out uses its default, listed in the tables below.

## Stats

| stat | default | meaning |
| --- | --- | --- |
| `damage` | 10 | Per hit. For beams, damage per second. |
| `rate` | 1.0 | Attacks per second. Ignored by beams. |
| `range` | 70 | Pixels. A map tile is 20 px; the current roster uses 56–124. |
| `crit` | 0 | Extra crit chance on top of the 5% base (0.1 = +10%). |
| `crit_mult` | 2.0 | Crit damage multiplier. |
| `armor_pierce` | false | Hits ignore armor. |

Scaling outside your numbers:

- Levels add damage and range with diminishing returns: +21% damage at Lv 2, +60% at Lv 25, +76% at Lv 50,
  +87% at Lv 75. Range grows +7% by Lv 25 and +11% by Lv 75. `level_damage`, `level_range` and `level_curve` in
  `economy.json` set this.
- Mastery adds +10% damage.
- Every effect that deals damage (DoT, fields, fallout, bursts) scales with the creature's whole
  damage multiplier: level, upgrades, cards, auras and buffs.

For calibration, base enemy HP (before wave growth, stage and wave-set multipliers): crawler 30,
skitter 18 (fast), brute 95 (armor 3), titan 900 (a boss). Armor removes 10% of hit damage per point (max 70%). It doesn't
reduce damage over time.

The [bestiary](BESTIARY.md) lists the current base stats. Damage × rate alone is not a useful
comparison across this roster: pulses hit whole crowds, shards pierce, beams ramp, and support,
damage-over-time, fields, and reactions contribute separately.

## Attack

```json
"attack": {"delivery": "bolt", "speed": 180, "targets": 1, "targeting": "first", "effects": [ ... ]}
```

Every attack has `targets` (default 1: how many enemies it attacks at once; for `line` it is the
number of shards) and `targeting` (`first`, `last`, `strong` or `weak`: the default the player can
change).

### Deliveries

| delivery | parameters (defaults) | behavior |
| --- | --- | --- |
| `bolt` | `speed` 180 | A homing projectile. It always lands. |
| `lob` | `speed` 150 | Thrown where the target will be. It can miss fast or knocked-back enemies, but its splash still lands. |
| `chain` | `jumps` 3, `jump_range` 46, `jump_range_on_shred` 0, `falloff` 0.75 | An instant arc that jumps to the nearest unhit enemy. Each jump deals `falloff` times the previous damage. If a hit removes armor, only its outgoing jump gains `jump_range_on_shred` reach. |
| `beam` | `ramp_rate` 0, `ramp_max` 1, `keep_ramp` 0 | Continuous damage per second. The multiplier climbs by `ramp_rate` per second up to `ramp_max`. With `keep_ramp` 1, switching targets halves the ramp instead of resetting it. |
| `pulse` | none | Hits every enemy in range at once. |
| `line` | `speed` 280, `pierce` 1, `spread` 10, `reach` 1.25 | Straight shards that pass through up to `pierce` enemies. `targets` shards fan out `spread` degrees apart and fly `reach` x range. |

### Effects

Effects ride on the attack. List as many as you like. Each kind acts at one of these moments:

- **Per hit:** on every enemy hit (beams apply these twice a second): `dot`, `slow`, `stun`,
  `shred`, `mark`, `knockback`, `execute`, `bonus`.
- **At impact:** once per attack, where it lands: `splash`, `field`, `cluster`, `nova`, `lance`.
- **On kill:** when this creature kills something: `burst_on_kill`, `charge_on_kill`, `contagion`,
  `fallout`.

| effect | parameters (defaults) | what it does |
| --- | --- | --- |
| `splash` | `radius` 24, `mult` 0.6, `carry_effects` true, `full_ramp_only` false | Other enemies within `radius` of the impact take `mult` x the hit. With `carry_effects`, they also get the per-hit effects. Beams splash continuously; with `full_ramp_only`, only at full ramp. `mult` 0 spreads the effects without damage. |
| `dot` | `dps` 4, `time` 3, `stacks` 1, `kind` "acid" | Damage over time. With `stacks` > 1, repeat hits stack up to that many times. `kind` is acid, burn, rad or fire (looks only). |
| `slow` | `amount` 0.3, `time` 1.5 | Slows by `amount` (0.3 = 30%). Bosses never drop below 40% speed. |
| `stun` | `time` 0.5 | Stops the enemy. Bosses are stunned for 40% as long. |
| `shred` | `armor` 1 | Permanently removes armor. |
| `mark` | `amount` 0.15, `time` 3, `spread` 0 | The enemy takes +`amount` damage from everyone. `spread` also marks that many neighbors. |
| `tracer` | `amount` 0.15, `time` 2 | Marks a target for increased damage taken. Direct hits from allied creatures refresh the duration. The strongest active mark applies. |
| `knockback` | `distance` 20 | Pushes the enemy back along the path. Elites move half as far; bosses don't move. |
| `execute` | `threshold` 0.1 | Kills non-boss enemies at or below that fraction of max HP. |
| `bonus` | `vs` "elite", `mult` 1.5 | x`mult` hit damage against: elite, boss, armored, shielded, slowed, stunned, marked, burning (has a DoT or stands in a field) or full_hp. |
| `field` | `dps` 5, `time` 3, `radius` 20, `kind` "rad" | Leaves a damaging area at the impact point. |
| `fallout` | `damage` 10, `radius` 26, `field_dps` 0 | Enemies that die inside this creature's fields burst for `damage`, and optionally leave a small field. |
| `burst_on_kill` | `mult` 0.5, `radius` 24, `scale_with_ramp` false | Enemies it kills explode for `mult` times its damage. Enable `scale_with_ramp` to burst only on a kill of its beam focus and multiply damage by the stored ramp. |
| `charge_on_kill` | `amount` 1 | Extra Charge per kill. |
| `contagion` | `range` 40 | When an enemy carrying its DoT dies, the DoT jumps to the nearest enemy. |
| `cluster` | `count` 4, `mult` 0.5, `radius` 18 | Bomblets scatter around the impact, each hitting for `mult` x the hit. |
| `nova` | `mult` 0.7, `radius` 0 | Hits everything around the creature itself (`radius` 0 = its range). Pair with `every`. |
| `lance` | `mult` 0.5 | Beams only: also burns every enemy along the beam's line out to full range. |

Every effect also accepts:

| parameter | default | meaning |
| --- | --- | --- |
| `every` | 0 | Only on every Nth attack (4 = every 4th). 0 = every attack. |
| `chance` | 1.0 | Chance per attack (0.25 = 25%). |
| `primary_only` | false | Per-hit effects apply only to the main target, not to splash, arc jumps or extra beams. |

Example: a sniper that marks, executes, and fires a free nova every 5th shot.

```json
"stats": {"damage": 40, "rate": 0.4, "range": 120, "crit": 0.15, "crit_mult": 2.5},
"attack": {"delivery": "bolt", "speed": 400, "targeting": "strong", "effects": [
  {"type": "mark", "amount": 0.2, "time": 4},
  {"type": "execute", "threshold": 0.12},
  {"type": "nova", "mult": 0.5, "radius": 40, "every": 5}
]}
```

## Active

The ability the player buys with Charge (its button, or Q while selected).

| key | default | meaning |
| --- | --- | --- |
| `name`, `desc` | | Shown on the button and below it. |
| `cost` | 12 | Charge (scaled by stage difficulty like everything else). |
| `cooldown` | 18 | Seconds. |
| `target` | "self" | `self`, `cluster` (the densest group within `radius` of an enemy in range), `all_in_range`, `strongest` or `first`. |
| `radius` | 40 | For `cluster`. |
| `duration` | 6 | How long a `buff` lasts. |
| `effects` | | At least one (below). |

Active effects:

| effect | parameters (defaults) | what it does |
| --- | --- | --- |
| `damage` | `mult` 2.0 | Each target takes `mult` x its damage (can crit). |
| `buff` | `damage` 0, `rate` 0, `range` 0, `jumps` 0, `targets` 0, `ramp_full` false, `aura` 0, `aura_global` false | For `duration` seconds: +damage, +rate and +range (0.5 = +50%), extra arc jumps and targets, an instant full beam ramp, a stronger aura (`aura` 1 = double), or an aura that reaches the whole map. |
| `shards` | `count` 8, `mult` 1.0, `pierce` 3 | A ring of piercing shards from the creature. |
| `field` | the field parameters; `radius` 0 = its range | A damaging area at the center. |
| `splash`, `nova`, `cluster` | their `mult`/`radius` | Area damage at the center (radius 0 = the targeted area). |
| `dot`, `slow`, `stun`, `shred`, `mark`, `knockback`, `execute` | as above | Applied to every target (so not with `target` self). |

Example: a self-buff that doubles its rate and widens its arcs for 6 seconds.

```json
"active": {"name": "Overcharge", "desc": "Double attack rate and +3 arc jumps for 6s.", "cost": 14,
  "cooldown": 22, "target": "self", "duration": 6,
  "effects": [{"type": "buff", "rate": 1.0, "jumps": 3}]}
```

## Passives

| passive | parameters (defaults) | what it does |
| --- | --- | --- |
| `aura` | `radius` 60, `damage` 0, `range` 0, `rate` 0, `crit` 0, `strength` 1.0 | Creatures within `radius` get +damage, +range and +rate (fractions) and +crit chance, all x `strength`. It grows with level on the same curve as damage (+49% at Lv 25, +70% at Lv 75; `level_aura` in `economy.json`). A creature in several auras takes the best of each. Aura creatures share the XP of the damage they boost. |
| `income` | `charge` 3 | Extra Charge each time a wave is cleared while it is deployed (scaled by stage difficulty). |

```json
"passives": [{"type": "aura", "radius": 70, "range": 0.15, "crit": 0.08}]
```

## Upgrades

Author two four-tier paths for Common, Uncommon, and Rare creatures. Legendary creatures use an empty array. During a stage the player can take one path to tier 4 and the
other to tier 2. Each path can set its own tier costs with `"costs": [t1, t2, t3, t4]` next to its
`"name"`; without it, costs come from `data/upgrades.json` (20 / 45 / 90 / 160 Charge). Either way
they scale with stage difficulty.

Keep tier 1 distinctive: it's the first upgrade a player sees, so a new behavior (an added effect,
a changed parameter, an active tweak) reads better than a plain +damage or +range.

```json
{"name": "Overload", "desc": "Capstone: arcs never weaken.", "mods": {"attack.falloff": 0.25},
 "add_effects": [{"type": "stun", "time": 0.3, "primary_only": true}], "add_passives": []}
```

| key | meaning |
| --- | --- |
| `name`, `desc` | Shown on the upgrade button and as its hover text. |
| `mods` | Number changes (see Modifiers). |
| `add_effects` | New attack effects, written like the ones in `attack.effects`. |
| `add_passives` | New passives, written like the ones in `passives`. |

## Modifiers

Upgrades, field-draft cards (`data/cards.json`) and stage conditions (`data/mutators.json`) all
use the same keys:

| key | unit | example |
| --- | --- | --- |
| `damage`, `rate`, `range`, `speed` | percent | `"damage": 0.25` = +25% damage |
| `crit`, `crit_mult`, `targets`, `armor_pierce` | flat | `"targets": 1` = one more target; `"armor_pierce": 1` turns it on |
| `attack.<parameter>` | that parameter's units | `"attack.jumps": 2`, `"attack.pierce": 3`, `"attack.ramp_max": 1` |
| `<effect>.<parameter>` | that parameter's units | `"splash.radius": 8`, `"slow.amount": 0.1`, `"dot.dps": 3`, `"field.time": 2` |
| `aura.<parameter>`, `income.<parameter>` | that parameter's units | `"aura.strength": 0.3`, `"aura.radius": 18` |
| `active.cost`, `active.cooldown`, `active.radius`, `active.duration` | that parameter's units | `"active.cooldown": -5` |

Effect modifiers change every effect of that type the creature has, including effects added by
upgrades and cards and effects in its active. A modifier for an effect the creature doesn't have
does nothing. The field draft only offers a card when someone on the bench can use it.

## Look

Painted creatures use `atlas` and `sprite`. The filename is relative to `assets/art/` (for example
`"creatures-carbon-halogen-v2.png"`). The default grid is four columns by two rows; evolution
sheets set `atlas_columns` to 5 and `atlas_rows` to 4. Keep transparent space around every creature.
Slots advance left to right, then top to bottom. The same selected form is used on the map,
in portraits, and in the roster.

If the atlas is empty or unavailable, the renderer draws the procedural body instead. Keep those
parameters meaningful as a fallback. `size`, `body` (airborne motion), and `glow` also affect the
painted renderer; eyes, legs, horns, tail, pattern, and hue define the procedural appearance.

| key | default | values |
| --- | --- | --- |
| `atlas` | "" | PNG filename in `assets/art/`; empty uses procedural art. |
| `sprite` | 0 | Whole atlas index within the grid. |
| `atlas_columns`, `atlas_rows` | 4, 2 | Atlas grid dimensions. Evolution sheets use 5 × 4. |
| `motion` | "pounce" | pounce, spit, stomp, flutter, coil, weave, bell |
| `windup` | 0.16 | Seconds before attack release, 0.04–0.5; limited to 40% of the attack interval. |
| `attack_reach` | 5 | Visual lunge distance. Does not change combat range. |
| `attack_style` | "spark" | Vector motif in `scripts/creature_fx.gd`; the roster has 32 signatures. |
| `attack_color` | "" | Hex color; empty uses the class color. |
| `foot_y` | 0.8 | Vertical foot position within the atlas cell, as a 0–1 fraction. Anchors the sprite to its shadow. |
| `faces_right` | false | Whether the source art faces right. The renderer mirrors it toward its target. |
| `body` | "orb" | orb, blob, beetle, crawler, serpent, crystal, jelly, bird |
| `size` | 1.0 | 0.6 to 1.5 |
| `eyes` | 2 | 0 to 4 |
| `legs` | 0 | any count; pairs spread outward |
| `spikes` | 0 | spikes along the top |
| `tail` | false | |
| `horns` | 0 | 0, 1 or 2 |
| `pattern` | "none" | none, spots, stripes, rings |
| `hue` | 0 | shifts the class color's hue (-0.1 to 0.1 keeps it recognizable) |
| `glow` | false | a soft halo |

## Evolution

The current level cap is 100 for every rarity. Evolving creatures have four named bodies at levels 1, 25, 50, and 75. Level 100 retains the final form. Form selection uses the saved or live level; do not store a
second evolution counter. The renderer merges a form's `look` into the base `look`.

```json
"evolutions": [
  {"level": 1, "name": "Lodestone", "look": {"atlas": "evolution-transition-v2.png", "atlas_columns": 5, "atlas_rows": 4, "sprite": 0}},
  {"level": 25, "name": "Ironcurl", "look": {"atlas": "evolution-transition-v2.png", "atlas_columns": 5, "atlas_rows": 4, "sprite": 1}},
  {"level": 50, "name": "Magnetail", "look": {"atlas": "evolution-transition-v2.png", "atlas_columns": 5, "atlas_rows": 4, "sprite": 2}},
  {"level": 75, "name": "Lodestar Guard", "look": {"atlas": "evolution-transition-v2.png", "atlas_columns": 5, "atlas_rows": 4, "sprite": 3}}
]
```

Each row of the retained evolution reference atlas is one species. Its first four columns are
used; the old fifth column is unused. The first row uses indices 0–3, the second 5–8, and so on. Leave wide transparent gutters so moving limbs and
linear texture sampling cannot show a neighboring creature. Forms change anatomy, not just
color. Existing stats already scale with level; appearance changes do not add another multiplier.

Rare and Legendary creatures use their base appearance at every level. The same XP curve and
level-based battle stats apply, and their level milestones show the usual level-up feedback.

## Drawn attack animation

All 32 shipped creatures have a top-level `animation` object. New prototypes may omit it. These bypass the previous
whole-image mesh rig and select distinct drawn anatomical poses in combat and portraits.

```json
"animation": {
  "atlas": "attacks/Na-attack-v3.png",
  "scale": 1.3,
  "anchors": [0.833, 0.842, 0.824, 0.833],
  "emitters": [[0.70,0.59], [0.71,0.56], [0.72,0.54], [0.81,0.60], [0.82,0.62], [0.75,0.61], [0.71,0.60], [0.70,0.59]],
  "airborne": false,
  "action": "Throat swells, jaw opens, tongue thrusts; forelegs absorb recoil."
}
```

The atlas has **eight columns and one row per form**. Columns are rest, early
windup, full windup, release, follow-through, recovery, settling and rest. Keep planted feet
registered across poses. Wings, tails, legs and jaws are drawn in different positions; do not
substitute a whole-sprite translation or rotation. Each row's `anchors` value is the vertical
pivot; each cel's `emitters` pair is a normalized point at its mouth, paw, tail or lure. The
optional `emitter_offsets` field supplies one [x,y] registration offset per form. The
renderer mirrors both sprite and emitter when aiming left. Beams follow the current cel's
emitter through the channel loop; projectiles leave the release cel's emitter. Beam creatures
also perform a windup before channeling. Grounded and flying poses share simulation timing.

The complete roster and exact generation prompts are in [the asset notes](../assets/art/attacks/README.md).

## Checklist

- [ ] `id` matches the file name.
- [ ] `class` is right; the theme fits.
- [ ] `stats` differ from the other creatures in the class on at least a couple of axes.
- [ ] Four evolution forms are distinct, and the atlas grid and slots are correct.
- [ ] Attack style and movement fit this species.
- [ ] `desc`, `active.desc` and every tier `desc` say what the numbers do.
- [ ] `python3 tools/test.py creatures --creature=<ID>` passes.
- [ ] Remove `"placeholder": true` if it was a placeholder.
