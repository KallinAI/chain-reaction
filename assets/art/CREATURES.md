# Creature artwork and evolution

Created with the built-in `image_gen` tool, then copied into this directory. No API key, CLI fallback, or image-processing script was used. The PNGs keep the generated alpha channel; Godot selects regions without rewriting the source image.

## Periodic-table expansion

The [painted expansion atlases](painted/) contain 230 sprites for the 89 expansion builds.
Together with the original 128 forms, the game has 358 painted forms. The expansion adds four
painted stages for each evolving build and one for each Rare and Legendary build. Its sprites
use the same Godot mesh and attack timing as the rest of the game, with per-form orientation
and foot alignment in each creature file.

The [atlas manifest and exact prompts](painted/prompts.json) identify the subjects, layout, and
style references. The art was generated with the built-in ImageGen tool. The final atlases
register each transparent cutout in a 224-pixel cell with a clear gutter. Each cell keeps a transparent background and the source sprite’s painted edges.

## Evolution sheets and runtime animation

The original roster uses 128 forms: four per species at levels 1, 25, 50 and 75. The fifth column in the original reference sheets is retained but unused. Each evolution sheet is 1402 × 1122, with **five columns and four rows**. Each row is one species and each column is one level tier. Indices advance left to right, then top to bottom (0–19). The creature data records the selected atlas, grid, slot, size and foot position.

| Shipped atlas | Species rows |
| --- | --- |
| [evolution-alkali-v2.png](evolution-alkali-v2.png) | Cinderkit · Brineback · Kettlehorn · Sunbelly |
| [evolution-alkaline-v3.png](evolution-alkaline-v3.png) | Chalkshell · Glimmermoth · Rosemane · Bellroot |
| [evolution-transition-v2.png](evolution-transition-v2.png) | Lodestone · Coppercoil · Anvilwing · Auricrow |
| [evolution-metalloid-v3.png](evolution-metalloid-v3.png) | Prismite · Glassweaver · Echohare · Hexcap |
| [evolution-carbon-v2.png](evolution-carbon-v2.png) | Sootling · Needletail · Buckyorb · Crownfang |
| [evolution-halogen-v2.png](evolution-halogen-v2.png) | Mireling · Vipersprig · Bogpuffer · Sporefin |
| [evolution-noble-v2.png](evolution-noble-v2.png) | Lanternray · Dreamdrift · Miragefox · Starwhale |
| [evolution-radioactive-v2.png](evolution-radioactive-v2.png) | Embercap · Glowmoss · Fissioncub · Witherwing |

Source variants remain as versioned files. Wide gutters prevent neighboring sprites from appearing during motion; shipped cell boundaries have maximum alpha 2/255. Foot placement was analyzed from PNG alpha and stored as metadata without rewriting images.

The original 32 builds use 8 × 4 drawn attack sheets and `creature_animation.gd`; see [the animation notes and exact prompts](attacks/README.md). The earlier `creature_motion.gd` mesh remains a fallback for new creatures without animation artwork. `creature_fx.gd` draws 32 signatures, from magnetic scales to spore trails and woven beams. These vectors are native Godot artwork. `evolution.gd` derives the current form from saved or live level. Combat animation follows simulation time, including pause and speed controls.

## Original species artwork

The four-column, two-row sheets below are retained as appearance references and base-look fallbacks. Current portraits, field guides and battlefield creatures use the evolution sheets above.

## Original files and slots

Each sprite atlas is 1774 × 887, in four columns and two rows. Index 0 is top left; indices advance left to right, then along the second row. Each creature's `look.atlas` stores a filename relative to `assets/art/`, and `look.sprite` selects its slot. The original base look blocks reference these sheets; evolution look blocks override them.

| File | Top row: slots 0–3 | Bottom row: slots 4–7 |
| --- | --- | --- |
| [creatures-alkali-alkaline-v1.png](creatures-alkali-alkaline-v1.png) | Cinderkit · Brineback · Kettlehorn · Sunbelly | Chalkshell · Glimmermoth · Rosemane · Bellroot |
| [creatures-transition-metalloid-v1.png](creatures-transition-metalloid-v1.png) | Lodestone · Coppercoil · Anvilwing · Auricrow | Prismite · Glassweaver · Echohare · Hexcap |
| [creatures-carbon-halogen-v2.png](creatures-carbon-halogen-v2.png) | Sootling · Needletail · Buckyorb · Crownfang | Mireling · Vipersprig · Bogpuffer · Sporefin |
| [creatures-noble-radioactive-v1.png](creatures-noble-radioactive-v1.png) | Lanternray · Dreamdrift · Miragefox · Starwhale | Embercap · Glowmoss · Fissioncub · Witherwing |

[title-creatures-v1.png](title-creatures-v1.png) replaces the title scene's foreground cannons with the three starter companions. The prior scene remains in `title-v3.png`.

`creatures-carbon-halogen-v1.png` is the original generation, retained as the extraction source. It had a translucent white background. The shipped v2 was edited with the built-in tool to remove it; its alpha range is 0–255 and its corners are fully transparent.

Creature illustration is paired with a small breathing motion, floating motion for airborne creatures, grounded shadows, elemental halos, and attack recoil in `scripts/art.gd`. The procedural `look` body remains a fallback for creatures without an atlas.

## Exact generation prompts

### creatures-alkali-alkaline-v1.png

