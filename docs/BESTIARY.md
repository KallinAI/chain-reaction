# Creature bestiary

The [element roster](../data/elements.json) has 118 playable species and 121 builds across eight board classes. Carbon accounts for four builds. All 358 forms use painted art.

Common and Uncommon forms change at **levels 25, 50 and 75**. Level 100 is the current cap. A companion keeps its player-given name, experience, element, and upgrade choices. Its saved level selects the form everywhere; no save migration or separate evolution purchase is needed. Ordinary level-based stat growth continues; forms add visual progression rather than another untested combat multiplier.

In the field guide, choose **EVOLUTIONS** or **PROFILE** on a species card you have met to see its forms, attack movements, and active. The stage sidebar shows the current form name and tier. Hover its name for the next evolution level.

The original 32 builds use dedicated drawn attack poses in all four forms: 1,024 cels in total. Jaws, wings, front legs, coils, quills, trunks, claws, ears and tentacles perform their species-specific attacks.

## Roster

### Alkali

#### Brineback · Na

A salt-bellied toad. Lobbed brine bombs splash and slow tightly packed foes.

[Data](../data/creatures/Na.json) · Common · lob · damage 22 per hit · rate 0.72/s · range 76

**Saltbelch:** Belch into the densest pack: 3.1x damage and 14 knockback in a radius of 40. Cost 14 Charge; cooldown 20s.

**Movement:** Throat swells, jaw opens, tongue thrusts; forelegs absorb the recoil. **Attack signature:** salt glob.

Lv 1: **Brineback** | Lv 25: **Saltcheek** | Lv 50: **Cragtoad** | Lv 75: **Reefback**

- **Salt Glands** (tier costs 20 / 45 / 90 / 165 Charge)
  1. Wide Cheeks: The splash grows: +9 radius and +15% splash damage.
  2. Crystal Crust: Hits permanently remove 0.8 armor.
  3. Brine Pools: Every 3rd lob leaves a brine pool: 5 damage/s for 3s, radius 22.
  4. **Saltstorm** (capstone): +35% damage; every lob leaves a brine pool, 7 wider.
- **Deep Croak** (tier costs 15 / 40 / 85 / 155 Charge)
  1. Sticky Salts: Its slow is 15% stronger and lasts 1s longer.
  2. Long Tongue: +18% range; lobs fly 30% faster, so they miss less.
  3. Big Gulp: Saltbelch hits a 14 wider area and costs 4 less.
  4. **Thunderbelch** (capstone): Saltbelch recharges 6s faster; every 3rd lob stuns its targets for 0.6s.
#### Cinderkit · Li

A nimble ember fox. Every fourth spark splashes a nearby pack.

[Data](../data/creatures/Li.json) · Common · bolt · damage 11 per hit · rate 1.25/s · range 78

**Foxfire:** For 5s, attack 90% faster with 15% more range. Cost 12 Charge; cooldown 18s.

**Movement:** Orange ember fox with a white chest and flame-tipped tail. Animate the right foreleg through shoulder, elbow and wrist, hind knees crouching, jaw opening and the tail fanning. **Attack signature:** ember paw.

Lv 1: **Cinderkit** | Lv 25: **Cinderfox** | Lv 50: **Embermane** | Lv 75: **Pyretail**

- **Emberheart** (tier costs 15 / 40 / 85 / 160 Charge)
  1. Hot Paws: The splash grows: +8 radius and +15% splash damage.
  2. Scorch Marks: Sparks set foes burning: 3 damage/s for 3s.
  3. Kindling: The splash fires every 2nd spark instead of every 4th.
  4. **Wildfire** (capstone): kills explode for 45% damage within 24, and burning foes take 25% more damage.
- **Quickstep** (tier costs 20 / 45 / 80 / 150 Charge)
  1. Twin Sparks: Fires at 1 extra target, but each spark deals 15% less.
  2. Bright Eyes: +15% range and +8% critical hit chance.
  3. Fox Trot: Foxfire lasts 3s longer.
  4. **Nine Lives** (capstone): Foxfire recharges 7s faster; +12% critical hit chance and +0.5x critical damage.
#### Kettlehorn · K

A hot-tempered mineral ram. Close pulses shove crowds and punish armor.

[Data](../data/creatures/K.json) · Uncommon · pulse · damage 9 per hit · rate 0.65/s · range 56

**Stampede:** Hit every foe in range for 3x damage and stun them for 0.75s. Cost 16 Charge; cooldown 24s.

**Movement:** Ivory wool ram with amber mineral curling horns. Neck hinges to lower the horns, forelegs lift independently, hind hocks flex, and forehooves strike down. Horns remain attached to the turning head. **Attack signature:** magma horn.

Lv 1: **Kettlehorn** | Lv 25: **Kilnram** | Lv 50: **Magmaram** | Lv 75: **Craterhorn**

- **Ramguard** (tier costs 20 / 50 / 95 / 170 Charge)
  1. Crushing Charge: Pulses permanently remove 1 armor.
  2. Heavy Horns: +20% damage; it shoves every 2nd pulse instead of every 3rd.
  3. Sturdy Hooves: +12% range; pulses slow foes 20% for 1s.
  4. **Mountain King** (capstone): +35% damage; every 3rd pulse stuns for 0.4s.
- **Steamheart** (tier costs 15 / 40 / 90 / 165 Charge)
  1. Scalding Air: Pulses scald: 3 damage/s for 2s.
  2. Quick Temper: +20% attack rate; scalds last 1s longer.
  3. Rolling Boil: Stampede's stun lasts 0.5s longer, and it costs 4 less.
  4. **Boiling Point** (capstone): every 4th pulse erupts for 120% damage within 78; Stampede recharges 6s faster.
#### Sunbelly · Cs

An axolotl with a little sun inside. Every third lob scatters burning starlets.

[Data](../data/creatures/Cs.json) · Uncommon · lob · damage 36 per hit · rate 0.5/s · range 88

**Solar Molt:** Scorch a radius-38 pack for 2.5x damage. Leave a 10 damage/s sunpool for 5s. Cost 20 Charge; cooldown 26s.

**Movement:** Golden-orange axolotl with solar frilled gills and a large translucent finned tail. Animate individual external gill fronds, hinged jaw, throat and forefeet; tail fin curls then fans. **Attack signature:** solar star.

Lv 1: **Sunbelly** | Lv 25: **Sunfrill** | Lv 50: **Solargill** | Lv 75: **Dawncrest**

- **Little Sun** (tier costs 20 / 50 / 100 / 180 Charge)
  1. Falling Stars: Each scatter throws 2 more starlets.
  2. Sunspots: Burns deal 3 more damage/s.
  3. Solar Flare: Starlets scatter every 2nd lob instead of every 3rd.
  4. **Daybreak** (capstone): starlets deal 20% more; kills explode for 60% damage within 30.
