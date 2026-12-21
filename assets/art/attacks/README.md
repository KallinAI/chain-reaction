# Drawn creature attack animation

All **32 creatures** have dedicated anatomical attack animation in all **four forms (levels 1, 25, 50 and 75)**. Each atlas has 8 columns × 4 rows: 32 cels per creature, **1,024 cels total**. The [full-roster rollout notes](ROLLOUT.md) cover the remaining 24 creatures and their exact prompts. The first eight accepted designs and prompts are retained below as the original checkpoint.

Created and refined with the built-in `image_gen` tool using the existing evolution sheets as references. Generated PNGs were copied into this directory without modifying pixels. Original outputs and versioned siblings are retained. Godot selects cells at runtime; it does not deform these eight sprites. Alpha was analyzed read-only to register feet. Combat windups, releases, recoveries and channel loops use simulation time. Projectile origins and beam origins come from per-cel anatomical emitter points.

| Class | Creature | Final atlas | Body action |
| --- | --- | --- | --- |
| alkali | Brineback (Na) | [Na-attack-v3.png](Na-attack-v3.png) | Orange salt-armored toad. Fixed body and salt armor within each row. Legs and forefeet have joints. Throat visibly expands as a separate sac, jaw hinges down wide, tongue points forward, hind legs extend and forefeet brace. Mouth closes during recovery. |
| alkaline | Glimmermoth (Mg) | [Mg-attack-v2.png](Mg-attack-v2.png) | Pearl ivory moth with wing eyes. Animate the TWO WINGS at their shoulder joints, not the complete insect as a flat card. Wing shape and foreshortening change dramatically on each wingbeat. Antennae bend and six little legs tuck or extend. |
| transition | Coppercoil (Cu) | [Cu-attack-v2.png](Cu-attack-v2.png) | Copper ferret with cyan stripes and a long tail. Spine and neck flex, front paws reach and plant separately, hind knees bend, and the LONG TAIL curls then lashes over its back. Open mouth and whiskers at discharge; tail tips must visibly travel a large arc. |
| metalloid | Glassweaver (Si) | [Si-attack-v2.png](Si-attack-v2.png) | Translucent violet glass spider with eight jointed legs and a crystal abdomen. Six rear legs anchor the body. TWO FRONT LEGS independently lift, fold at knees, draw silk backward, then fling forward while mandibles open. Abdomen tilts and spinnerets contract. |
| carbon | Needletail (Nt) | [Nt-attack-v2.png](Nt-attack-v2.png) | Silver-quilled charcoal porcupine. Feet brace, neck ducks, back quills articulate from flattened to fully raised, and a long quilled tail lifts, arches and snaps forward. Quills must visibly change angles while keeping their count and identity, jaw can briefly open. |
| halogen | Vipersprig (F) | [F-attack-v2.png](F-attack-v2.png) | Leafy green cobra-viper with a long segmented serpentine body. Animate coils unwrapping and tightening, neck flexing, a hinged jaw opening very wide, two fangs extending, tongue darting, and the leaf hood spreading. Body's tail base remains planted. |
| noble | Lanternray (Ne) | [Ne-attack-v2.png](Ne-attack-v2.png) | Pink-violet manta ray with two flexible wing fins, long tail and a luminous lure over its face. Animate each fin root and tip bending independently, mouth opens, lure swings forward and tail makes an S bend. Clearly different FIN POSES, not a flat picture rotated. |
| radioactive | Fissioncub (Pu) | [Pu-attack-v3.png](Pu-attack-v3.png) | Dark brown bear cub with radiant golden crystal shoulders and claws. Animate shoulders, elbows, wrists, hind knees and hinged jaw. One front paw raises overhead then strikes down hard, the other braces, hind legs straighten then absorb the impact. Keep body identity and crystals stable. |

Capture the actual Godot renderer: `godot --path . --fixed-fps 30 -- --drawn-review=/tmp/towers_drawn_review`.

[In-game recording](../../../docs/previews/articulated-class-prototypes.mp4). The review fixture enlarges creatures and effects and supplies durable targets; live combat uses its normal sizes and statistics.

## Exact prompts

Checkpoint validation (2026-11-28): unit and creature suites passed; the windowed UI playtest passed 63/63, including replay; the presentation check drew 128 forms and exercised 32 attack presentations (160 checks). [Interactive review](../../../docs/previews/articulated-review.html) and [recording](../../../docs/previews/articulated-class-prototypes.mp4) use actual Godot captures. The review controls switch among the four evolution levels, enlarge any one creature, and pause playback.

Prompts below are retained verbatim. The first pass establishes all 32 anatomical poses; the second creates clean spacing. Brineback and Fissioncub received a final alpha cleanup. All calls requested transparent backgrounds. Earlier versions remain for comparison and are not selected by creature data.

### Na · Brineback

Reference: `../evolution-alkali-v2.png`.

Initial generation, saved as `Na-attack-v1.png`:

```text
Use case: stylized-concept
Asset type: traditionally drawn 2D ATTACK ANIMATION sprite sheet, not a character lineup.
Reference image: use ONLY species Brineback, which is ROW 2 in the reference. The reference's first FOUR columns are its four evolutionary forms; ignore the fifth/last evolution completely.
Create a NEW 2:1 landscape canvas with EXACTLY EIGHT EQUAL COLUMNS and FOUR EQUAL ROWS. 32 full-body animation cels of ONE SPECIES. Each row repeats the SAME creature at that evolutionary form through eight frames of ONE attack. Row 1: reference form 1/baby. Row 2: form 2/level 25. Row 3: form 3/level 50. Row 4: form 4/level 75. Preserve each form's anatomical identity, material, color, and ornamentation within its row. No growth or evolution from column to column.
All creatures FACE RIGHT in a consistent three-quarter side view. Body core stays at the same cell-relative location, feet planted at a consistent baseline except specifically lifted limbs. Fixed camera and body scale within each row. Full silhouette must fit inside the central 68% of BOTH cell width and height, with generous actual transparent gutters. No part, tail, wing, glow or particle may enter another cell. No ground or drawn shadow. Every sprite has transparent background.
Painting style: match the reference's polished hand-painted fantasy companions, crisp dark outlines, readable faces and anatomical joints. Draw REAL ANATOMICAL POSE CHANGES across frames: hinge jaws, bend elbows and knees, rotate wings at shoulders, curl tails. Do not merely translate, scale, tilt, stretch or repaint the whole creature. These will play as a flipbook, so limb positions must be clearly different in neighboring frames.
Anatomy: Orange salt-armored toad. Fixed body and salt armor within each row. Legs and forefeet have joints. Throat visibly expands as a separate sac, jaw hinges down wide, tongue points forward, hind legs extend and forefeet brace. Mouth closes during recovery.
The EIGHT COLUMNS are frames 0 through 7, left to right. Apply this exact same motion sequence in ALL FOUR rows:
0: seated rest, throat small, jaw closed, four feet on ground. 1: hind knees bend deeply, forefeet plant farther apart, head lifts. 2: throat sac enormously inflated, jaw starting to hinge open. 3: jaw fully wide open facing RIGHT, tongue thrust forward, throat compresses, hind legs extend to propel a spit. 4: mouth still open and tongue forward, forearms absorb recoil. 5: jaw half closes, tongue retracts, throat returns small. 6: hind knees fold back into crouch, forefeet come back together. 7: restored resting posture with mouth closed.
No emitted projectiles, beams, blast effects, speed lines, labels, letters, numbers, frame borders or panels. Only the 32 isolated creature cels. Clear wide-open jaws or extreme limb positions in attack frames 2,3,4 must be visibly different from closed-mouth rest frames 0 and 7. Do NOT fill multiple cells with the same standing pose. Keep the complete creature in every frame.
```

Spacing revision, saved as `Na-attack-v2.png`:

```text
Use case: precise-object-edit
Edit target: this 8-column by 4-row attack animation sheet. Preserve ALL 32 animation cels, every character identity and evolution, and the visibly different jaws, wings, legs, paws and tails in each cel. This is a technical sprite atlas cleanup, not a redesign.
Keep EXACTLY EIGHT equal-width columns and FOUR equal-height rows on the same 2:1 landscape canvas. Shrink EACH complete cel by about 25% so all limbs, open mouths, tongues, raised tails and glows fit within the central 64% of its cell. Every cell must have fully empty transparent gutters, at least 15% clear space on all four sides. No part of a sprite may enter an adjacent cell or touch the canvas edge. Restore any tips clipped by the current cell boundary while keeping them inside the safe area.
Anchor the planted feet/tail base at 80% cell height in every column. Keep the body's root at 50% cell width. Raised limbs and opening mouths move relative to that consistent planted baseline. Do not recenter each cel by its bounding box.
Remove all white, gray, yellow or colored background matte and all stray gutter pixels. Genuine alpha transparency: empty background and gutters must have alpha 0. Keep only the creature and a very tight local glow on its actual body. No background, drawn shadows, panels, text, frame lines, emission effects or motion trails. Maintain the original painted detail and eight distinct anatomical poses in each of the four evolutionary rows.
```

Alpha cleanup, saved as `Na-attack-v3.png`:

```text
Edit this exact 8-column by 4-row animation sprite atlas. Keep every creature, every pose, evolution row, cell location, scale and planted foot location exactly as they are. Only remove the background: erase ALL gray matte, colored noise, colored ghosting and soft haze outside the creatures so that every cell has clean fully transparent alpha=0 empty space. Crisp clean cutout edges, retain the actual fur/armor and close body glow. No fog, no shadows, no background, no checkerboard. The entire empty canvas and gutters must be truly transparent. Do not redraw anatomy or change the layout. Preserve a 2:1 overall canvas.
```

### Mg · Glimmermoth

Reference: `../evolution-alkaline-v3.png`.

Initial generation, saved as `Mg-attack-v1.png`:

```text
Use case: stylized-concept
Asset type: traditionally drawn 2D ATTACK ANIMATION sprite sheet, not a character lineup.
Reference image: use ONLY species Glimmermoth, which is ROW 2 in the reference. The reference's first FOUR columns are its four evolutionary forms; ignore the fifth/last evolution completely.
Create a NEW 2:1 landscape canvas with EXACTLY EIGHT EQUAL COLUMNS and FOUR EQUAL ROWS. 32 full-body animation cels of ONE SPECIES. Each row repeats the SAME creature at that evolutionary form through eight frames of ONE attack. Row 1: reference form 1/baby. Row 2: form 2/level 25. Row 3: form 3/level 50. Row 4: form 4/level 75. Preserve each form's anatomical identity, material, color, and ornamentation within its row. No growth or evolution from column to column.
All creatures FACE RIGHT in a consistent three-quarter side view. Body core stays at the same cell-relative location, feet planted at a consistent baseline except specifically lifted limbs. Fixed camera and body scale within each row. Full silhouette must fit inside the central 68% of BOTH cell width and height, with generous actual transparent gutters. No part, tail, wing, glow or particle may enter another cell. No ground or drawn shadow. Every sprite has transparent background.
Painting style: match the reference's polished hand-painted fantasy companions, crisp dark outlines, readable faces and anatomical joints. Draw REAL ANATOMICAL POSE CHANGES across frames: hinge jaws, bend elbows and knees, rotate wings at shoulders, curl tails. Do not merely translate, scale, tilt, stretch or repaint the whole creature. These will play as a flipbook, so limb positions must be clearly different in neighboring frames.
Anatomy: Pearl ivory moth with wing eyes. Animate the TWO WINGS at their shoulder joints, not the complete insect as a flat card. Wing shape and foreshortening change dramatically on each wingbeat. Antennae bend and six little legs tuck or extend.
The EIGHT COLUMNS are frames 0 through 7, left to right. Apply this exact same motion sequence in ALL FOUR rows:
0: wings rest diagonally outward. 1: both wings rotate high above shoulders, legs start to tuck. 2: wings fold almost together overhead, antennae bend back. 3: powerful downstroke, both wings opened fully sideways with wing-eye patterns visible, legs tuck, abdomen bends toward RIGHT. 4: wings sweep downward below body, visibly foreshortened edge-on, antennae flick forward. 5: wings lift halfway, legs extend. 6: wings return to diagonal spread. 7: resting wing posture. Head/body location remains nearly fixed while wing angles and limbs change.
No emitted projectiles, beams, blast effects, speed lines, labels, letters, numbers, frame borders or panels. Only the 32 isolated creature cels. Clear wide-open jaws or extreme limb positions in attack frames 2,3,4 must be visibly different from closed-mouth rest frames 0 and 7. Do NOT fill multiple cells with the same standing pose. Keep the complete creature in every frame.
```

Spacing revision, saved as `Mg-attack-v2.png`:

```text
Use case: precise-object-edit
Edit target: this 8-column by 4-row attack animation sheet. Preserve ALL 32 animation cels, every character identity and evolution, and the visibly different jaws, wings, legs, paws and tails in each cel. This is a technical sprite atlas cleanup, not a redesign.
Keep EXACTLY EIGHT equal-width columns and FOUR equal-height rows on the same 2:1 landscape canvas. Shrink EACH complete cel by about 25% so all limbs, open mouths, tongues, raised tails and glows fit within the central 64% of its cell. Every cell must have fully empty transparent gutters, at least 15% clear space on all four sides. No part of a sprite may enter an adjacent cell or touch the canvas edge. Restore any tips clipped by the current cell boundary while keeping them inside the safe area.
Keep each creature's HEAD/THORAX at the same normalized point (50% across, 55% down) inside its cell across all eight columns of a row. Fins and wings change pose around that fixed body core; do not vertically recenter based on the wing/tail silhouette.
Remove all white, gray, yellow or colored background matte and all stray gutter pixels. Genuine alpha transparency: empty background and gutters must have alpha 0. Keep only the creature and a very tight local glow on its actual body. No background, drawn shadows, panels, text, frame lines, emission effects or motion trails. Maintain the original painted detail and eight distinct anatomical poses in each of the four evolutionary rows.
```

### Cu · Coppercoil

Reference: `../evolution-transition-v2.png`.

Initial generation, saved as `Cu-attack-v1.png`:

```text
Use case: stylized-concept
Asset type: traditionally drawn 2D ATTACK ANIMATION sprite sheet, not a character lineup.
Reference image: use ONLY species Coppercoil, which is ROW 2 in the reference. The reference's first FOUR columns are its four evolutionary forms; ignore the fifth/last evolution completely.
Create a NEW 2:1 landscape canvas with EXACTLY EIGHT EQUAL COLUMNS and FOUR EQUAL ROWS. 32 full-body animation cels of ONE SPECIES. Each row repeats the SAME creature at that evolutionary form through eight frames of ONE attack. Row 1: reference form 1/baby. Row 2: form 2/level 25. Row 3: form 3/level 50. Row 4: form 4/level 75. Preserve each form's anatomical identity, material, color, and ornamentation within its row. No growth or evolution from column to column.
All creatures FACE RIGHT in a consistent three-quarter side view. Body core stays at the same cell-relative location, feet planted at a consistent baseline except specifically lifted limbs. Fixed camera and body scale within each row. Full silhouette must fit inside the central 68% of BOTH cell width and height, with generous actual transparent gutters. No part, tail, wing, glow or particle may enter another cell. No ground or drawn shadow. Every sprite has transparent background.
Painting style: match the reference's polished hand-painted fantasy companions, crisp dark outlines, readable faces and anatomical joints. Draw REAL ANATOMICAL POSE CHANGES across frames: hinge jaws, bend elbows and knees, rotate wings at shoulders, curl tails. Do not merely translate, scale, tilt, stretch or repaint the whole creature. These will play as a flipbook, so limb positions must be clearly different in neighboring frames.
Anatomy: Copper ferret with cyan stripes and a long tail. Spine and neck flex, front paws reach and plant separately, hind knees bend, and the LONG TAIL curls then lashes over its back. Open mouth and whiskers at discharge; tail tips must visibly travel a large arc.
The EIGHT COLUMNS are frames 0 through 7, left to right. Apply this exact same motion sequence in ALL FOUR rows:
0: ferret seated/crouched, tail curled behind left, head facing RIGHT. 1: front paws plant wide and hind knees bend. 2: back arches, tail coils tightly high above spine, neck pulls back, jaw opens. 3: hind legs straighten, spine uncoils, neck and jaw reach forward RIGHT, tail lashes forward overhead, one front paw extended. 4: tail follows through far to the right, forepaws catch its weight, jaw open. 5: tail sweeps down to behind, neck retracts and jaw closes. 6: forelegs bend and hind feet settle. 7: resting curled-tail posture.
No emitted projectiles, beams, blast effects, speed lines, labels, letters, numbers, frame borders or panels. Only the 32 isolated creature cels. Clear wide-open jaws or extreme limb positions in attack frames 2,3,4 must be visibly different from closed-mouth rest frames 0 and 7. Do NOT fill multiple cells with the same standing pose. Keep the complete creature in every frame.
```

Spacing revision, saved as `Cu-attack-v2.png`:

```text
Use case: precise-object-edit
Edit target: this 8-column by 4-row attack animation sheet. Preserve ALL 32 animation cels, every character identity and evolution, and the visibly different jaws, wings, legs, paws and tails in each cel. This is a technical sprite atlas cleanup, not a redesign.
Keep EXACTLY EIGHT equal-width columns and FOUR equal-height rows on the same 2:1 landscape canvas. Shrink EACH complete cel by about 25% so all limbs, open mouths, tongues, raised tails and glows fit within the central 64% of its cell. Every cell must have fully empty transparent gutters, at least 15% clear space on all four sides. No part of a sprite may enter an adjacent cell or touch the canvas edge. Restore any tips clipped by the current cell boundary while keeping them inside the safe area.
Anchor the planted feet/tail base at 80% cell height in every column. Keep the body's root at 50% cell width. Raised limbs and opening mouths move relative to that consistent planted baseline. Do not recenter each cel by its bounding box.
Remove all white, gray, yellow or colored background matte and all stray gutter pixels. Genuine alpha transparency: empty background and gutters must have alpha 0. Keep only the creature and a very tight local glow on its actual body. No background, drawn shadows, panels, text, frame lines, emission effects or motion trails. Maintain the original painted detail and eight distinct anatomical poses in each of the four evolutionary rows.
```

### Si · Glassweaver

Reference: `../evolution-metalloid-v3.png`.

Initial generation, saved as `Si-attack-v1.png`:

```text
Use case: stylized-concept
Asset type: traditionally drawn 2D ATTACK ANIMATION sprite sheet, not a character lineup.
Reference image: use ONLY species Glassweaver, which is ROW 2 in the reference. The reference's first FOUR columns are its four evolutionary forms; ignore the fifth/last evolution completely.
Create a NEW 2:1 landscape canvas with EXACTLY EIGHT EQUAL COLUMNS and FOUR EQUAL ROWS. 32 full-body animation cels of ONE SPECIES. Each row repeats the SAME creature at that evolutionary form through eight frames of ONE attack. Row 1: reference form 1/baby. Row 2: form 2/level 25. Row 3: form 3/level 50. Row 4: form 4/level 75. Preserve each form's anatomical identity, material, color, and ornamentation within its row. No growth or evolution from column to column.
All creatures FACE RIGHT in a consistent three-quarter side view. Body core stays at the same cell-relative location, feet planted at a consistent baseline except specifically lifted limbs. Fixed camera and body scale within each row. Full silhouette must fit inside the central 68% of BOTH cell width and height, with generous actual transparent gutters. No part, tail, wing, glow or particle may enter another cell. No ground or drawn shadow. Every sprite has transparent background.
Painting style: match the reference's polished hand-painted fantasy companions, crisp dark outlines, readable faces and anatomical joints. Draw REAL ANATOMICAL POSE CHANGES across frames: hinge jaws, bend elbows and knees, rotate wings at shoulders, curl tails. Do not merely translate, scale, tilt, stretch or repaint the whole creature. These will play as a flipbook, so limb positions must be clearly different in neighboring frames.
Anatomy: Translucent violet glass spider with eight jointed legs and a crystal abdomen. Six rear legs anchor the body. TWO FRONT LEGS independently lift, fold at knees, draw silk backward, then fling forward while mandibles open. Abdomen tilts and spinnerets contract.
The EIGHT COLUMNS are frames 0 through 7, left to right. Apply this exact same motion sequence in ALL FOUR rows:
0: eight legs rest spread with front legs down. 1: front pair of legs lift high at shoulders, six rear legs brace. 2: raised front legs fold backward at their knees, pulling a short silk thread taut; abdomen lifts. 3: front legs sharply extend toward RIGHT, mandibles open, spinnerets contract and abdomen dips. 4: front legs at full forward extension with splayed tips, rear knees flex absorbing recoil. 5: front legs bend back toward head, mandibles close. 6: front feet lower to ground. 7: relaxed eight-leg stance. Body itself stays anchored rather than moving as a whole.
No emitted projectiles, beams, blast effects, speed lines, labels, letters, numbers, frame borders or panels. Only the 32 isolated creature cels. Clear wide-open jaws or extreme limb positions in attack frames 2,3,4 must be visibly different from closed-mouth rest frames 0 and 7. Do NOT fill multiple cells with the same standing pose. Keep the complete creature in every frame.
```