```text
Use case: stylized-concept. Asset type: actual transparent sprite atlas for a polished 2D elemental creature defense game. Strict 4 columns by 2 rows, eight equally sized square cells, 2048x1024 wide image. Each creature individually centered in its cell with generous transparent padding of 15 percent on every side, entirely inside its own cell. Consistent slightly overhead orthographic view with front faces visible. Real transparent background outside organic creature silhouettes. No scenery, no platforms, no labels, no lettering, no words, no UI, no frames. These are living magical alien animals, NEVER robots, machines, turrets, equipment or humanoids. Beautiful hand-painted pixel art, chunky readable silhouettes, highly polished indie game bestiary, appealing expressive eyes, sculpted anatomy, subtle material texture, colored emissive features, top-left illumination, dark outlines. Keep the whole animal visible including tails and wings. Rich but readable at 32x32. Every animal has a radically different body silhouette. No franchise references. The positions and descriptions below are mandatory, in reading order.
Top row (warm amber/orange alkali):
1 Cinderkit: tiny amber fox kit, huge ears, black paws, bushy tail tipped with a live ember, playful pointed silhouette.
2 Brineback: squat broad orange toad, pebbled pale salt crusts on its back, inflated glowing amber vocal sac, wide mouth, little feet.
3 Kettlehorn: stocky golden ram, massive curled crystalline horns with little glowing fissures, rocky wool plates, determined face.
4 Sunbelly: plump bright orange axolotl, luminous sun-like belly, six frilled external gills and a curling tail.
Bottom row (ivory/chalk and pale gold alkaline):
5 Chalkshell: little ivory tortoise with thick chalky layered shell and pale turquoise mineral seams, reassuring face.
6 Glimmermoth: delicate cream moth, luminous white-gold eye spots on broad wings, fluffy thorax, feather antennae.
7 Rosemane: elegant pale stag, rose-gold branching crystalline antlers, flowing soft cream mane, long slender legs.
8 Bellroot: stout cream elephant-like creature with drooping bell-shaped flower ears, mossy ivory hide, small trunk and tiny rounded tusks.
```

### creatures-transition-metalloid-v1.png

```text
Use case: stylized-concept. Asset type: actual transparent sprite atlas for a polished 2D elemental creature defense game. Strict 4 columns by 2 rows, eight equally sized square cells, 2048x1024 wide image. Each creature individually centered in its cell with generous transparent padding of 15 percent on every side, entirely inside its own cell. Consistent slightly overhead orthographic view with front faces visible. Real transparent background outside organic creature silhouettes. No scenery, no platforms, no labels, no lettering, no words, no UI, no frames. These are living magical alien animals, NEVER robots, machines, turrets, equipment or humanoids. Beautiful hand-painted pixel art, chunky readable silhouettes, highly polished indie game bestiary, appealing expressive eyes, sculpted anatomy, subtle material texture, colored emissive features, top-left illumination, dark outlines. Keep the whole animal visible including tails and wings. Rich but readable at 32x32. Every animal has a radically different body silhouette. No franchise references. The positions and descriptions below are mandatory, in reading order.
Top row (copper, steel, cobalt and cyan transition animals):
1 Lodestone: compact rust-blue pangolin, overlapping living iron scales, slightly floating magnetic scale fragments, small cyan eyes and curled tail.
2 Coppercoil: long sleek copper ferret coiled in an S pose, cyan lightning running along its fur, pointed ears and long ringed tail.
3 Anvilwing: broad slate-blue beetle-bird hybrid with thick organic armored wings, two horn-like crests, powerful talons and cyan wing tips.
4 Auricrow: sleek black raven with layered living golden feathers, long beak, sparkling blue eyes and a fan-shaped gold tail.
Bottom row (lavender/violet crystalline metalloid animals):
5 Prismite: tiny purple crystal crab with six little legs, one enormous prismatic claw and two bright eyes on short stalks.
6 Glassweaver: elegant lavender spider made of translucent living glass, eight curved legs, faceted abdomen and small bright violet eyes.
7 Echohare: silvery lavender rabbit with enormously tall translucent crystal ears, small round body and luminous purple markings.
8 Hexcap: mysterious violet mushroom-octopus, large broad mushroom cap with geometric spots, four soft curling tentacles, three glowing little eyes.
```

### creatures-carbon-halogen-v1.png

```text
Use case: stylized-concept. Asset type: actual transparent sprite atlas for a polished 2D elemental creature defense game. Strict 4 columns by 2 rows, eight equally sized square cells, 2048x1024 wide image. Each creature individually centered in its cell with generous transparent padding of 15 percent on every side, entirely inside its own cell. Consistent slightly overhead orthographic view with front faces visible. Real transparent background outside organic creature silhouettes. No scenery, no platforms, no labels, no lettering, no words, no UI, no frames. These are living magical alien animals, NEVER robots, machines, turrets, equipment or humanoids. Beautiful hand-painted pixel art, chunky readable silhouettes, highly polished indie game bestiary, appealing expressive eyes, sculpted anatomy, subtle material texture, colored emissive features, top-left illumination, dark outlines. Keep the whole animal visible including tails and wings. Rich but readable at 32x32. Every animal has a radically different body silhouette. No franchise references. The positions and descriptions below are mandatory, in reading order.
Top row (charcoal, silver, graphite and diamond carbon animals):
1 Sootling: round fluffy charcoal kitten with luminous silver eyes, smudgy soot fur, small graphite claws and a smoky curled tail.
2 Needletail: long slender black porcupine with a huge sweep of silver needle quills, tapered muzzle, long pointed tail.
3 Buckyorb: rolling spherical black armadillo with a beautiful pentagonal graphite shell, a tiny peeking face, short feet and warm cyan seams.
4 Crownfang: proud silver snow leopard with jagged clear diamond crown and crystalline fangs, dark paws, long fluffy tail.
Bottom row (acid green, lime and teal halogen animals):
5 Mireling: green tree frog with leaf-shaped ears, a translucent acid-green belly and long sticky toes, friendly alert face.
6 Vipersprig: slender lime green viper with leafy frills behind its head, two pale fangs and a gracefully curled plantlike tail.
7 Bogpuffer: round olive-green pufferfish that floats in air, spiny brown fern fronds, inflated lime belly, little fins and huge expressive eyes.
8 Sporefin: sleek teal newt, fan-shaped mushroom gills, little glowing green spores along its spine, broad paddle tail.
```