- **Sundancer** (tier costs 20 / 45 / 95 / 175 Charge)
  1. Warm Blood: +20% attack rate; lobs fly 30% faster.
  2. Long Gills: +18% range; Solar Molt's sunpool lasts 2s longer.
  3. Heat Haze: Lobs slow foes 25% for 2s.
  4. **Twin Suns** (capstone): +1 target; the sunpool is 10 wider; Solar Molt recharges 5s faster.

### Earth

#### Glimmermoth · Mg

A moth with dazzling wing-eyes. Tags two foes and briefly stuns every fourth flutter.

[Data](../data/creatures/Mg.json) · Common · bolt · damage 7 per hit · rate 1.1/s · range 78

**Whiteout:** Flash every foe in range for 1.8x damage and a 1s stun. Cost 14 Charge; cooldown 24s.

**Movement:** Wings lift, fold and sweep down from the shoulders; legs tuck and antennae flick. **Attack signature:** moon dust.

Lv 1: **Glimmermoth** | Lv 25: **Pearlwing** | Lv 50: **Moonveil** | Lv 75: **Lunar Lace**

- **Moon Wings** (tier costs 15 / 40 / 85 / 160 Charge)
  1. Third Eye: Flutters at 1 extra target.
  2. Pearl Dust: Marks every 2nd flutter instead of every 3rd.
  3. Lingering Glare: Marks last 2s longer and make foes take 5% more damage.
  4. **Blinding Swarm** (capstone): +25% damage; stuns every 3rd flutter instead of every 4th, and they last 0.25s longer.
- **Flashdance** (tier costs 20 / 45 / 90 / 155 Charge)
  1. Mirror Wings: Deals 50% more damage to marked foes.
  2. Quick Wings: +20% attack rate and +10% range.
  3. Afterimage: All its stuns, Whiteout's included, last 0.5s longer.
  4. **False Dawn** (capstone): Whiteout recharges 8s faster; every 5th flutter flashes everything within 78 for 70% damage.
#### Chalkshell · Ca

A gentle chalk tortoise. Slowing pulses and a small damage aura shelter its neighbors.

[Data](../data/creatures/Ca.json) · Common · pulse · damage 4.5 per hit · rate 0.65/s · range 60

**Safe Haven:** For 5s, double the strength of its support aura and extend it to the whole squad. Cost 14 Charge; cooldown 25s.

**Movement:** Cream chalk tortoise with a rocky coral shell and four jointed legs. Animate neck retracting into its shell, front knees bending and both forefeet rising then stamping; the shell itself remains rigid. **Attack signature:** chalk tide.

Lv 1: **Chalkshell** | Lv 25: **Chalkridge** | Lv 50: **Reefshell** | Lv 75: **Coral Bastion**

- **Living Reef** (tier costs 15 / 35 / 80 / 150 Charge)
  1. Chalk Circles: Its aura reaches 14 farther and adds 3% more damage.
  2. Patient Heart: Earns 3 extra Charge each cleared wave.
  3. Shared Shelter: Its aura also gives +6% attack rate.
  4. **Sanctuary** (capstone): aura 60% stronger; Safe Haven lasts 3s longer.
- **Stone Tide** (tier costs 20 / 45 / 90 / 165 Charge)
  1. Cold Limestone: Its slow is 10% stronger and lasts 1s longer.
  2. Shellbeat: Deals 50% more damage to slowed foes.
  3. Broad Shell: +15% range; pulses strip 0.5 armor.
  4. **White Rapids** (capstone): +40% damage; every 4th pulse stuns for 0.6s.
#### Rosemane · Sr

A crystal-antlered stag. Piercing light slows a line, then punishes slowed prey.

[Data](../data/creatures/Sr.json) · Uncommon · line · damage 14 per hit · rate 0.8/s · range 88

**Dawn Run:** For 7s, attack 80% faster with 35% more range. Cost 15 Charge; cooldown 24s.

**Movement:** Ivory deer with rose crystal antlers, flowing mane and slender jointed hooves. Hind hocks brace, one foreleg folds then spears forward, neck bows then extends, ears rotate. **Attack signature:** rose lance.

Lv 1: **Rosemane** | Lv 25: **Roseprong** | Lv 50: **Bloomstag** | Lv 75: **Briar Crown**

- **Rose Crown** (tier costs 20 / 45 / 95 / 170 Charge)
  1. Tall Branches: Light pierces 2 more foes.
  2. Winter Roses: Its slow is 15% stronger and lasts 0.5s longer.
  3. Thorned Light: Hits make foes take 12% more damage for 3s.
  4. **Royal Procession** (capstone): +1 target and +30% damage.
- **Meadowstride** (tier costs 15 / 40 / 85 / 160 Charge)
  1. First Light: Deals 60% more damage to foes at full health.
  2. Swift Hooves: Dawn Run lasts 2s longer and costs 3 less.
  3. Far Gaze: +15% range; light flies 30% faster.
  4. **Endless Dawn** (capstone): Dawn Run recharges 5s faster; +10% critical hit chance and +0.5x critical damage.
#### Bellroot · Ba

A flower-eared giant with a bell in its chest. Slow lobs build to a crowd-stopping roar.

[Data](../data/creatures/Ba.json) · Uncommon · lob · damage 18 per hit · rate 0.5/s · range 84

**Resonant Roar:** Roar at a radius-32 pack for 2.5x damage and a 1.6s stun. Cost 18 Charge; cooldown 28s.

**Movement:** Ivory flower-eared ELEPHANT with a floral back canopy and a long flexible trunk. The trunk is a jointed muscular limb: curl inward, raise in S curve, extend like a trumpet RIGHT, then curl back. Ears flap at their roots and front knees brace. **Attack signature:** bell bloom.

Lv 1: **Bellroot** | Lv 25: **Petalbell** | Lv 50: **Bellgrove** | Lv 75: **Temple Bloom**

- **Bellflower** (tier costs 20 / 50 / 100 / 180 Charge)
  1. Petal Echo: The splash grows: +10 radius and +10% splash damage.
  2. Ringing Ears: Its stuns last 0.25s longer.
  3. Deep Chime: Stuns every 2nd lob instead of every 3rd.
  4. **Cathedral** (capstone): splash deals 35% more, and hits make foes take 20% more damage for 3s.
- **Rootsong** (tier costs 20 / 45 / 90 / 170 Charge)
  1. Restful Shade: Gains a support aura: allies within 84 get +10% range.
  2. Growing Rhythm: +25% attack rate; lobs fly 25% faster.
  3. Wide Roots: Its aura reaches 18 farther and also gives +6% damage.
  4. **Earth Choir** (capstone): Resonant Roar recharges 9s faster and hits a 14 wider pack.

