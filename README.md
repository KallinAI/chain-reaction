# Chain Reaction

*A Chemicality game*

[Play Chain Reaction](https://vanillak.games/chain-reaction/) in your browser. Choose a direction, assemble an elemental squad, recover eight cores and defend the Beacon. This standalone tower defense game has 48 regional stages and a final defense.

## Play

- Name your first three creatures. Pick a region and choose up to eight creatures for your squad. Finish that region’s six defenses to choose another. Previous victories stay open for replay.
- Every launch, retry and replay is free. Drag creatures onto open ground next to the path. Spend Charge on deployment, upgrades and abilities during battle. Use Space for the next wave, Q for the selected creature’s ability, F for game speed and P to pause.
- Beat the Warden for the region’s core. Earn mastery against the Behemoth. When all eight regions are secure, hold the Beacon.
- Each campaign win draws a random eligible creature you don’t already own, while any remain. Name it or let it go. Replaying a stage can bring another encounter. The Guide lets you spend 300 local salvage for an extra encounter.
- Local Common and Uncommon builds appear after one and two distinct clears in that region. Roaming Rare and Legendary builds become eligible after three and six. A full pool uses relative weights of 60, 28, 10 and 2. Species already owned or waiting for a decision are excluded.
- After your first clear, Daily Defense offers a fixed stage, squad and conditions for the UTC day. It keeps your best score without changing your campaign.

[Chemicality](https://vanillak.games/chemicality/) is the story shooter. Your VanillaK login and username work in both games. Saves, companions, scores and sync codes are separate. Each game starts fresh.

## Development

Open `project.godot` with Godot 4.7.2 or run `godot --path .`. Chain Reaction builds and plays independently.

```sh
godot --headless --import
python3 tools/test.py unit creatures ui
python3 tools/test.py campaign
python3 tools/web/build.py
```

`scripts/game.gd` manages the campaign. `scripts/battle/` implements combat. See `data/stages.json` for the map and `data/economy.json` for recruitment, rewards and Daily Defense. Regenerate portraits with `python3 tools/art/portrait_bounds.py` and preload lists with `python3 tools/performance_resources.py` when their inputs change.

[Bestiary](docs/BESTIARY.md) · [Creature authoring](docs/CREATURES.md) · [Balance testing](docs/BALANCE_LAB.md) · [Web publishing](docs/WEB_DEPLOYMENT.md)