### creatures-noble-radioactive-v1.png

```text
Use case: stylized-concept. Asset type: actual transparent sprite atlas for a polished 2D elemental creature defense game. Strict 4 columns by 2 rows, eight equally sized square cells, 2048x1024 wide image. Each creature individually centered in its cell with generous transparent padding of 15 percent on every side, entirely inside its own cell. Consistent slightly overhead orthographic view with front faces visible. Real transparent background outside organic creature silhouettes. No scenery, no platforms, no labels, no lettering, no words, no UI, no frames. These are living magical alien animals, NEVER robots, machines, turrets, equipment or humanoids. Beautiful hand-painted pixel art, chunky readable silhouettes, highly polished indie game bestiary, appealing expressive eyes, sculpted anatomy, subtle material texture, colored emissive features, top-left illumination, dark outlines. Keep the whole animal visible including tails and wings. Rich but readable at 32x32. Every animal has a radically different body silhouette. No franchise references. The positions and descriptions below are mandatory, in reading order.
Top row (magenta, pink, lavender luminous noble animals):
1 Lanternray: small floating magenta manta ray, rounded diamond wing silhouette, a luminous pink lantern lure and a thin curling tail.
2 Dreamdrift: soft pastel pink jellyfish, translucent domed bell, sleepy friendly eyes and long trailing lavender tentacles.
3 Miragefox: elegant violet-magenta fox with three translucent flowing tails, dark purple paws and bright pink luminous eyes.
4 Starwhale: small magnificent midnight-purple cosmic whale, luminous pink belly and constellation freckles, big lavender fins, a nebula-like spout.
Bottom row (olive, amber, radioactive yellow-green animals):
5 Embercap: squat mushroom tortoise, brown fungal shell crowned with luminous yellow-green toadstools, orange eyes and mossy legs.
6 Glowmoss: cheery dark olive salamander, bright uranium-green dorsal ridge, yellow spots, broad paws and a thick glowing tail.
7 Fissioncub: stocky black bear cub with two bright yellow-green glowing shoulder humps, big forepaws and little round ears, two luminous cheek spots.
8 Witherwing: dramatic black moth with angular wings, neon lime vein patterns and a pale skull-shaped natural wing marking, long antennae.
```

## Exact edit prompts

### Title scene — title-creatures-v1.png

Edit target: `assets/art/title-v3.png`.

```text
Use case: precise-object-edit. This is the title-screen background of an elemental creature defense game. Preserve the entire existing composition, beautiful painted pixel art style, ringed planet, starry sky, dark empty upper center for menu text, canyon, teal beacon cylinder, ruined industrial outpost, survey wreck, vegetation, materials and lighting. Change only the two foreground weapon machines: replace the large cannon in the lower left foreground with a friendly living orange salt-crusted toad with a large glowing amber throat sac, pebbled skin, squat legs and expressive eyes, sitting among the rocks. Replace the cannon on the lower right by a living slate-blue pangolin with overlapping iron-like scales, cyan eyes, curled tail and floating magnetic scale fragments. Add a small cheerful acid-green tree frog with leaf-shaped ears near the toad at lower left. The creatures are organic animals, never robots or humanoids. They are the player's three companions: Brineback, Lodestone and Mireling. Their silhouettes should fit the original foreground machine areas, remain large and readable, and share the warm amber/cool cyan lighting and polished painterly pixel-art material language. Keep the industrial beacon as a piece of the crashed ship, but remove visible cannon barrels from the foreground. No text, no logos, no UI.
```

### Background extraction — creatures-carbon-halogen-v2.png

Edit target: `assets/art/creatures-carbon-halogen-v1.png`.

```text
Use case: background-extraction. Edit this actual game sprite atlas. Remove ALL of the milky white or gray rectangular background and halos between the eight animals and make those areas genuinely transparent with alpha 0. Preserve all eight creatures exactly: the charcoal cat, silver-quilled porcupine, graphite armadillo, diamond snow leopard, green leaf frog, leaf viper, fern pufferfish, and teal newt. Do not change their anatomy, position, colors, size or 4-column 2-row alignment. Preserve pale silver fur, diamond crystal edges, whiskers, green leaves and translucent fins that belong to the animals. No checkerboard or solid replacement background. Output a proper PNG with transparent empty pixels. Keep each animal an isolated cutout within its original equal atlas cell.
```


## Exact evolution generation prompts

### evolution-alkali-v1.png

Appearance reference: `creatures-alkali-alkaline-v1.png`.

```text
Use case: stylized-concept
Asset type: production fantasy creature evolution sprite atlas for a Godot game.
Input image: appearance and painting style reference only, not the output layout. Make a NEW landscape 5:4 canvas, exactly FIVE equal COLUMNS by FOUR equal ROWS, twenty separate full-body sprites. NO text, NO numbers, NO borders, NO labels, NO ground, NO panels. Actual transparent background with fully transparent empty space.
Each ROW is ONE species. Each COLUMN is a successive evolution: column 1 baby/base (level 1), column 2 juvenile (25), column 3 mature (50), column 4 elder (75), column 5 legendary (100). All five of a species retain their color, face and identity, but visibly change anatomical silhouette, proportions, appendages and ornamentation. NOT merely larger, not recolors. Later forms must have unmistakably more elaborate body parts. Friendly but battle-ready companions, detailed hand-painted storybook fantasy, dark clean outlines, glossy eyes, crisp readable forms. Consistent three-quarter front view and soft upper-left light. Keep each sprite centered in its own cell, with at least 12% transparent margin on all sides. No sprite can touch or overlap another cell. All twenty use roughly equal visual footprint; more mature anatomy is more elaborate, not cropped.
Row 1: Cinderkit orange ember fox: kit, long-eared fox, two flaming tails, three-tail fire mane, regal phoenix-tailed nine-flame fox. Row 2: Brineback orange salt toad: little salt-bellied toad, stockier salt-plate toad, heavy crystal shoulder toad, broad crag-backed toad, enormous coral salt crown and layered crystal shell. Row 3: Kettlehorn cream volcanic ram: lamb, young ram, large curling horns, sweeping double magma horns and crystal mane, monumental four-horn mountain ram. Row 4: Sunbelly orange solar axolotl: tiny gills, long feathery gills, two fins and bright belly, four radiant fins and a sun crest, graceful solar dragon axolotl with huge fringed fins.
Match the reference art's material, palette and personality. Evenly spaced 5-column, 4-row grid, all 20 sprites complete. Every row must have FIVE clearly different evolutionary bodies. Preserve clean transparent alpha; no checkerboard or white matte.
```