### Metals

#### Lodestone · Fe

An iron-scaled pangolin. Twin magnetic scales strip armor; its active drags a crowd backward.

[Data](../data/creatures/Fe.json) · Common · bolt · damage 14 per hit · rate 0.85/s · range 78

**Magnetic Drag:** Pull every foe in range back 28 and slow them 40% for 3s. Bosses resist the pull. Cost 14 Charge; cooldown 22s.

**Movement:** Iron-scaled pangolin with cyan eyes, armored tail and four clawed jointed legs. Individual shoulder plates lift as a hinged fan; right claw rakes forward; tail braces behind. **Attack signature:** iron scale.

Lv 1: **Lodestone** | Lv 25: **Ironcurl** | Lv 50: **Magnetail** | Lv 75: **Lodestar Guard**

- **Iron Scales** (tier costs 20 / 45 / 90 / 165 Charge)
  1. Magnetized Claws: Hits remove 0.5 more armor.
  2. Lodestar: Hits splash foes within 20 for 35% damage.
  3. Dense Scales: Armored foes take another 25% more damage from it.
  4. **Iron Eclipse** (capstone): +35% damage; deals 50% more damage to bosses.
- **Northbound** (tier costs 15 / 40 / 85 / 155 Charge)
  1. Magnetic Wake: Hits make foes take 15% more damage for 3s.
  2. Compass Nose: +18% range; Magnetic Drag pulls 8 farther.
  3. Quick Burrow: Magnetic Drag recharges 5s faster and slows 15% more.
  4. **Polar Vortex** (capstone): +20% attack rate; every 4th volley shoves foes back 12; hits slow 20% for 2s.
#### Coppercoil · Cu

A coiled copper ferret. Lightning leaps between close foes; Short Circuit widens the chain.

[Data](../data/creatures/Cu.json) · Common · chain · damage 8 per hit · rate 0.95/s · range 76

**Short Circuit:** For 6s, attack 60% faster and chain to 3 extra foes. Cost 14 Charge; cooldown 22s.

**Movement:** Paws brace, spine arches, jaw opens and the long tail lashes overhead. **Attack signature:** copper arc.

Lv 1: **Coppercoil** | Lv 25: **Sparkcoil** | Lv 50: **Voltwhisker** | Lv 75: **Stormweasel**

- **Live Wire** (tier costs 20 / 45 / 90 / 165 Charge)
  1. Long Circuit: Lightning jumps to 1 more foe.
  2. Low Resistance: Each jump keeps 12% more of its damage.
  3. Copper Whiskers: Lightning leaps 15 farther between foes.
  4. **Thunderloop** (capstone): +2 jumps and +20% damage; the first foe hit is stunned for 0.25s.
- **Coilspring** (tier costs 15 / 40 / 85 / 160 Charge)
  1. Static Charge: Arcs make foes take 10% more damage for 2s.
  2. Crackling Fur: Deals 40% more damage to marked foes.
  3. Quick Coils: Short Circuit lasts 3s longer.
  4. **Storm Ferret** (capstone): Short Circuit recharges 6s faster; every 5th arc bursts for 80% damage within 52.
#### Anvilwing · Ti

A slate-armored beetle-bird. Heavy piercing feathers seek the strongest foe and punish elites.

[Data](../data/creatures/Ti.json) · Uncommon · line · damage 25 per hit · rate 0.48/s · range 106

**Skybreaker:** Strike the strongest foe for 4x damage and permanently remove 2 armor. Cost 16 Charge; cooldown 24s.

**Movement:** Slate steel owl-beetle bird with heavy cyan-edged feather wings. Wings articulate at shoulder, elbow and wrist; primary feathers fan independently. Talons grasp and beak hinges open. **Attack signature:** anvil feather.

Lv 1: **Anvilwing** | Lv 25: **Ironpinion** | Lv 50: **Titanwing** | Lv 75: **Skybreaker**

- **Titan Feathers** (tier costs 25 / 50 / 95 / 175 Charge)
  1. Split Scales: Feathers pierce 2 more foes.
  2. Siegebreaker: Deals 50% more damage to bosses.
  3. Heavy Pinions: +25% damage; hits permanently remove 1 armor.
  4. **Sky Anvil** (capstone): hits ignore armor; +10% critical hit chance and +0.5x critical damage.
- **High Perch** (tier costs 20 / 45 / 90 / 165 Charge)
  1. Marked Quarry: Its first target takes 20% more damage for 4s.
  2. Horizon Eyes: +18% range and +20% attack rate.
  3. Fast Recovery: Skybreaker costs 5 less and recharges 4s faster.
  4. **Falling Mountain** (capstone): +30% damage; every 3rd feather also hits foes within 22 for 45%.
#### Auricrow · Au

A raven with living gold feathers. Critical sparks and extra Charge reward finishing blows.

[Data](../data/creatures/Au.json) · Uncommon · bolt · damage 10 per hit · rate 1.1/s · range 92

**Golden Hour:** For 6s, gain 60% damage and attack 60% faster. Cost 16 Charge; cooldown 24s.

**Movement:** Dark raven with living gold feathers and cyan eyes. Right wing unfolds at shoulder/elbow, golden primaries fan, neck dips then beak opens, tail feathers splay. Distinct from a symmetric owl wingbeat: one wing flings its golden plumage forward. **Attack signature:** gold plume.

Lv 1: **Auricrow** | Lv 25: **Giltfeather** | Lv 50: **Goldcrest** | Lv 75: **Sunraven**

- **Gilded Talons** (tier costs 20 / 50 / 95 / 175 Charge)
  1. Keen Beak: +10% critical hit chance.
  2. Treasure Hunter: Kills give 1 more Charge.
  3. Gold Edge: Critical hits deal +0.75x.
  4. **Midas Touch** (capstone): +20% damage; finishes off non-boss foes below 12% health.
- **Fortune Wings** (tier costs 15 / 40 / 90 / 165 Charge)
  1. Nest Egg: Earns 4 extra Charge each cleared wave.
  2. Bright Horizon: +15% range and +15% attack rate.
  3. Golden Wake: Hits make foes take 10% more damage for 3s.
  4. **Golden Flock** (capstone): +1 target; Golden Hour lasts 3s longer.

### Metalloid

#### Glassweaver · Si

A living-glass spider. Twin silk shards slow two lanes while a reach aura helps its neighbors.

[Data](../data/creatures/Si.json) · Common · line · damage 7 per hit · rate 0.6/s · range 86

**Silk Prism:** Weave a radius-34 acid web: 3 damage/s for 5s. Slow the caught pack 45% for 4s. Cost 15 Charge; cooldown 24s.

