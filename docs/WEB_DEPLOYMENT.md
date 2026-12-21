# Chain Reaction web release

Build with Godot 4.7.2, the matching export templates and Python 3 with Pillow. Run `python3 tools/web/build.py` here to create `export/web/chain-reaction/`. The build checks portraits, preloads and the Daily Defense score ceiling. It assigns the browser save database to this game alone.

The VanillaK site provides the shared web assets, sign-in and cloud API. From the Chemicality checkout run `python3 tools/web/build.py --defense-export ../chain-reaction/export/web/chain-reaction`, then follow the [site deployment checks](https://github.com/KallinAI/chemicality/blob/main/docs/WEB_DEPLOYMENT.md). The site packages the compiled game. Its own repository contains the stage points for the leaderboard. Update that list when stage IDs, rings or boss categories change.

The published game is [Chain Reaction](https://vanillak.games/chain-reaction/). Browser scores and progress use `/api/v2/chain-reaction`. Optional defense logs go to `/api/chain-reaction/runs`. Use the [site’s log tools](https://github.com/KallinAI/chemicality/blob/main/docs/PLAYTEST_LOGS.md) to retrieve a run and this project to replay it.