### evolution-alkaline-v1.png

Appearance reference: `creatures-alkali-alkaline-v1.png`.

```text
Use case: stylized-concept
Asset type: production fantasy creature evolution sprite atlas for a Godot game.
Input image: appearance and painting style reference only, not the output layout. Make a NEW landscape 5:4 canvas, exactly FIVE equal COLUMNS by FOUR equal ROWS, twenty separate full-body sprites. NO text, NO numbers, NO borders, NO labels, NO ground, NO panels. Actual transparent background with fully transparent empty space.
Each ROW is ONE species. Each COLUMN is a successive evolution: column 1 baby/base (level 1), column 2 juvenile (25), column 3 mature (50), column 4 elder (75), column 5 legendary (100). All five of a species retain their color, face and identity, but visibly change anatomical silhouette, proportions, appendages and ornamentation. NOT merely larger, not recolors. Later forms must have unmistakably more elaborate body parts. Friendly but battle-ready companions, detailed hand-painted storybook fantasy, dark clean outlines, glossy eyes, crisp readable forms. Consistent three-quarter front view and soft upper-left light. Keep each sprite centered in its own cell, with at least 12% transparent margin on all sides. No sprite can touch or overlap another cell. All twenty use roughly equal visual footprint; more mature anatomy is more elaborate, not cropped.
Use the reference BOTTOM row four species, not the top row. Row 1: Chalkshell ivory chalk tortoise: tiny stone shell, taller layered chalk shell, branching turquoise coral shell, living reef fortress shell, grand ivory reef tortoise. Row 2: Glimmermoth pearl moth: small rounded wings, larger eye-mark wings, four long wings, six moon-pattern wings, radiant moon-moth with flowing swallowtail wings. Row 3: Rosemane cream rose-antler stag: spotted fawn, short rose antlers, branching pink crystal antlers, huge flowered antlers and mane, majestic crown-antler guardian stag. Row 4: Bellroot cream flower-eared elephant: calf, long petal ears, flower-covered back and tusks, hanging bellflowers and sweeping ears, great walking flower grove elephant.
Match the reference art's material, palette and personality. Evenly spaced 5-column, 4-row grid, all 20 sprites complete. Every row must have FIVE clearly different evolutionary bodies. Preserve clean transparent alpha; no checkerboard or white matte.
```

### evolution-transition-v1.png

Appearance reference: `creatures-transition-metalloid-v1.png`.

```text
Use case: stylized-concept
Asset type: production fantasy creature evolution sprite atlas for a Godot game.
Input image: appearance and painting style reference only, not the output layout. Make a NEW landscape 5:4 canvas, exactly FIVE equal COLUMNS by FOUR equal ROWS, twenty separate full-body sprites. NO text, NO numbers, NO borders, NO labels, NO ground, NO panels. Actual transparent background with fully transparent empty space.
Each ROW is ONE species. Each COLUMN is a successive evolution: column 1 baby/base (level 1), column 2 juvenile (25), column 3 mature (50), column 4 elder (75), column 5 legendary (100). All five of a species retain their color, face and identity, but visibly change anatomical silhouette, proportions, appendages and ornamentation. NOT merely larger, not recolors. Later forms must have unmistakably more elaborate body parts. Friendly but battle-ready companions, detailed hand-painted storybook fantasy, dark clean outlines, glossy eyes, crisp readable forms. Consistent three-quarter front view and soft upper-left light. Keep each sprite centered in its own cell, with at least 12% transparent margin on all sides. No sprite can touch or overlap another cell. All twenty use roughly equal visual footprint; more mature anatomy is more elaborate, not cropped.
Use the reference TOP row four species. Row 1: Lodestone iron pangolin with cyan seams: little curled pangolin, long plated tail, tall shoulder scales, blade-fan spine and armored claws, huge ornate magnetite guardian pangolin. Row 2: Coppercoil copper electric ferret: kit, long flexible body, two electric mane fins, flowing lightning whiskers and forked tail, graceful dragon-ferret with spiral copper ruff. Row 3: Anvilwing slate armored beetle-bird: fledgling, wider metal wings, layered sharp pinions, plated chest and crested helm, huge six-blade armored wings. Row 4: Auricrow golden raven: chick, young raven, long gold pinions, elaborate golden crest and fan tail, regal sun-wing raven with sweeping tail.
Match the reference art's material, palette and personality. Evenly spaced 5-column, 4-row grid, all 20 sprites complete. Every row must have FIVE clearly different evolutionary bodies. Preserve clean transparent alpha; no checkerboard or white matte.
```

### evolution-metalloid-v1.png

Appearance reference: `creatures-transition-metalloid-v1.png`.