**Movement:** Front legs draw back and throw the web while mandibles open and rear legs brace. **Attack signature:** glass thread.

Lv 1: **Glassweaver** | Lv 25: **Silkglass** | Lv 50: **Prismweaver** | Lv 75: **Web Oracle**

- **Glass Silk** (tier costs 20 / 45 / 90 / 160 Charge)
  1. Long Filaments: Silk shards pierce 2 more foes.
  2. Sticky Facets: Its slow is 15% stronger.
  3. Cutting Thread: +25% damage; shards strip 0.5 armor.
  4. **Prismatic Web** (capstone): +2 targets; hits make foes take 15% more damage for 3s.
- **Webkeeper** (tier costs 15 / 35 / 80 / 150 Charge)
  1. Shared Horizon: Its aura gives another +10% range.
  2. Wide Web: Its aura reaches 18 farther.
  3. Dewdrops: Silk Prism recharges 5s faster; its web lasts 2s longer.
  4. **World Weaver** (capstone): aura 70% stronger; the web is 12 wider.
#### Prismite · B

A crystal crab with one oversized claw. Marks one foe and sharpens nearby allies' critical hits.

[Data](../data/creatures/B.json) · Common · bolt · damage 5 per hit · rate 1/s · range 78

**Facet Flare:** Hit a radius-32 pack for 2x damage and mark them to take 35% more damage for 6s. Cost 12 Charge; cooldown 20s.

**Movement:** Violet crystal crab with one oversized prism claw, small opposite pincer and six jointed legs. Oversized claw shoulder rotates up, elbow extends and PINCER halves visibly hinge wide then snap shut. Rear feet stay anchored. **Attack signature:** prism facet.

Lv 1: **Prismite** | Lv 25: **Prismclaw** | Lv 50: **Facetback** | Lv 75: **Crowncrab**

- **Crystal Claw** (tier costs 15 / 40 / 85 / 160 Charge)
  1. Fracture Mark: Its marks make foes take 12% more damage.
  2. Sharp Facet: +30% damage and +8% critical hit chance.
  3. Lingering Glint: Its marks, Facet Flare's included, last 2s longer.
  4. **Shatterpoint** (capstone): deals double damage to marked foes.
- **Lucky Prism** (tier costs 15 / 35 / 80 / 150 Charge)
  1. Bright Shell: Its aura reaches 16 farther.
  2. Shared Glint: Its aura also gives +10% damage.
  3. Clear Angles: Facet Flare recharges 5s faster and costs 3 less.
  4. **Sevenfold Luck** (capstone): aura 70% stronger.
#### Echohare · Ge

A long-eared crystal rabbit. Twin echoes mark foes and its rhythm speeds nearby allies.

[Data](../data/creatures/Ge.json) · Uncommon · chain · damage 5 per hit · rate 0.8/s · range 82

**Resonance:** For 6s, strengthen its support aura by 75% and extend it to the whole squad. Cost 16 Charge; cooldown 26s.

**Movement:** Pale violet crystal rabbit with two exceptionally long faceted ears and a curled tail. Ears rotate at their roots, fold backward then clap forward; front paws lift and clap separately; hind ankles flex. **Attack signature:** echo pearl.

Lv 1: **Echohare** | Lv 25: **Chimehare** | Lv 50: **Crystal Jack** | Lv 75: **Resonant Crown**

- **Echo Chamber** (tier costs 20 / 45 / 90 / 160 Charge)
  1. Third Echo: Echoes jump to 1 more foe.
  2. Piercing Echo: Its marks make foes take 10% more damage.
  3. Tall Ears: +15% range; echoes leap 12 farther.
  4. **Hare Chorus** (capstone): +2 jumps and +35% damage.
- **Heartbeat** (tier costs 15 / 35 / 80 / 150 Charge)
  1. Quick Pulse: Its aura gives another +6% attack rate.
  2. Wide Rhythm: Its aura reaches 18 farther.
  3. Shared Courage: Its aura also gives +10% damage.
  4. **One Heart** (capstone): aura 60% stronger; Resonance lasts 3s longer.
#### Hexcap · Sb

A mushroom-octopus whose pulses expose whole crowds. Allies inside its spore halo hit harder.

[Data](../data/creatures/Sb.json) · Uncommon · pulse · damage 5 per hit · rate 0.55/s · range 62

**Hex Bloom:** Mark every foe in range to take 40% more damage for 5s and remove 1 armor. Cost 18 Charge; cooldown 26s.

**Movement:** Violet mushroom-octopus with a rigid rune-pattern cap and soft jointed curled tentacles. Tentacles curl inward under the cap, then unfurl radially with separate tips and lift the gill fringe. The cap must not merely scale or bob. **Attack signature:** hex sigil.

Lv 1: **Hexcap** | Lv 25: **Hexbloom** | Lv 50: **Rune Canopy** | Lv 75: **Elder Sigil**

- **Hex Garden** (tier costs 20 / 50 / 95 / 170 Charge)
  1. Lingering Hex: Its marks, Hex Bloom's included, last 2s longer.
  2. Rotting Hex: Pulses permanently remove 0.6 armor.
  3. Dark Gills: +30% damage and +20% range.
  4. **Broken Sigil** (capstone): its marks make foes take 15% more damage, and it deals 50% more to marked foes.
- **Spore Circle** (tier costs 15 / 40 / 85 / 160 Charge)
  1. Wider Circle: Its aura reaches 16 farther.
  2. Shared Spores: Its aura gives another +8% damage.
  3. Odd Fortune: Its aura also gives +6% critical hit chance; Hex Bloom costs 4 less.
  4. **Elder Hexcap** (capstone): aura 60% stronger; Hex Bloom recharges 8s faster.

### Lattice

#### Sootling · Gr

A soot-black kitten. Quick graphite claws pierce a line; Black Rain sprays a ring of shards.

[Data](../data/creatures/Gr.json) · Common · line · damage 11 per hit · rate 1/s · range 74

**Black Rain:** Scatter 8 shards around itself, each dealing 1x damage and piercing 4 foes. Cost 12 Charge; cooldown 18s.

**Movement:** Soot-black fluffy kitten/lynx with a smoky curled tail. Animate a sharp three-claw rake using shoulder/elbow/wrist and separate toes, hind legs bracing, neck ducking and tail curling. **Attack signature:** soot claw.

Lv 1: **Sootling** | Lv 25: **Sootpelt** | Lv 50: **Smokemane** | Lv 75: **Nightlynx**

- **Velvet Claws** (tier costs 15 / 40 / 85 / 160 Charge)
  1. Nine Points: +10% critical hit chance.
  2. Long Scratches: Claws pierce 2 more foes.
  3. Sharp Mittens: Critical hits deal +0.75x.
  4. **Midnight Pounce** (capstone): +20% damage; deals 60% more damage to foes at full health.