Spacing revision, saved as `Si-attack-v2.png`:

```text
Use case: precise-object-edit
Edit target: this 8-column by 4-row attack animation sheet. Preserve ALL 32 animation cels, every character identity and evolution, and the visibly different jaws, wings, legs, paws and tails in each cel. This is a technical sprite atlas cleanup, not a redesign.
Keep EXACTLY EIGHT equal-width columns and FOUR equal-height rows on the same 2:1 landscape canvas. Shrink EACH complete cel by about 25% so all limbs, open mouths, tongues, raised tails and glows fit within the central 64% of its cell. Every cell must have fully empty transparent gutters, at least 15% clear space on all four sides. No part of a sprite may enter an adjacent cell or touch the canvas edge. Restore any tips clipped by the current cell boundary while keeping them inside the safe area.
Anchor the planted feet/tail base at 80% cell height in every column. Keep the body's root at 50% cell width. Raised limbs and opening mouths move relative to that consistent planted baseline. Do not recenter each cel by its bounding box.
Remove all white, gray, yellow or colored background matte and all stray gutter pixels. Genuine alpha transparency: empty background and gutters must have alpha 0. Keep only the creature and a very tight local glow on its actual body. No background, drawn shadows, panels, text, frame lines, emission effects or motion trails. Maintain the original painted detail and eight distinct anatomical poses in each of the four evolutionary rows.
```

### Nt · Needletail

Reference: `../evolution-carbon-v2.png`.

Initial generation, saved as `Nt-attack-v1.png`:

```text
Use case: stylized-concept
Asset type: traditionally drawn 2D ATTACK ANIMATION sprite sheet, not a character lineup.
Reference image: use ONLY species Needletail, which is ROW 2 in the reference. The reference's first FOUR columns are its four evolutionary forms; ignore the fifth/last evolution completely.
Create a NEW 2:1 landscape canvas with EXACTLY EIGHT EQUAL COLUMNS and FOUR EQUAL ROWS. 32 full-body animation cels of ONE SPECIES. Each row repeats the SAME creature at that evolutionary form through eight frames of ONE attack. Row 1: reference form 1/baby. Row 2: form 2/level 25. Row 3: form 3/level 50. Row 4: form 4/level 75. Preserve each form's anatomical identity, material, color, and ornamentation within its row. No growth or evolution from column to column.
All creatures FACE RIGHT in a consistent three-quarter side view. Body core stays at the same cell-relative location, feet planted at a consistent baseline except specifically lifted limbs. Fixed camera and body scale within each row. Full silhouette must fit inside the central 68% of BOTH cell width and height, with generous actual transparent gutters. No part, tail, wing, glow or particle may enter another cell. No ground or drawn shadow. Every sprite has transparent background.
Painting style: match the reference's polished hand-painted fantasy companions, crisp dark outlines, readable faces and anatomical joints. Draw REAL ANATOMICAL POSE CHANGES across frames: hinge jaws, bend elbows and knees, rotate wings at shoulders, curl tails. Do not merely translate, scale, tilt, stretch or repaint the whole creature. These will play as a flipbook, so limb positions must be clearly different in neighboring frames.
Anatomy: Silver-quilled charcoal porcupine. Feet brace, neck ducks, back quills articulate from flattened to fully raised, and a long quilled tail lifts, arches and snaps forward. Quills must visibly change angles while keeping their count and identity, jaw can briefly open.
The EIGHT COLUMNS are frames 0 through 7, left to right. Apply this exact same motion sequence in ALL FOUR rows:
0: four feet grounded, quills at low relaxed angle, tail behind LEFT, head faces RIGHT. 1: front legs spread and hind legs bend, head ducks. 2: back quills fan fully upright, tail raised high over rump, tail joints flex. 3: tail snaps forward over back toward RIGHT, front legs lock, hind legs extend, sharp quills point along forward trajectory. 4: tail fully forward and quills flared, neck low between shoulders. 5: tail drops behind, quills fold halfway. 6: head lifts and feet return closer together. 7: relaxed tail and quills.
No emitted projectiles, beams, blast effects, speed lines, labels, letters, numbers, frame borders or panels. Only the 32 isolated creature cels. Clear wide-open jaws or extreme limb positions in attack frames 2,3,4 must be visibly different from closed-mouth rest frames 0 and 7. Do NOT fill multiple cells with the same standing pose. Keep the complete creature in every frame.
```