```text
Use case: stylized-concept
Asset type: production fantasy creature evolution sprite atlas for a Godot game.
Input image: appearance and painting style reference only, not the output layout. Make a NEW landscape 5:4 canvas, exactly FIVE equal COLUMNS by FOUR equal ROWS, twenty separate full-body sprites. NO text, NO numbers, NO borders, NO labels, NO ground, NO panels. Actual transparent background with fully transparent empty space.
Each ROW is ONE species. Each COLUMN is a successive evolution: column 1 baby/base (level 1), column 2 juvenile (25), column 3 mature (50), column 4 elder (75), column 5 legendary (100). All five of a species retain their color, face and identity, but visibly change anatomical silhouette, proportions, appendages and ornamentation. NOT merely larger, not recolors. Later forms must have unmistakably more elaborate body parts. Friendly but battle-ready companions, detailed hand-painted storybook fantasy, dark clean outlines, glossy eyes, crisp readable forms. Consistent three-quarter front view and soft upper-left light. Keep each sprite centered in its own cell, with at least 12% transparent margin on all sides. No sprite can touch or overlap another cell. All twenty use roughly equal visual footprint; more mature anatomy is more elaborate, not cropped.
Use the reference BOTTOM row four species. Row 1: Prismite purple crystal crab: small crab, larger crystal claws, tall crystal back spikes, hexagonal crystal carapace, huge prismatic king crab with faceted crown. Row 2: Glassweaver translucent violet glass spider: small round spider, long glass legs, angular crystal abdomen, branching webbed abdomen crest, great eight-legged glass arachnid with suspended prism abdomen. Row 3: Echohare violet crystal rabbit: small bunny, tall crystal ears, crystal mane, long branching ear plumes and fluffy prismatic tail, regal crystal jackalope. Row 4: Hexcap purple mushroom octopus: little mushroom cap with short arms, wider cap, two stacked mushroom tiers, tall luminous fungal crown and long curling arms, ancient mushroom octopus with a branching canopy.
Match the reference art's material, palette and personality. Evenly spaced 5-column, 4-row grid, all 20 sprites complete. Every row must have FIVE clearly different evolutionary bodies. Preserve clean transparent alpha; no checkerboard or white matte.
```

### evolution-carbon-v1.png

Appearance reference: `creatures-carbon-halogen-v2.png`.

```text
Use case: stylized-concept
Asset type: production fantasy creature evolution sprite atlas for a Godot game.
Input image: appearance and painting style reference only, not the output layout. Make a NEW landscape 5:4 canvas, exactly FIVE equal COLUMNS by FOUR equal ROWS, twenty separate full-body sprites. NO text, NO numbers, NO borders, NO labels, NO ground, NO panels. Actual transparent background with fully transparent empty space.
Each ROW is ONE species. Each COLUMN is a successive evolution: column 1 baby/base (level 1), column 2 juvenile (25), column 3 mature (50), column 4 elder (75), column 5 legendary (100). All five of a species retain their color, face and identity, but visibly change anatomical silhouette, proportions, appendages and ornamentation. NOT merely larger, not recolors. Later forms must have unmistakably more elaborate body parts. Friendly but battle-ready companions, detailed hand-painted storybook fantasy, dark clean outlines, glossy eyes, crisp readable forms. Consistent three-quarter front view and soft upper-left light. Keep each sprite centered in its own cell, with at least 12% transparent margin on all sides. No sprite can touch or overlap another cell. All twenty use roughly equal visual footprint; more mature anatomy is more elaborate, not cropped.
Use the reference TOP row four species. Row 1: Sootling smoky charcoal cat: kitten, young cat with smoky tail, sleek cat with smoke mane, two curling smoke tails and midnight ruff, grand shadow lynx with sweeping smoke plume. Row 2: Needletail silver porcupine: tiny porcupine, longer silver quills, tall layered quill crest, great fan of barbed silver quills, enormous ornate quill crown and blade tail. Row 3: Buckyorb spherical graphite armadillo with cyan pentagon seams: baby ball, layered polygon shell, horned shell, broad segmented shell and thicker legs, huge armored geodesic armadillo. Row 4: Crownfang white diamond snow leopard: cub, young leopard with crystal brow, long diamond fangs and crystal mane, tall crystal crown and spiked tail, royal diamond sabretooth with sweeping faceted mane.
Match the reference art's material, palette and personality. Evenly spaced 5-column, 4-row grid, all 20 sprites complete. Every row must have FIVE clearly different evolutionary bodies. Preserve clean transparent alpha; no checkerboard or white matte.
```

### evolution-halogen-v1.png

Appearance reference: `creatures-carbon-halogen-v2.png`.

```text
Use case: stylized-concept
Asset type: production fantasy creature evolution sprite atlas for a Godot game.
Input image: appearance and painting style reference only, not the output layout. Make a NEW landscape 5:4 canvas, exactly FIVE equal COLUMNS by FOUR equal ROWS, twenty separate full-body sprites. NO text, NO numbers, NO borders, NO labels, NO ground, NO panels. Actual transparent background with fully transparent empty space.
Each ROW is ONE species. Each COLUMN is a successive evolution: column 1 baby/base (level 1), column 2 juvenile (25), column 3 mature (50), column 4 elder (75), column 5 legendary (100). All five of a species retain their color, face and identity, but visibly change anatomical silhouette, proportions, appendages and ornamentation. NOT merely larger, not recolors. Later forms must have unmistakably more elaborate body parts. Friendly but battle-ready companions, detailed hand-painted storybook fantasy, dark clean outlines, glossy eyes, crisp readable forms. Consistent three-quarter front view and soft upper-left light. Keep each sprite centered in its own cell, with at least 12% transparent margin on all sides. No sprite can touch or overlap another cell. All twenty use roughly equal visual footprint; more mature anatomy is more elaborate, not cropped.
Use the reference BOTTOM row four species. Row 1: Mireling bright green leaf frog: froglet, bigger leaf ears, broad leaf collar, branching fern crown and vine wrists, lush rain-forest frog guardian with huge leaf fronds. Row 2: Vipersprig leafy green viper: small sprout snake, leaf collar, full leaf hood, branching thorn antlers and leaf tail, great emerald forest cobra with wide layered canopy hood. Row 3: Bogpuffer olive fern pufferfish: tiny round puffer, larger leaf fins, tall fern spines, branching marsh canopy spikes, great floating swamp puffer with long trailing fern fronds. Row 4: Sporefin teal mushroom newt: small newt, large mushroom gills, finned back with glowing mushrooms, layered mushroom crest and flowing tail, great luminous mushroom salamander with canopy fins.
Match the reference art's material, palette and personality. Evenly spaced 5-column, 4-row grid, all 20 sprites complete. Every row must have FIVE clearly different evolutionary bodies. Preserve clean transparent alpha; no checkerboard or white matte.
```