- **Sootstorm** (tier costs 20 / 45 / 90 / 165 Charge)
  1. Twin Scratches: Scratches 1 extra target.
  2. Soot Cloud: Scratches slow foes 20% for 1.5s.
  3. Heavy Rain: Black Rain recharges 4s faster and costs 4 less.
  4. **Black Blizzard** (capstone): +20% attack rate; every 5th scratch bursts for 100% damage within 48.
#### Buckyorb · Fu

A round graphite armadillo. Heavy shell-lobs splash and shove every third impact.

[Data](../data/creatures/Fu.json) · Common · lob · damage 22 per hit · rate 0.65/s · range 78

**Carbon Cage:** Trap a radius-34 pack: stun for 1.2s and deal 2.5x damage. Cost 15 Charge; cooldown 24s.

**Movement:** Round graphite armadillo with polygon shell plates, cyan seams, small face and four clawed feet. Shell plates hinge apart at the shoulders, forelegs tuck and extend, neck retracts then mouth opens. Do not simply rotate a ball image. **Attack signature:** bucky ball.

Lv 1: **Buckyorb** | Lv 25: **Buckyshell** | Lv 50: **Facetball** | Lv 75: **Craterback**

- **Roundhouse** (tier costs 20 / 45 / 90 / 165 Charge)
  1. Wide Roll: The splash grows 10 wider.
  2. Rolling Thunder: It shoves every 2nd lob instead of every 3rd, 8 farther.
  3. Dense Shell: +25% damage; lobs fly 25% faster.
  4. **Craterball** (capstone): +30% damage; every 3rd lob scatters 3 bursts at 35% damage within 18.
- **Pentagon Shell** (tier costs 15 / 40 / 85 / 160 Charge)
  1. Cracked Armor: Hits permanently remove 1 armor.
  2. High Bounce: +18% range; Carbon Cage traps a 10 wider pack.
  3. Tight Cage: Carbon Cage's stun lasts 0.5s longer.
  4. **Closed Cage** (capstone): Carbon Cage recharges 7s faster; hits make foes take 20% more damage for 3s.
#### Needletail · Nt

A long-tailed porcupine. Three silver quills fan across the lane, each piercing one foe.

[Data](../data/creatures/Nt.json) · Uncommon · line · damage 9 per hit · rate 0.75/s · range 100

**Pincushion:** Fan 14 quills around itself, each dealing 0.9x damage and piercing 3 foes. Cost 14 Charge; cooldown 22s.

**Movement:** Feet plant, quills fan upright and the jointed tail snaps forward over the back. **Attack signature:** silver quill.

Lv 1: **Needletail** | Lv 25: **Quillback** | Lv 50: **Silvercrest** | Lv 75: **Needle Crown**

- **Silver Quills** (tier costs 20 / 45 / 90 / 165 Charge)
  1. Barbed Ends: Quills pierce 1 more foe and slow 15% for 1s.
  2. Thread the Eye: +10% critical hit chance.
  3. Needle Points: +20% damage; critical hits deal +0.5x.
  4. **Silver Rain** (capstone): quills pierce 3 more foes; +25% damage.
- **Tailwind** (tier costs 15 / 40 / 85 / 160 Charge)
  1. Wide Fan: Fans 1 more quill, a little wider.
  2. Long Tail: +15% range; quills fly 30% faster.
  3. Quick Rattle: Pincushion recharges 5s faster.
  4. **Thousand Needles** (capstone): +20% attack rate; quills poison for 3 damage/s over 3s.
#### Crownfang · Dm

A diamond-crowned leopard. Slow, armor-piercing fangs finish weak foes from extreme range.

[Data](../data/creatures/Dm.json) · Uncommon · bolt · damage 42 per hit · rate 0.4/s · range 124

**Perfect Cut:** Bite the strongest foe for 4x damage. Finish non-boss foes at 20% HP or below. Cost 20 Charge; cooldown 26s.

**Movement:** Silver spotted snow leopard with diamond crown and long saber fangs. Hinged jaw opens wide, neck draws back and strikes, hind knees extend, one foreleg reaches and claws spread while the other braces. **Attack signature:** diamond fang.

Lv 1: **Crownfang** | Lv 25: **Diamond Prowl** | Lv 50: **Crownmane** | Lv 75: **Crystal Sovereign**

- **Diamond Crown** (tier costs 25 / 55 / 100 / 180 Charge)
  1. Clear Facets: +10% critical hit chance.
  2. Flawless Bite: Critical hits deal +0.75x.
  3. Royal Fangs: Its finishing threshold (bites and Perfect Cut) rises by 3% health.
  4. **Crown of Stars** (capstone): +25% damage; deals 80% more damage to elites.
- **Silent Stalker** (tier costs 20 / 50 / 95 / 170 Charge)
  1. Blood in Snow: Its first target takes 20% more damage for 4s.
  2. Patient Pounce: +20% attack rate; fangs fly 30% faster.
  3. Far Scent: +15% range; Perfect Cut costs 5 less.
  4. **Final Audience** (capstone): Perfect Cut recharges 9s faster; kills give 2 Charge.

### Halogen

#### Mireling · Cl

A leaf-eared frog. Sticky acid splashes nearby foes, eats armor, and keeps burning after impact.

[Data](../data/creatures/Cl.json) · Common · bolt · damage 6 per hit · rate 1/s · range 80

**Caustic Croak:** Coat every foe in range with acid: 9 damage/s for 4s and 1 armor removed. Cost 14 Charge; cooldown 20s.

**Movement:** Bright green leaf-eared frog with slender forearms and powerful hind knees. Cheek pouches inflate independently, throat swells, mouth hinges open and a short tongue flicks RIGHT; leaves fold and spread at their bases. **Attack signature:** acid leaf.

Lv 1: **Mireling** | Lv 25: **Leafcheek** | Lv 50: **Fernback** | Lv 75: **Canopy Croaker**

- **Acid Belly** (tier costs 15 / 40 / 85 / 160 Charge)
  1. Sharp Sap: Acid deals 2 more damage/s.
  2. Wide Spit: The splash grows 7 wider.
  3. Sour Scales: Hits remove 0.5 more armor.
  4. **Mireheart** (capstone): acid deals 3 more damage/s and stacks once more; when a soaked foe dies, its acid jumps to a foe within 36.
- **Leafsong** (tier costs 20 / 45 / 90 / 160 Charge)
  1. Sticky Leaves: Spit slows foes 25% for 2s.
  2. Quick Croak: +20% attack rate and +10% range.
  3. Long Rain: Acid lasts 2s longer.
  4. **Monsoon Choir** (capstone): every 3rd spit leaves an acid pool (3 damage/s for 3s, radius 20); Caustic Croak recharges 7s faster.
