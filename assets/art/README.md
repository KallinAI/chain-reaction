# Illustrated art assets

Generated with the built-in image generation tool for the game's illustrated visual pass. The source PNG files are preserved intact. Godot selects individual sprites and biome fields using atlas regions; machine and prop sheets preserve their alpha channels.

| File | Usage |
| --- | --- |
| title-world-v3.png | Title scenery; darkened menu backdrop |
| biomes-v3.png | Eight biome fields; shaded world map |
| machines-v3.png | Eight machine classes and UI portraits |
| props-v3.png | Crawler, skitter, brute, warden, original reactor and survey wreck, crate, obelisk |
| expedition/reactor-v1.png | Battlefield reactor shell with windows and fans registered for live effects |
| expedition/survey-ship-v1.png | Crash site ship with animated power running to the core sockets |
| expedition/elemental-cores-v1.png | Eight painted crystals in the same atlas order as the biomes |
| expedition/trail-*-v1.png | Stone surfaces used along the battlefield lanes |
| planet.gdshader | World-map shading and biome projection |

Machine/biome order, in a 4 by 2 atlas: Alkali, Alkaline, Transition, Metalloid / Carbon, Halogen, Noble, Radioactive. Prop order matches the table description above. Atlas dimensions are read from the texture, without relying on the requested image size. See scripts/visuals.gd for atlas selection.

## Generation prompts

The expedition art uses the [built-in ImageGen prompts](expedition/prompts.json). The ship and reactor are cropped to their silhouettes. Godot draws their moving parts and lighting. Each core cell retains transparent padding, and the lane material sheet is split into eight textures for mirrored tiling along the path.

### title-world-v3.png

```text
Use case: stylized-concept. Asset type: finished landscape background for a 2D science-fiction tower defense game's title screen, wide 16:9 composition, 1536x864.
Create richly detailed, art-directed, hand-painted pixel art with crisp deliberate pixel clusters, like a premium indie strategy game. An abandoned survey ship has crashed in an alien mineral canyon. Foreground: a small heavily detailed weathered industrial turret, glowing teal reactor, pipes, cables and wild grass, with a second warm amber cannon among wreckage at the right. Middle distance: a ruined industrial outpost with antennae, concrete, rusted pipes, broken bridges, mineral seams. Background: layered blue mountains and a spectacular enormous pale planet with subtle rings against a starry blue-black sky. Rich contrasting warm amber practical lights and cool turquoise atmosphere. Strong depth, cinematic rim lighting, material texture, beautiful silhouettes. The upper central half must stay dark and low detail for large title text and menu buttons overlaid by code. Foreground artwork concentrated in bottom 40 percent. No words, no lettering, no logos, no UI, no borders. This is actual game background art, not a screenshot or mockup.
```

### biomes-v3.png

```text
Use case: stylized-concept. Asset type: actual environment texture atlas for top-down 2D tower defense. Generate a precisely regular 4 columns by 2 rows atlas, wide 2:1 image, 2048x1024, eight equal square panels edge-to-edge. No gaps, no borders, no captions. Each square is an overhead seamless-looking alien terrain field. High quality hand-painted pixel art with fine material shading, deliberate pixel clusters and cinematic but readable colors. Consistent overhead orthographic camera, no horizon, no isometric view. Keep 70 percent of each panel relatively clear ground so paths and units will be drawn on top by code. Place vegetation, cliff shelves and crystals mainly near edges and scattered small patches, avoid large structures.
Top row left to right: 1 amber salt desert, ochre cracked earth, pale salt seams, warm glowing amber crystals; 2 chalk cliffs terrain, ivory limestone, slate fissures and bone-white mineral plates; 3 rusty iron canyon ground, dark reddish brown soil, corroded industrial debris, teal mineral flecks; 4 silicon barrens, dusky lavender stone, angular violet quartz crystals.
Bottom row left to right: 5 graphite wastes, layered charcoal slate, diamond shards, cool gray stones; 6 brine marsh, dark lush blue-green mud, pools of acid green brine, ferns and reeds; 7 neon fields, deep midnight indigo soil, glowing magenta alien grasses and small pink mineral crystals; 8 radioactive basin, dark olive rock, luminous yellow-green fissures, sparse weird fungus. Each biome should be a beautiful full painted environment, not a grid of tiles. Surfaces rich and dimensional but dark enough for brightly lit units to contrast. No paths, no roads, no buildings, no units, no lettering, no words, no UI.
```