### evolution-noble-v1.png

Appearance reference: `creatures-noble-radioactive-v1.png`.

```text
Use case: stylized-concept
Asset type: production fantasy creature evolution sprite atlas for a Godot game.
Input image: appearance and painting style reference only, not the output layout. Make a NEW landscape 5:4 canvas, exactly FIVE equal COLUMNS by FOUR equal ROWS, twenty separate full-body sprites. NO text, NO numbers, NO borders, NO labels, NO ground, NO panels. Actual transparent background with fully transparent empty space.
Each ROW is ONE species. Each COLUMN is a successive evolution: column 1 baby/base (level 1), column 2 juvenile (25), column 3 mature (50), column 4 elder (75), column 5 legendary (100). All five of a species retain their color, face and identity, but visibly change anatomical silhouette, proportions, appendages and ornamentation. NOT merely larger, not recolors. Later forms must have unmistakably more elaborate body parts. Friendly but battle-ready companions, detailed hand-painted storybook fantasy, dark clean outlines, glossy eyes, crisp readable forms. Consistent three-quarter front view and soft upper-left light. Keep each sprite centered in its own cell, with at least 12% transparent margin on all sides. No sprite can touch or overlap another cell. All twenty use roughly equal visual footprint; more mature anatomy is more elaborate, not cropped.
Use the reference TOP row four species. Row 1: Lanternray pink-violet manta with luminous lure: tiny ray, wide fins, split glowing lure, long trailing ribbon fins and two lures, majestic celestial manta with huge layered wings. Row 2: Dreamdrift lavender jellyfish: small round jelly, long tentacles, two-tier bell, broad star-shaped bell and many ribbons, enormous dream jellyfish with cathedral crown. Row 3: Miragefox lavender fox: kit with one tail, fox with two tails, three elegant tails, five flowing tails and silver mane, nine-tailed astral fox. Row 4: Starwhale dark cosmic whale: calf, wide starry fins, comet tail, two pairs of luminous fins and star crest, ancient cosmic whale with sweeping wing fins and galaxy belly.
Match the reference art's material, palette and personality. Evenly spaced 5-column, 4-row grid, all 20 sprites complete. Every row must have FIVE clearly different evolutionary bodies. Preserve clean transparent alpha; no checkerboard or white matte.
```

### evolution-radioactive-v1.png

Appearance reference: `creatures-noble-radioactive-v1.png`.

```text
Use case: stylized-concept
Asset type: production fantasy creature evolution sprite atlas for a Godot game.
Input image: appearance and painting style reference only, not the output layout. Make a NEW landscape 5:4 canvas, exactly FIVE equal COLUMNS by FOUR equal ROWS, twenty separate full-body sprites. NO text, NO numbers, NO borders, NO labels, NO ground, NO panels. Actual transparent background with fully transparent empty space.
Each ROW is ONE species. Each COLUMN is a successive evolution: column 1 baby/base (level 1), column 2 juvenile (25), column 3 mature (50), column 4 elder (75), column 5 legendary (100). All five of a species retain their color, face and identity, but visibly change anatomical silhouette, proportions, appendages and ornamentation. NOT merely larger, not recolors. Later forms must have unmistakably more elaborate body parts. Friendly but battle-ready companions, detailed hand-painted storybook fantasy, dark clean outlines, glossy eyes, crisp readable forms. Consistent three-quarter front view and soft upper-left light. Keep each sprite centered in its own cell, with at least 12% transparent margin on all sides. No sprite can touch or overlap another cell. All twenty use roughly equal visual footprint; more mature anatomy is more elaborate, not cropped.
Use the reference BOTTOM row four species. Row 1: Embercap mossy yellow mushroom tortoise: hatchling, mushroom-capped shell, tall layered fungi, great branching mushroom grove shell, ancient walking golden fungal forest. Row 2: Glowmoss green-gold salamander: tiny newt, moss-covered gills, large glowing fern fins, leafy mane and branching luminous tail, grand radiant moss dragon salamander. Row 3: Fissioncub luminous golden bear: cub, young bear with bright paws, large split crystal shoulders, great luminous spine and long claws, regal star-crowned radiant bear. Row 4: Witherwing golden glowing moth: little moth, broad dusty wings, long scalloped wings, four long blade-shaped wings and feather antennae, majestic six-wing deathmoth with trailing luminous ribbons.
Match the reference art's material, palette and personality. Evenly spaced 5-column, 4-row grid, all 20 sprites complete. Every row must have FIVE clearly different evolutionary bodies. Preserve clean transparent alpha; no checkerboard or white matte.
```

## Exact evolution spacing edit prompts

### evolution-alkali-v2.png

Edit target: `evolution-alkali-v1.png`.