#### Sporefin · I

A teal newt with mushroom gills. Spore arcs poison a group; dying hosts pass the infection onward.

[Data](../data/creatures/I.json) · Common · chain · damage 4 per hit · rate 0.75/s · range 78

**Fever Bloom:** Infect every foe in range: 6 damage/s for 5s and 15% more damage taken for 4s. Cost 16 Charge; cooldown 24s.

**Movement:** Teal newt with translucent mushroom gills, four jointed feet and a broad finned tail. Animate gill fronds folding and flaring, head/hinged jaw, front elbows and tail's sinuous curve. **Attack signature:** spore pearl.

Lv 1: **Sporefin** | Lv 25: **Fevergill** | Lv 50: **Bloomfin** | Lv 75: **Fungal Sail**

- **Sporewake** (tier costs 15 / 40 / 85 / 160 Charge)
  1. Bitter Spores: Spores deal 2 more damage/s.
  2. Crowded Gills: Spores stack once more.
  3. Long Fever: Spores last 2s longer.
  4. **Bloom Without End** (capstone): infection jumps 20 farther; spores deal 2 more damage/s.
- **Fins and Fronds** (tier costs 20 / 45 / 90 / 160 Charge)
  1. Forked Fronds: Spore arcs jump to 1 more foe.
  2. Quick Swim: +20% attack rate; arcs leap 10 farther.
  3. Fever Pitch: Fever Bloom's mark is 10% stronger, and it costs 4 less.
  4. **Spore Chorus** (capstone): Fever Bloom recharges 8s faster; kills explode for 40% damage within 22.
#### Bogpuffer · Br

A floating fern-spined puffer. Brine lobs leave slowing acid pools where crowds will walk.

[Data](../data/creatures/Br.json) · Uncommon · lob · damage 8 per hit · rate 0.6/s · range 88

**Bog Breath:** Flood a radius-36 pack: 9 damage/s for 5s and a 40% slow for 3s. Cost 16 Charge; cooldown 24s.

**Movement:** Olive fern-spined floating pufferfish, green side fins, little mouth and tail. Individual fins hinge, tail flicks, lips form a round open nozzle and spines raise at roots while the belly inflates, then contracts. **Attack signature:** bog bubble.

Lv 1: **Bogpuffer** | Lv 25: **Fernpuff** | Lv 50: **Marshcrown** | Lv 75: **Bog Canopy**

- **Deep Bog** (tier costs 15 / 40 / 85 / 160 Charge)
  1. Sour Bubbles: Pools deal 2 more damage/s.
  2. Broad Puddles: Pools are 7 wider.
  3. Old Brine: Pools last 2s longer.
  4. **Drowned Garden** (capstone): pools deal 3 more damage/s; foes that die in them burst for 8 damage within 22 and leave a 2 damage/s pool.
- **Fernspines** (tier costs 20 / 45 / 90 / 160 Charge)
  1. Entangling Ferns: Its slow is 20% stronger.
  2. High Float: +18% range; lobs fly 30% faster.
  3. Thorn Spit: Lobs sting: 3 damage/s for 3s.
  4. **Endless Marsh** (capstone): Bog Breath recharges 8s faster and floods a 12 wider pack.
#### Vipersprig · F

A leafy lime viper. A focused venom beam strips armor continuously and leaves a short acid bite.

[Data](../data/creatures/F.json) · Uncommon · beam · damage 6 per second · rate 1/s · range 70

**Fang Frenzy:** Immediately reach full beam ramp. For 5s, gain 35% damage and one extra target. Cost 15 Charge; cooldown 23s.

**Movement:** Coils tighten, hood spreads, jaw hinges open and the neck strikes forward. **Attack signature:** venom vine.

Lv 1: **Vipersprig** | Lv 25: **Leafcoil** | Lv 50: **Canopy Cobra** | Lv 75: **Briarfang**

- **Venom Fangs** (tier costs 20 / 50 / 95 / 175 Charge)
  1. Deep Venom: Venom deals 2 more damage/s.
  2. Glass Teeth: The beam removes 0.35 more armor.
  3. Old Venom: Venom stacks once more.
  4. **Worldbite** (capstone): the beam ramps one step higher and finishes off non-boss foes below 12% health.
- **Verdant Coil** (tier costs 20 / 45 / 90 / 170 Charge)
  1. Patient Gaze: Switching targets keeps half the beam's ramp.
  2. Long Coil: +18% range; the beam ramps up 0.2 faster.
  3. Double Fang: Beams 1 extra target.
  4. **Spring Uncoiled** (capstone): Fang Frenzy lasts 3s longer and recharges 6s faster; the beam pierces the whole line for 30%.

### Noble

#### Lanternray · Ne

A little floating manta with a lantern lure. Its steady light grows stronger while it holds one foe.

[Data](../data/creatures/Ne.json) · Common · beam · damage 8 per second · rate 1/s · range 78

**High Tide:** Immediately reach full beam ramp and gain 30% range for 6s. Cost 15 Charge; cooldown 22s.

**Movement:** Fin roots and tips bend through an upstroke and downstroke; the lure swings forward. **Attack signature:** lantern current.

Lv 1: **Lanternray** | Lv 25: **Glimmerray** | Lv 50: **Twin Lantern** | Lv 75: **Starlace Manta**

- **Lantern Heart** (tier costs 20 / 45 / 90 / 165 Charge)
  1. Deep Light: The beam ramps one step higher.
  2. Quick Dawn: The beam ramps up 0.35 faster.
  3. Bright Lure: +25% damage; the beam slows foes 15% for 1s.
  4. **Lighthouse** (capstone): ramps one more step; foes within 18 of its target take 40% splash damage.
- **Gentle Current** (tier costs 15 / 40 / 85 / 155 Charge)
  1. Remembered Glow: Switching targets keeps half the beam's ramp.
  2. Wide Fins: +15% range; High Tide lasts 2s longer.
  3. Twin Lanterns: Beams 1 extra target.
  4. **Tide of Stars** (capstone): High Tide recharges 7s faster; the beam slows foes 20% for 2s.
#### Dreamdrift · Ar

A sleepy pink jellyfish. Gentle pulses slow a crowd, with a stronger dream-wave every fourth beat.

[Data](../data/creatures/Ar.json) · Common · pulse · damage 6 per hit · rate 0.6/s · range 62

**Dreamtide:** Stun every foe in range for 1.2s, then slow them 50% for 4s. Cost 15 Charge; cooldown 25s.

**Movement:** Sleepy pink-violet jellyfish with scalloped bell, soft mouth and long separate tentacles. Bell rim lobes fold inward then open, underside contracts, each tentacle curls upward then unfurls with different arcs. No whole-image squash. **Attack signature:** dream ripple.