Spacing revision, saved as `Nt-attack-v2.png`:

```text
Use case: precise-object-edit
Edit target: this 8-column by 4-row attack animation sheet. Preserve ALL 32 animation cels, every character identity and evolution, and the visibly different jaws, wings, legs, paws and tails in each cel. This is a technical sprite atlas cleanup, not a redesign.
Keep EXACTLY EIGHT equal-width columns and FOUR equal-height rows on the same 2:1 landscape canvas. Shrink EACH complete cel by about 25% so all limbs, open mouths, tongues, raised tails and glows fit within the central 64% of its cell. Every cell must have fully empty transparent gutters, at least 15% clear space on all four sides. No part of a sprite may enter an adjacent cell or touch the canvas edge. Restore any tips clipped by the current cell boundary while keeping them inside the safe area.
Anchor the planted feet/tail base at 80% cell height in every column. Keep the body's root at 50% cell width. Raised limbs and opening mouths move relative to that consistent planted baseline. Do not recenter each cel by its bounding box.
Remove all white, gray, yellow or colored background matte and all stray gutter pixels. Genuine alpha transparency: empty background and gutters must have alpha 0. Keep only the creature and a very tight local glow on its actual body. No background, drawn shadows, panels, text, frame lines, emission effects or motion trails. Maintain the original painted detail and eight distinct anatomical poses in each of the four evolutionary rows.
```

### F · Vipersprig

Reference: `../evolution-halogen-v2.png`.

Initial generation, saved as `F-attack-v1.png`:

```text
Use case: stylized-concept
Asset type: traditionally drawn 2D ATTACK ANIMATION sprite sheet, not a character lineup.
Reference image: use ONLY species Vipersprig, which is ROW 2 in the reference. The reference's first FOUR columns are its four evolutionary forms; ignore the fifth/last evolution completely.
Create a NEW 2:1 landscape canvas with EXACTLY EIGHT EQUAL COLUMNS and FOUR EQUAL ROWS. 32 full-body animation cels of ONE SPECIES. Each row repeats the SAME creature at that evolutionary form through eight frames of ONE attack. Row 1: reference form 1/baby. Row 2: form 2/level 25. Row 3: form 3/level 50. Row 4: form 4/level 75. Preserve each form's anatomical identity, material, color, and ornamentation within its row. No growth or evolution from column to column.
All creatures FACE RIGHT in a consistent three-quarter side view. Body core stays at the same cell-relative location, feet planted at a consistent baseline except specifically lifted limbs. Fixed camera and body scale within each row. Full silhouette must fit inside the central 68% of BOTH cell width and height, with generous actual transparent gutters. No part, tail, wing, glow or particle may enter another cell. No ground or drawn shadow. Every sprite has transparent background.
Painting style: match the reference's polished hand-painted fantasy companions, crisp dark outlines, readable faces and anatomical joints. Draw REAL ANATOMICAL POSE CHANGES across frames: hinge jaws, bend elbows and knees, rotate wings at shoulders, curl tails. Do not merely translate, scale, tilt, stretch or repaint the whole creature. These will play as a flipbook, so limb positions must be clearly different in neighboring frames.
Anatomy: Leafy green cobra-viper with a long segmented serpentine body. Animate coils unwrapping and tightening, neck flexing, a hinged jaw opening very wide, two fangs extending, tongue darting, and the leaf hood spreading. Body's tail base remains planted.
The EIGHT COLUMNS are frames 0 through 7, left to right. Apply this exact same motion sequence in ALL FOUR rows:
0: low resting coil, mouth closed, hood relaxed, head facing RIGHT. 1: lower coils tighten and neck rises into an S bend. 2: leaf hood spreads fully, head draws back, hinged lower jaw opens revealing fangs. 3: neck uncoils and head strikes toward RIGHT, mouth wide open, fangs down and tongue extended. 4: head maintains a forward channeling pose with jaw open, tongue retracting, hood at a different angle. 5: jaw closes halfway and neck bends back into S curve. 6: hood folds, neck lowers and coils gather. 7: resting closed-mouth coil.
No emitted projectiles, beams, blast effects, speed lines, labels, letters, numbers, frame borders or panels. Only the 32 isolated creature cels. Clear wide-open jaws or extreme limb positions in attack frames 2,3,4 must be visibly different from closed-mouth rest frames 0 and 7. Do NOT fill multiple cells with the same standing pose. Keep the complete creature in every frame.
```

Spacing revision, saved as `F-attack-v2.png`:

```text
Use case: precise-object-edit
Edit target: this 8-column by 4-row attack animation sheet. Preserve ALL 32 animation cels, every character identity and evolution, and the visibly different jaws, wings, legs, paws and tails in each cel. This is a technical sprite atlas cleanup, not a redesign.
Keep EXACTLY EIGHT equal-width columns and FOUR equal-height rows on the same 2:1 landscape canvas. Shrink EACH complete cel by about 25% so all limbs, open mouths, tongues, raised tails and glows fit within the central 64% of its cell. Every cell must have fully empty transparent gutters, at least 15% clear space on all four sides. No part of a sprite may enter an adjacent cell or touch the canvas edge. Restore any tips clipped by the current cell boundary while keeping them inside the safe area.
Anchor the planted feet/tail base at 80% cell height in every column. Keep the body's root at 50% cell width. Raised limbs and opening mouths move relative to that consistent planted baseline. Do not recenter each cel by its bounding box.
Remove all white, gray, yellow or colored background matte and all stray gutter pixels. Genuine alpha transparency: empty background and gutters must have alpha 0. Keep only the creature and a very tight local glow on its actual body. No background, drawn shadows, panels, text, frame lines, emission effects or motion trails. Maintain the original painted detail and eight distinct anatomical poses in each of the four evolutionary rows.
```

### Ne · Lanternray

Reference: `../evolution-noble-v2.png`.

Initial generation, saved as `Ne-attack-v1.png`:

```text
Use case: stylized-concept
Asset type: traditionally drawn 2D ATTACK ANIMATION sprite sheet, not a character lineup.
Reference image: use ONLY species Lanternray, which is ROW 1 in the reference. The reference's first FOUR columns are its four evolutionary forms; ignore the fifth/last evolution completely.
Create a NEW 2:1 landscape canvas with EXACTLY EIGHT EQUAL COLUMNS and FOUR EQUAL ROWS. 32 full-body animation cels of ONE SPECIES. Each row repeats the SAME creature at that evolutionary form through eight frames of ONE attack. Row 1: reference form 1/baby. Row 2: form 2/level 25. Row 3: form 3/level 50. Row 4: form 4/level 75. Preserve each form's anatomical identity, material, color, and ornamentation within its row. No growth or evolution from column to column.
All creatures FACE RIGHT in a consistent three-quarter side view. Body core stays at the same cell-relative location, feet planted at a consistent baseline except specifically lifted limbs. Fixed camera and body scale within each row. Full silhouette must fit inside the central 68% of BOTH cell width and height, with generous actual transparent gutters. No part, tail, wing, glow or particle may enter another cell. No ground or drawn shadow. Every sprite has transparent background.
Painting style: match the reference's polished hand-painted fantasy companions, crisp dark outlines, readable faces and anatomical joints. Draw REAL ANATOMICAL POSE CHANGES across frames: hinge jaws, bend elbows and knees, rotate wings at shoulders, curl tails. Do not merely translate, scale, tilt, stretch or repaint the whole creature. These will play as a flipbook, so limb positions must be clearly different in neighboring frames.
Anatomy: Pink-violet manta ray with two flexible wing fins, long tail and a luminous lure over its face. Animate each fin root and tip bending independently, mouth opens, lure swings forward and tail makes an S bend. Clearly different FIN POSES, not a flat picture rotated.
The EIGHT COLUMNS are frames 0 through 7, left to right. Apply this exact same motion sequence in ALL FOUR rows:
0: fins at a gentle diagonal, lure hangs above face, mouth closed, tail relaxed, facing RIGHT three-quarter. 1: fin roots lift and tips curve upward, tail curls. 2: fins fold high above body in a deep upstroke, lure swings toward front, mouth begins opening. 3: wide downstroke with fin tips below body, mouth open toward RIGHT, lure extended forward. 4: fins sweep fully downward and backward with strong foreshortening, tail curls opposite direction, mouth stays open to channel light. 5: fins lift halfway and mouth begins closing. 6: fins open diagonally, lure swings back. 7: relaxed fin and tail pose.
No emitted projectiles, beams, blast effects, speed lines, labels, letters, numbers, frame borders or panels. Only the 32 isolated creature cels. Clear wide-open jaws or extreme limb positions in attack frames 2,3,4 must be visibly different from closed-mouth rest frames 0 and 7. Do NOT fill multiple cells with the same standing pose. Keep the complete creature in every frame.
```

Spacing revision, saved as `Ne-attack-v2.png`:

```text
Use case: precise-object-edit
Edit target: this 8-column by 4-row attack animation sheet. Preserve ALL 32 animation cels, every character identity and evolution, and the visibly different jaws, wings, legs, paws and tails in each cel. This is a technical sprite atlas cleanup, not a redesign.
Keep EXACTLY EIGHT equal-width columns and FOUR equal-height rows on the same 2:1 landscape canvas. Shrink EACH complete cel by about 25% so all limbs, open mouths, tongues, raised tails and glows fit within the central 64% of its cell. Every cell must have fully empty transparent gutters, at least 15% clear space on all four sides. No part of a sprite may enter an adjacent cell or touch the canvas edge. Restore any tips clipped by the current cell boundary while keeping them inside the safe area.
Keep each creature's HEAD/THORAX at the same normalized point (50% across, 55% down) inside its cell across all eight columns of a row. Fins and wings change pose around that fixed body core; do not vertically recenter based on the wing/tail silhouette.
Remove all white, gray, yellow or colored background matte and all stray gutter pixels. Genuine alpha transparency: empty background and gutters must have alpha 0. Keep only the creature and a very tight local glow on its actual body. No background, drawn shadows, panels, text, frame lines, emission effects or motion trails. Maintain the original painted detail and eight distinct anatomical poses in each of the four evolutionary rows.
```