```text
Use case: precise-object-edit
Asset type: production sprite atlas spacing correction.
Edit target: attached evolution atlas. Preserve ALL TWENTY creature designs, painting style, color, full-body poses, and their exact 5-column by 4-row ordering. Change ONLY the layout and sprite size to prevent atlas bleeding.
Critical grid: use exactly FIVE equal columns and FOUR equal rows. For column c=0..4 and row r=0..3, its cell center must be x=(c+0.5)*20% of image width, y=(r+0.5)*25% of image height. Move each creature to its exact cell center. SHRINK every sprite so its entire body, tails, horns, wings and all glows fit inside the CENTRAL 68% of its own cell width AND CENTRAL 68% of cell height. The outer 16% border on ALL FOUR sides of EACH CELL must be completely empty transparent pixels. Mature creatures must be reduced more to fit this safe area. No art in gutters, no creature or glowing particle may cross cell boundaries. The rightmost column and bottom row also require this same clear padding. This is a strict technical sprite sheet, not a collage.
Retain all 20 sprites and their individual evolution stages, do not delete or duplicate any creature. Keep the exact image proportions 5:4. Actual transparent background, no white matte, no checkerboard, no ground, no labels, no borders, no text.
```

### evolution-alkaline-v2.png

Edit target: `evolution-alkaline-v1.png`.

```text
Use case: precise-object-edit
Asset type: production sprite atlas spacing correction.
Edit target: attached evolution atlas. Preserve ALL TWENTY creature designs, painting style, color, full-body poses, and their exact 5-column by 4-row ordering. Change ONLY the layout and sprite size to prevent atlas bleeding.
Critical grid: use exactly FIVE equal columns and FOUR equal rows. For column c=0..4 and row r=0..3, its cell center must be x=(c+0.5)*20% of image width, y=(r+0.5)*25% of image height. Move each creature to its exact cell center. SHRINK every sprite so its entire body, tails, horns, wings and all glows fit inside the CENTRAL 68% of its own cell width AND CENTRAL 68% of cell height. The outer 16% border on ALL FOUR sides of EACH CELL must be completely empty transparent pixels. Mature creatures must be reduced more to fit this safe area. No art in gutters, no creature or glowing particle may cross cell boundaries. The rightmost column and bottom row also require this same clear padding. This is a strict technical sprite sheet, not a collage.
Retain all 20 sprites and their individual evolution stages, do not delete or duplicate any creature. Keep the exact image proportions 5:4. Actual transparent background, no white matte, no checkerboard, no ground, no labels, no borders, no text.
```

### evolution-transition-v2.png

Edit target: `evolution-transition-v1.png`.

```text
Use case: precise-object-edit
Asset type: production sprite atlas spacing correction.
Edit target: attached evolution atlas. Preserve ALL TWENTY creature designs, painting style, color, full-body poses, and their exact 5-column by 4-row ordering. Change ONLY the layout and sprite size to prevent atlas bleeding.
Critical grid: use exactly FIVE equal columns and FOUR equal rows. For column c=0..4 and row r=0..3, its cell center must be x=(c+0.5)*20% of image width, y=(r+0.5)*25% of image height. Move each creature to its exact cell center. SHRINK every sprite so its entire body, tails, horns, wings and all glows fit inside the CENTRAL 68% of its own cell width AND CENTRAL 68% of cell height. The outer 16% border on ALL FOUR sides of EACH CELL must be completely empty transparent pixels. Mature creatures must be reduced more to fit this safe area. No art in gutters, no creature or glowing particle may cross cell boundaries. The rightmost column and bottom row also require this same clear padding. This is a strict technical sprite sheet, not a collage.
Retain all 20 sprites and their individual evolution stages, do not delete or duplicate any creature. Keep the exact image proportions 5:4. Actual transparent background, no white matte, no checkerboard, no ground, no labels, no borders, no text.
```

### evolution-metalloid-v2.png

Edit target: `evolution-metalloid-v1.png`.

```text
Use case: precise-object-edit
Asset type: production sprite atlas spacing correction.
Edit target: attached evolution atlas. Preserve ALL TWENTY creature designs, painting style, color, full-body poses, and their exact 5-column by 4-row ordering. Change ONLY the layout and sprite size to prevent atlas bleeding.
Critical grid: use exactly FIVE equal columns and FOUR equal rows. For column c=0..4 and row r=0..3, its cell center must be x=(c+0.5)*20% of image width, y=(r+0.5)*25% of image height. Move each creature to its exact cell center. SHRINK every sprite so its entire body, tails, horns, wings and all glows fit inside the CENTRAL 68% of its own cell width AND CENTRAL 68% of cell height. The outer 16% border on ALL FOUR sides of EACH CELL must be completely empty transparent pixels. Mature creatures must be reduced more to fit this safe area. No art in gutters, no creature or glowing particle may cross cell boundaries. The rightmost column and bottom row also require this same clear padding. This is a strict technical sprite sheet, not a collage.
Retain all 20 sprites and their individual evolution stages, do not delete or duplicate any creature. Keep the exact image proportions 5:4. Actual transparent background, no white matte, no checkerboard, no ground, no labels, no borders, no text.
```

### evolution-carbon-v2.png

Edit target: `evolution-carbon-v1.png`.

```text
Use case: precise-object-edit
Asset type: production sprite atlas spacing correction.
Edit target: attached evolution atlas. Preserve ALL TWENTY creature designs, painting style, color, full-body poses, and their exact 5-column by 4-row ordering. Change ONLY the layout and sprite size to prevent atlas bleeding.
Critical grid: use exactly FIVE equal columns and FOUR equal rows. For column c=0..4 and row r=0..3, its cell center must be x=(c+0.5)*20% of image width, y=(r+0.5)*25% of image height. Move each creature to its exact cell center. SHRINK every sprite so its entire body, tails, horns, wings and all glows fit inside the CENTRAL 68% of its own cell width AND CENTRAL 68% of cell height. The outer 16% border on ALL FOUR sides of EACH CELL must be completely empty transparent pixels. Mature creatures must be reduced more to fit this safe area. No art in gutters, no creature or glowing particle may cross cell boundaries. The rightmost column and bottom row also require this same clear padding. This is a strict technical sprite sheet, not a collage.
Retain all 20 sprites and their individual evolution stages, do not delete or duplicate any creature. Keep the exact image proportions 5:4. Actual transparent background, no white matte, no checkerboard, no ground, no labels, no borders, no text.
```