Lv 1: **Dreamdrift** | Lv 25: **Dreambell** | Lv 50: **Reverie** | Lv 75: **Star Cathedral**

- **Deep Sleep** (tier costs 15 / 40 / 85 / 160 Charge)
  1. Long Dreams: Its slow lasts 1.5s longer.
  2. Drowsy Tide: Its slow is 15% stronger.
  3. Soft Bell: The dream-wave comes every 3rd pulse instead of every 4th.
  4. **Lucid Sea** (capstone): the dream-wave deals 60% more and reaches 20 farther; every 4th pulse stuns for 0.4s.
- **Cloud Dancer** (tier costs 15 / 35 / 80 / 150 Charge)
  1. Shared Dreams: Gains a support aura: allies within 84 get +10% range.
  2. Long Tendrils: +20% range; its aura reaches 10 farther.
  3. Lullaby: Dreamtide's stun lasts 0.4s longer.
  4. **Dreamkeeper** (capstone): Dreamtide recharges 8s faster; deals 50% more damage to slowed foes; aura 50% stronger.
#### Miragefox · Kr

A fox with three translucent tails. Twin homing lights confuse a crowd and occasionally mark it.

[Data](../data/creatures/Kr.json) · Uncommon · bolt · damage 9 per hit · rate 1.1/s · range 94

**False Stars:** For 6s, attack 45% faster and fire at 2 extra targets. Cost 16 Charge; cooldown 24s.

**Movement:** Pink-violet ethereal fox with translucent tails. Preserve tail count at each evolution, including the simple baby tail. Tails articulate at roots, coil behind, then sweep as a broad fan RIGHT while front paw gestures and ears angle. **Attack signature:** mirage flame.

Lv 1: **Miragefox** | Lv 25: **Twin Mirage** | Lv 50: **Trifold Fox** | Lv 75: **Moon Mirage**

- **Mirror Fangs** (tier costs 20 / 45 / 90 / 165 Charge)
  1. False Prey: Its marks make foes take 10% more damage.
  2. Sharp Reflections: +10% critical hit chance.
  3. Mirror Image: Marks every 2nd shot instead of every 3rd.
  4. **Hall of Mirrors** (capstone): +1 target; deals 50% more damage to marked foes.
- **Three Tails** (tier costs 15 / 40 / 85 / 160 Charge)
  1. Foxfire Trails: Shots burn: 3 damage/s for 3s.
  2. Far Glimmer: +15% range and +15% attack rate.
  3. Will-o'-Wisp: False Stars lasts 3s longer.
  4. **Nine Reflections** (capstone): False Stars recharges 7s faster; every 5th shot bursts for 70% damage within 52.
#### Starwhale · Xe

A slow cosmic whale. Its beam burns a whole corridor; full power spills starlight around the target.

[Data](../data/creatures/Xe.json) · Uncommon · beam · damage 10 per second · rate 1/s · range 100

**Eventide:** Hit a radius-32 pack for 2x damage, slow 50% for 4s, and leave a 6 damage/s field for 4s. Cost 20 Charge; cooldown 28s.

**Movement:** Violet cosmic whale with pale pleated throat, pectoral fins, tail flukes and star patterns. Jaw hinges very wide open toward RIGHT, throat pleats expand, fins rotate at roots, tail bends up then down. Mouth stays open in channel frames 2/3/4. **Attack signature:** galaxy stream.

Lv 1: **Starwhale** | Lv 25: **Comettail** | Lv 50: **Nebula Singer** | Lv 75: **Astral Leviathan**

- **Star Ocean** (tier costs 25 / 55 / 100 / 180 Charge)
  1. Long Wake: The lance deals 20% more down the line.
  2. Deep Current: The beam ramps one step higher.
  3. Bright Belly: +25% damage; starlight splashes 6 wider.
  4. **Milky Way** (capstone): starlight splashes 12 wider for 25% more; the lance deals 20% more.
- **Night Voyager** (tier costs 20 / 45 / 90 / 170 Charge)
  1. Old Memories: Switching targets keeps half the beam's ramp.
  2. Horizon Glimmer: The beam ramps up 0.3 faster.
  3. Far Song: +20% range; Eventide's field lasts 3s longer.
  4. **Gentle Eclipse** (capstone): Eventide recharges 9s faster; the beam makes foes take 15% more damage for 3s.

### Radioactive

#### Glowmoss · U

A cheerful glowing salamander. Irradiates one foe at a time and gathers extra Charge each wave.

[Data](../data/creatures/U.json) · Common · bolt · damage 7 per hit · rate 0.8/s · range 76

**Afterglow:** Irradiate every foe in range for 8 damage/s for 4s and slow them 25% for 3s. Cost 14 Charge; cooldown 22s.

**Movement:** Lime-spotted glowing salamander with leaf-like crest, curling moss tail and four jointed legs. Jaw hinges open, neck stretches, crest leaves unfold and tail tip spirals while fingers plant. **Attack signature:** moss wisp.

Lv 1: **Glowmoss** | Lv 25: **Glowsprout** | Lv 50: **Fernlight** | Lv 75: **Radiant Frond**

- **Glow Glands** (tier costs 15 / 40 / 85 / 160 Charge)
  1. Bright Moss: Radiation deals 2 more damage/s.
  2. Layered Light: Radiation stacks once more.
  3. Deep Glow: Radiation lasts 2s longer.
  4. **Green Comet** (capstone): +35% damage; when an irradiated foe dies, the radiation jumps to a foe within 48.
- **Gentle Gatherer** (tier costs 15 / 35 / 80 / 150 Charge)
  1. Moss Harvest: Earns 3 more Charge each cleared wave.
  2. Quick Scurry: +20% attack rate and +15% range.
  3. Warm Glow: Afterglow slows 15% more and recharges 4s faster.
  4. **Glowing Home** (capstone): gains a support aura (allies within 84 deal +12% damage); Afterglow recharges 4s faster.
#### Embercap · Th

A mushroom-shelled tortoise. Tosses slow spores that seed lasting radiation gardens.

[Data](../data/creatures/Th.json) · Common · lob · damage 4 per hit · rate 0.6/s · range 88

**Spore Garden:** Grow a radius-68 spore garden around itself, dealing 5 damage/s for 6s. Cost 14 Charge; cooldown 24s.

**Movement:** Mossy tortoise with luminous golden mushrooms growing on its rigid shell. Mushroom stalks bend elastically, caps tilt to expose gills, forelegs brace, neck draws back then extends. Actual stalk and cap movement, not a tilted whole tortoise. **Attack signature:** ember spore.

Lv 1: **Embercap** | Lv 25: **Mossback** | Lv 50: **Grovecap** | Lv 75: **Elder Grove**