### Pu · Fissioncub

Reference: `../evolution-radioactive-v2.png`.

Initial generation, saved as `Pu-attack-v1.png`:

```text
Use case: stylized-concept
Asset type: traditionally drawn 2D ATTACK ANIMATION sprite sheet, not a character lineup.
Reference image: use ONLY species Fissioncub, which is ROW 3 in the reference. The reference's first FOUR columns are its four evolutionary forms; ignore the fifth/last evolution completely.
Create a NEW 2:1 landscape canvas with EXACTLY EIGHT EQUAL COLUMNS and FOUR EQUAL ROWS. 32 full-body animation cels of ONE SPECIES. Each row repeats the SAME creature at that evolutionary form through eight frames of ONE attack. Row 1: reference form 1/baby. Row 2: form 2/level 25. Row 3: form 3/level 50. Row 4: form 4/level 75. Preserve each form's anatomical identity, material, color, and ornamentation within its row. No growth or evolution from column to column.
All creatures FACE RIGHT in a consistent three-quarter side view. Body core stays at the same cell-relative location, feet planted at a consistent baseline except specifically lifted limbs. Fixed camera and body scale within each row. Full silhouette must fit inside the central 68% of BOTH cell width and height, with generous actual transparent gutters. No part, tail, wing, glow or particle may enter another cell. No ground or drawn shadow. Every sprite has transparent background.
Painting style: match the reference's polished hand-painted fantasy companions, crisp dark outlines, readable faces and anatomical joints. Draw REAL ANATOMICAL POSE CHANGES across frames: hinge jaws, bend elbows and knees, rotate wings at shoulders, curl tails. Do not merely translate, scale, tilt, stretch or repaint the whole creature. These will play as a flipbook, so limb positions must be clearly different in neighboring frames.
Anatomy: Dark brown bear cub with radiant golden crystal shoulders and claws. Animate shoulders, elbows, wrists, hind knees and hinged jaw. One front paw raises overhead then strikes down hard, the other braces, hind legs straighten then absorb the impact. Keep body identity and crystals stable.
The EIGHT COLUMNS are frames 0 through 7, left to right. Apply this exact same motion sequence in ALL FOUR rows:
0: four-footed bear stance, head faces RIGHT, jaw closed. 1: hind knees bend, left forepaw braces under chest, right shoulder rises. 2: RIGHT FOREPAW lifts high above head, elbow bent, wrist cocked, jaw opens in a growl. 3: raised paw swings down and forward toward RIGHT with extended claws, elbow straightens, hind legs extend. 4: striking paw plants hard on ground ahead of body, hind knees bend absorbing force, jaw wide open. 5: shoulder relaxes and paw starts returning under chest, jaw half closes. 6: both forepaws return to symmetrical stance. 7: restored four-footed closed-mouth stance.
No emitted projectiles, beams, blast effects, speed lines, labels, letters, numbers, frame borders or panels. Only the 32 isolated creature cels. Clear wide-open jaws or extreme limb positions in attack frames 2,3,4 must be visibly different from closed-mouth rest frames 0 and 7. Do NOT fill multiple cells with the same standing pose. Keep the complete creature in every frame.
```

Spacing revision, saved as `Pu-attack-v2.png`:

```text
Use case: precise-object-edit
Edit target: this 8-column by 4-row attack animation sheet. Preserve ALL 32 animation cels, every character identity and evolution, and the visibly different jaws, wings, legs, paws and tails in each cel. This is a technical sprite atlas cleanup, not a redesign.
Keep EXACTLY EIGHT equal-width columns and FOUR equal-height rows on the same 2:1 landscape canvas. Shrink EACH complete cel by about 25% so all limbs, open mouths, tongues, raised tails and glows fit within the central 64% of its cell. Every cell must have fully empty transparent gutters, at least 15% clear space on all four sides. No part of a sprite may enter an adjacent cell or touch the canvas edge. Restore any tips clipped by the current cell boundary while keeping them inside the safe area.
Anchor the planted feet/tail base at 80% cell height in every column. Keep the body's root at 50% cell width. Raised limbs and opening mouths move relative to that consistent planted baseline. Do not recenter each cel by its bounding box.
Remove all white, gray, yellow or colored background matte and all stray gutter pixels. Genuine alpha transparency: empty background and gutters must have alpha 0. Keep only the creature and a very tight local glow on its actual body. No background, drawn shadows, panels, text, frame lines, emission effects or motion trails. Maintain the original painted detail and eight distinct anatomical poses in each of the four evolutionary rows.
```

Alpha cleanup, saved as `Pu-attack-v3.png`:

```text
Edit this exact 8-column by 4-row animation sprite atlas. Keep every creature, every pose, evolution row, cell location, scale and planted foot location exactly as they are. Only remove the background: erase ALL gray matte, colored noise, colored ghosting and soft haze outside the creatures so that every cell has clean fully transparent alpha=0 empty space. Crisp clean cutout edges, retain the actual fur/armor and close body glow. No fog, no shadows, no background, no checkerboard. The entire empty canvas and gutters must be truly transparent. Do not redraw anatomy or change the layout. Preserve a 2:1 overall canvas.
```