### evolution-halogen-v2.png

Edit target: `evolution-halogen-v1.png`.

```text
Use case: precise-object-edit
Asset type: production sprite atlas spacing correction.
Edit target: attached evolution atlas. Preserve ALL TWENTY creature designs, painting style, color, full-body poses, and their exact 5-column by 4-row ordering. Change ONLY the layout and sprite size to prevent atlas bleeding.
Critical grid: use exactly FIVE equal columns and FOUR equal rows. For column c=0..4 and row r=0..3, its cell center must be x=(c+0.5)*20% of image width, y=(r+0.5)*25% of image height. Move each creature to its exact cell center. SHRINK every sprite so its entire body, tails, horns, wings and all glows fit inside the CENTRAL 68% of its own cell width AND CENTRAL 68% of cell height. The outer 16% border on ALL FOUR sides of EACH CELL must be completely empty transparent pixels. Mature creatures must be reduced more to fit this safe area. No art in gutters, no creature or glowing particle may cross cell boundaries. The rightmost column and bottom row also require this same clear padding. This is a strict technical sprite sheet, not a collage.
Retain all 20 sprites and their individual evolution stages, do not delete or duplicate any creature. Keep the exact image proportions 5:4. Actual transparent background, no white matte, no checkerboard, no ground, no labels, no borders, no text.
```

### evolution-noble-v2.png

Edit target: `evolution-noble-v1.png`.

```text
Use case: precise-object-edit
Asset type: production sprite atlas spacing correction.
Edit target: attached evolution atlas. Preserve ALL TWENTY creature designs, painting style, color, full-body poses, and their exact 5-column by 4-row ordering. Change ONLY the layout and sprite size to prevent atlas bleeding.
Critical grid: use exactly FIVE equal columns and FOUR equal rows. For column c=0..4 and row r=0..3, its cell center must be x=(c+0.5)*20% of image width, y=(r+0.5)*25% of image height. Move each creature to its exact cell center. SHRINK every sprite so its entire body, tails, horns, wings and all glows fit inside the CENTRAL 68% of its own cell width AND CENTRAL 68% of cell height. The outer 16% border on ALL FOUR sides of EACH CELL must be completely empty transparent pixels. Mature creatures must be reduced more to fit this safe area. No art in gutters, no creature or glowing particle may cross cell boundaries. The rightmost column and bottom row also require this same clear padding. This is a strict technical sprite sheet, not a collage.
Retain all 20 sprites and their individual evolution stages, do not delete or duplicate any creature. Keep the exact image proportions 5:4. Actual transparent background, no white matte, no checkerboard, no ground, no labels, no borders, no text.
```

### evolution-radioactive-v2.png

Edit target: `evolution-radioactive-v1.png`.

```text
Use case: precise-object-edit
Asset type: production sprite atlas spacing correction.
Edit target: attached evolution atlas. Preserve ALL TWENTY creature designs, painting style, color, full-body poses, and their exact 5-column by 4-row ordering. Change ONLY the layout and sprite size to prevent atlas bleeding.
Critical grid: use exactly FIVE equal columns and FOUR equal rows. For column c=0..4 and row r=0..3, its cell center must be x=(c+0.5)*20% of image width, y=(r+0.5)*25% of image height. Move each creature to its exact cell center. SHRINK every sprite so its entire body, tails, horns, wings and all glows fit inside the CENTRAL 68% of its own cell width AND CENTRAL 68% of cell height. The outer 16% border on ALL FOUR sides of EACH CELL must be completely empty transparent pixels. Mature creatures must be reduced more to fit this safe area. No art in gutters, no creature or glowing particle may cross cell boundaries. The rightmost column and bottom row also require this same clear padding. This is a strict technical sprite sheet, not a collage.
Retain all 20 sprites and their individual evolution stages, do not delete or duplicate any creature. Keep the exact image proportions 5:4. Actual transparent background, no white matte, no checkerboard, no ground, no labels, no borders, no text.
```

### evolution-alkaline-v3.png

Edit target: `evolution-alkaline-v2.png`.

```text
Use case: precise-object-edit
Edit this transparent production sprite atlas. Preserve all twenty designs and the exact five-column four-row order. Change ONLY the sprite layout size: shrink EACH individual sprite another 30% and recenter it at the exact center of its own equal-size grid cell. Every individual creature's full silhouette AND glow must fit inside the middle HALF of its own cell width and height. Each cell has a wide fully transparent 25% border on ALL four sides. No stray opaque pixels or glows in cell gutters, no overlap, no clipping. Important: bottom row sprites must be vertically centered in their row, not along the bottom edge. Keep the same 5:4 canvas. Preserve actual transparent alpha; no background, text or borders.
```

### evolution-metalloid-v3.png

Edit target: `evolution-metalloid-v2.png`.

```text
Use case: precise-object-edit
Edit this transparent production sprite atlas. Preserve all twenty designs and the exact five-column four-row order. Change ONLY the sprite layout size: shrink EACH individual sprite another 30% and recenter it at the exact center of its own equal-size grid cell. Every individual creature's full silhouette AND glow must fit inside the middle HALF of its own cell width and height. Each cell has a wide fully transparent 25% border on ALL four sides. No stray opaque pixels or glows in cell gutters, no overlap, no clipping. Important: bottom row sprites must be vertically centered in their row, not along the bottom edge. Keep the same 5:4 canvas. Preserve actual transparent alpha; no background, text or borders.
```