### machines-v3.png

```text
Use case: stylized-concept. Asset type: actual transparent sprite atlas for 8 buildable machines in a top-down 2D science-fiction tower defense game. Precisely regular 4 columns by 2 rows sheet, 1536x768, each cell equal and each machine centered in its cell with ample empty transparent padding. Genuine transparent background throughout, no color backdrop, no labels, no text, no ground, no UI, no panels, no drop shadow outside the sprite.
Style: premium hand-painted pixel art, chunky readable silhouettes, rich highly detailed weathered steel, bolts, little cables, pipes, mechanical joints, painted armor panels, bright emissive element cores, strong top-left illumination, dark outlines. Overhead orthographic camera, slightly showing front faces for depth but not isometric. All machines face upward, sit on mechanical articulated stabilizer legs, and are compact stationary friendly little industrial robots. Each silhouette must be very different.
Top row left to right: 1 orange amber heavy artillery cannon with two large barrel cylinders and brass hazard stripes; 2 ivory-white magnesium flare machine with a wide searchlight dish and orange lamp lens; 3 cyan blue electricity machine with two tall copper Tesla coils and a bright arc emitter; 4 lavender violet radar support machine with a large diagonal satellite dish, computer panels and antennae.
Bottom row left to right: 5 silver graphite railgun with long sharp twin rails and a diamond crystal magazine; 6 acid green chemical sprayer with two glass vats, fluid pipes and a nozzle; 7 magenta noble gas plasma reactor with a luminous pink orb suspended inside a heavy circular cage; 8 yellow-green radiation mortar with a thick canister drum, three warning lights and a heavy projectile tube. Make the art exceptionally polished and readable when scaled to 32x32 game units. Strict 4x2 alignment and fully transparent background are essential.
```

### props-v3.png

```text
Use case: stylized-concept. Asset type: actual transparent 2D game prop and enemy sprite atlas. Strict regular 4 columns by 2 rows sheet, 1536x768, eight equal cells with each sprite individually centered inside its cell, generous transparent padding. Real transparent background, no scenery, no words, no letters, no UI, no borders. Premium detailed hand-painted pixel art for an alien industrial tower defense game, crisp pixel clusters, dark outlines, top-left illumination, weathered metal and stone, warm highlights, subtle cyan lights. Orthographic overhead top-down view with just enough front face showing to make thick physical objects, not isometric.
Top row left to right: 1 a small blue-gray six-legged armored alien robot crawler with a cyan glowing eye and layered metal shell; 2 a swift narrow silver three-legged skitter with a pointed blue nose and swept back fins; 3 a large heavy rust red tracked brute robot with chunky slab armor and amber visor, threatening bulldozer silhouette; 4 a huge imposing alien warden robot on four heavy legs with rusted shoulder plates, turquoise crystalline spikes and a hot orange reactor.
Bottom row left to right: 5 a friendly teal glowing base reactor structure on a heavy octagonal plinth, intricate pipes, turbine fans, tall clear cyan energy cylinder and four stabilizer pylons; 6 a crashed little white-and-orange survey spacecraft, broken wing and antenna, metallic rubble and scorched hull, isolated wreck suitable for a world-map center icon; 7 a reinforced amber supply crate with steel straps and a cyan status lamp; 8 a tall mysterious violet crystal obelisk in a ruin of rock. Visually polished, rich shading and dimensional materials, coherent style. Each object must stay within central 75% of its equal square cell so engine can use regular atlas coordinates. Fully transparent outside sprite silhouettes.
```