- **Spore Orchard** (tier costs 15 / 40 / 85 / 160 Charge)
  1. Rich Spores: Gardens deal 2 more damage/s.
  2. Wide Caps: Gardens are 8 wider.
  3. Slow Growth: Gardens last 2s longer.
  4. **Elder Grove** (capstone): gardens deal 2 more damage/s; foes that die in them burst for 12 damage within 26 and leave a 2 damage/s patch.
- **Moss Walker** (tier costs 15 / 35 / 80 / 150 Charge)
  1. Fungal Blanket: Lobs slow foes 20% for 2s.
  2. Far Forage: +18% range and +20% attack rate.
  3. Mushroom Ring: Spore Garden recharges 5s faster.
  4. **Living Grove** (capstone): earns 5 extra Charge each cleared wave; Spore Garden costs 5 less.
#### Fissioncub · Pu

A bear cub with two bright shoulder cores. Short chains split between foes, and kills explode.

[Data](../data/creatures/Pu.json) · Uncommon · chain · damage 7 per hit · rate 0.65/s · range 78

**Split Second:** Burst into 10 shards at 0.8x damage, piercing 2 foes each. Gain 2 chain jumps for 5s. Cost 18 Charge; cooldown 24s.

**Movement:** Hind legs brace as a forepaw lifts, swings down and plants with a ground strike. **Attack signature:** fission spark.

Lv 1: **Fissioncub** | Lv 25: **Fissionpaw** | Lv 50: **Splitheart** | Lv 75: **Radiant Ursine**

- **Split Heart** (tier costs 15 / 40 / 85 / 160 Charge)
  1. Second Spark: Chains jump to 1 more foe.
  2. Wide Fission: Kill explosions reach 10 farther.
  3. Hot Shoulders: +25% damage; each jump keeps 10% more of its damage.
  4. **Chain Reaction** (capstone): kill explosions deal 50% more; +1 jump; each jump keeps 15% more.
- **Bear Hug** (tier costs 15 / 40 / 85 / 155 Charge)
  1. Crushing Hugs: Every 4th chain stuns for 0.4s.
  2. Hot Breath: Chains irradiate: 3 damage/s for 3s.
  3. Long Reach: +18% range and +20% attack rate.
  4. **Double Heartbeat** (capstone): Split Second lasts 3s longer and recharges 7s faster; every 5th chain bursts for 100% damage within 48.
#### Witherwing · Po

A black moth with lime-veined wings. Seeks weak prey; venom and executions carry its blight onward.

[Data](../data/creatures/Po.json) · Uncommon · bolt · damage 17 per hit · rate 0.65/s · range 104

**Last Light:** Hit every foe in range for 1.8x damage. Finish non-boss foes at 20% HP or below. Cost 18 Charge; cooldown 24s.

**Movement:** Black moth with lime-veined wings, skull markings and pale furry thorax. Distinct asymmetric attack: wing roots rise, elbow-like folds close, proboscis uncoils, wings snap open and tilt independently; antennae flex. **Attack signature:** wither dust.

Lv 1: **Witherwing** | Lv 25: **Duskflutter** | Lv 50: **Deathveil** | Lv 75: **Night Reaper**

- **Deathdust** (tier costs 20 / 50 / 95 / 175 Charge)
  1. Bitter Wings: Blight deals 2 more damage/s.
  2. Fatal Scent: Its finishing threshold (hits and Last Light) rises by 3% health.
  3. Black Pollen: Blight stacks once more.
  4. **Reaper Bloom** (capstone): finishing threshold +4% more; blight jumps 18 farther; kills explode for 50% damage within 26.
- **Last Flight** (tier costs 20 / 45 / 90 / 170 Charge)
  1. Moonlit Quarry: Deals 60% more damage to elites.
  2. Far Antennae: +18% range and +15% attack rate.
  3. Night Vision: +12% critical hit chance.
  4. **Nightfall** (capstone): Last Light recharges 8s faster; +20% damage and +0.5x critical damage.

## Expansion roster

Every element has a kit linked from the [roster](../data/elements.json). Common and Uncommon
creatures gain new forms at levels 25, 50, and 75. Rare creatures keep one form and have two
in-battle upgrade paths. Legendary creatures also keep one form and have their full kit from
the first deployment. All four rarity tiers gain XP and become stronger with level.

| Legendary | Class | Signature |
| --- | --- | --- |
| [Flashquake · Fr](../data/creatures/Fr.json) | Alkali | Slow volleys with broad knockback. Runaway Burst creates space around a dense pack. |
| [Fissionhorn · Cf](../data/creatures/Cf.json) | Radioactive | Defeated enemies release a burst. Foes killed by the burst can trigger more bursts. |
| [Phaseorb · Cn](../data/creatures/Cn.json) | Metals | A long beam adds a short-range pulse during sustained fire. Close Pass fires an immediate local pulse and extends the beam. |
| [Etchweaver · Ts](../data/creatures/Ts.json) | Halogen | Whenever its chain strips armor, the next jump reaches farther. Strip Cascade shreds and poisons a cluster. |
| [Voidbell · Og](../data/creatures/Og.json) | Noble | Builds beam power on a focus target and releases it in a burst when Voidbell defeats that target. |

Try these squads from the repository root:

```sh
# Marks and armor removal support long-range line attacks.
godot --path . -- --screen=stage --squad=Al,Tc,Ag,Ts
# Sustained beams and close-range bursts reward different placements.
godot --path . -- --screen=stage --squad=He,Fr,Cn,Og
# Fields and chain reactions reward holding enemies in the same area.
godot --path . -- --screen=stage --squad=N,Pm,Cm,Cf
```

These builds are available through development squads while campaign discovery is being designed.

## Design and validation

- Stable model IDs preserve existing ownership and saves. The four Carbon builds share the Carbon species slot.
- Attack effects, target selection, fields and actives remain data-driven.
- The original 32 builds use drawn attack cels. The expansion builds animate their painted sprites with the deforming sprite mesh.
- Attack windups run in simulation time. Recovery plus the following windup preserve attack cadence. Pausing freezes combat animation; speed controls advance it with the fight.
- Damage visuals use a separate visual random stream. Replay determinism remains covered by the rules and UI suites.
- Evolving builds record four forms in `evolutions`; see [the authoring guide](CREATURES.md).
- [Artwork and exact generation prompts](../assets/art/CREATURES.md).

Validation commands:

```sh
python3 tools/test.py unit creatures
python3 tools/test.py ui
python3 tools/test.py balance --ring=1 --runs=3
godot --path . --fixed-fps 60 -- --presentation-test=/tmp/towers_presentation
```

The presentation check draws every authored form and exercises each attack in a real battle renderer. The creature suite runs every playable kit, including both capstones where present. Campaign balance is checked separately.
