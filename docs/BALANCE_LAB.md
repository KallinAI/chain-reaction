# Defense balance lab

The difficulty lab measures how hard each defense stage is from the squads players actually bring,
what swings a stage between easy and hard, and whether a balance change helped. The defense bot
(`scripts/dev/bot.gd`) plays every battle. Check how it compares with players before reading its
win rate as theirs (the own-seed plan, below).

Run it on the media server. It uses four Godot processes by default: about 4,000 battles an hour
from early-game squads, several times fewer from late-game squads with 8 creatures and 20 waves.

## Positions

A position is a squad at the moment it starts a stage: stage, wave-set tier, each creature's model
and level, and the save's element masteries.

- **Uploaded runs.** `python3 tools/web/logs.py --token-file TOKEN --dump runs/` saves every stored
  browser run (logs are kept 30 days). Uploads from several saves interleave; the lab follows each
  save by its run counter (`R-0001`, `R-0002`...) and rebuilds masteries from wins on mastery
  stages, since logs don't record them. Daily runs are skipped.
- **Campaign bot.** `godot --headless --path . -- --autotest --test=campaign --positions=camp1.jsonl`
  records the squad the campaign bot picks for every attempt, with the bot's result. The lab keeps
  each stage's first try. The campaign bot scavenges far more than players do, so after its first
  region it arrives several times higher in level than uploaded squads at the same stage: use these
  positions to ask whether a strong squad can clear a stage, not how hard it is for players.

```
python3 tools/balance/lab.py positions --logs runs/ --campaign camp1.jsonl camp2.jsonl --out positions.json
```

## Plans

| Plan | Conditions |
| --- | --- |
| `natural` | Each seed rolls the stage's campaign modifiers, as in the game. |
| `modifiers` | No modifier, then each campaign modifier forced on its own. |
| `counters` | No modifier. The squad as picked, without its counter elements, and with its missing counters added (below). |
| `own-seed` | Each uploaded attempt on the seed the player had. Compares the bot with the player. |

A seed only reproduces a player's battle while wave generation is unchanged since the attempt. The
own-seed report checks each attempt's logged waves against today's and lists the like-for-like
attempts apart from the rest; only the first group compares the bot with the player.

`no_counters` gives each counter creature's slot the default creature of a neutral element, at the
same level; `full_counters` puts each missing counter's default creature in place of the
worst-matched creature. A battle takes a creature's element from its model, so a swap also changes
how strong the creature is. Each swap therefore has an `_element` twin that keeps the player's
creature in the slot and only counts it as the new element (its matchups, reactions and mastery),
and the report compares the twin with `as_is` to measure the element alone. Swaps that would change
nothing are skipped.

Seeds are fixed (`--seeds N` uses the first N of one list). The modifier roll has its own random
stream, so a seed generates the same waves under every condition and the conditions compare paired.
After a balance change, rerun the same plan and compare the same battles:

```
python3 tools/balance/lab.py run --positions positions.json --plan natural --seeds 8 --out before.jsonl
# change data/*.json
python3 tools/balance/lab.py run --positions positions.json --plan natural --seeds 8 --out after.jsonl
python3 tools/balance/lab.py report after.jsonl --compare before.jsonl --positions positions.json
```

`--stage ne2 e2` and `--source real|campaign` narrow a run. `report --positions-detail` lists every
position with its squad, counters, bot record and the player's record.

## Reading the report

- **bot win**: share of battles the bot won.
- **core**: share of the reactor left, counting a loss as 0. A stage the bot wins with 10% left is
  as close to a loss as one it wins half the time.
- **swing**: the median, over positions, of the standard deviation of core across the position's
  seeds. A high swing means the same squad gets an easy battle on one seed and a lost one on
  another, from the waves, card offers and modifiers the seed brings.
- **flawless**: battles won without a leak.
- **leak**: median wave of the first leak. Early leaks are when players restart.
- **players**: wins, losses and quits in uploaded attempts from those positions.

The bot decides ten times a second (`run --bot-every 6`, in ticks). On knife-edge stages the cadence
alone can flip a result, which is itself a sign that the stage has no margin.

## Check

`python3 tools/balance/lab.py check --out /tmp/check` plays the battles the difficulty targets are
measured on (about 35 minutes with four processes), saves them in `/tmp/check` and tests them
against `tools/balance/targets.json`. It exits 1 when a target fails. `check --results /tmp/check`
tests saved battles again without playing, for instance after editing a target.

Every check plays the same battles: the 48 squads in `tools/balance/positions.json` (the starting
squads of runs uploaded in December 2026: stage, wave-set tier, creatures, levels and masteries) on
the seeds `targets.json` names. Save a check before a change and one after, and compare them with
`report /tmp/after/natural.jsonl --compare /tmp/before/natural.jsonl`.

| Target | Battles |
| --- | --- |
| Swing at most 20 on every stage | `natural`, 8 seeds |
| Bot wins at least 80% on every stage, except those `stage_win_except` lists with a reason | `natural`, 8 seeds |
| Each modifier within 10 points of the bot's win rate and 15 of reactor left, against no modifier | `modifiers`, 3 seeds |
| Completing counters adds at most 20 points of bot wins, the element alone | `full_counters_element` against `as_is` on the squads missing a counter, 4 seeds |

Values are compared in whole percentage points, as the report prints them. Each result records the
data hash it was played with, and the check prints it, so results saved before a data change stand
out.

## Daily sweep

`godot --headless --path . --script tools/balance/daily_sweep.gd -- --from=2026-12-17 --days=32`
plays each day's daily defense with the squad it issues (about 5 minutes for 32 days).
`--daily='{"opening": 2}'` overrides the `daily` settings in `economy.json` for the sweep, to try a
change before making it.
