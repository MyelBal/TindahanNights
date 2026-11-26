# Tindahan Nights: stages, timeline and maps (plan, 2026-11-27)

User question: "plan out the stages of this or is this infinitely designed? which night ... triggering the
chapters ... should i unlock first the PureG to reach the christmas eve ... when is the ending and when is where
i continue playing and growing ... when this map finishes i can move on to other map biome with my progress and
store ... new customers new pods for the towers and new paths monsters here can be foreign".

## What the game does today

- Nights: 3 authored nights (data/waves.json), then `WaveDirector.endless_night`: each extra night has 20% more
  creatures, a rotating boss (Kapre Lord, Aswang Matriarch, Tikbalang King), two bosses from extra night 3 and
  a horde every third night. It never ends, and it only grows by adding creatures (one cause of the late lag).
- Chapters: 15 in `CampaignRules.CHAPTERS`, done in order, each with a perk. The last one is "Survive 14
  nights". After it the HUD says "Campaign complete" and play continues with nothing new.
- No calendar, no Christmas Eve, no ending scene, no second map.

## The plan: a calendar, three acts, a finale, then new towns

Map 1 is the barangay in December. Night N is December N. The Parol Beacon tower and the Christmas season
already fit. Each act ends on a boss night. Chapters move to the act that fits them.

| Act | Nights (Dec) | Chapters (goal) | Boss night | Gate to the next act |
|---|---|---|---|---|
| 1. Sari-sari | 1-6 | Open for business, The first night, Build a defense, Into the forest, Giant in the tree | 6: Kapre Lord | Defeat the Kapre Lord |
| 2. Moving up | 7-15 | Evolution, Little family, Moving up (Dale), Second home, Suki, Bright lights (Osev) | 15: Aswang Matriarch | Store is Osev |
| 3. Simbang Gabi | 16-23 (the nine dawn masses) | Barangay favorite, One week together (now "Survive 7 Simbang Gabi nights"), Open all night (PureG), a new "Noche Buena feast" (stock 5 holiday items) | 23: Tikbalang King | Store is PureG and every Act 3 chapter is done |
| Finale | 24: Christmas Eve | Forever partners: survive the Noche Buena siege | All three bosses, last wave | - |

Rules for the gates:
- The calendar keeps running. If a gate is not met when its boss night ends, the next night is a normal
  "advent" night at the same difficulty, and the HUD says what is missing ("Christmas Eve needs PureG").
  You never lose progress; you just cannot start the finale before you are ready.
- Yes: you must reach PureG (tier 4) before Christmas Eve. SN Save No (tier 5) stays optional, for after.

Difficulty: night N scales creature HP and damage, not only count. Counts stop growing at a cap per lane, so
late nights stay readable and the frame rate holds (see #34 A).

## The ending, and what comes after

- Christmas Eve dawn: an ending scene (Christmas morning at the store, the couple and the pets, the
  barangay's houses lit), then credits (`scripts/ui/credits.gd` exists).
- Then one choice:
  - **Stay in the barangay**: endless nights (today's endless rules, with the count cap), SN Save No,
    every upgrade still to buy. Nothing is lost.
  - **Move to a new town**: the next map, with your progress.

## New towns (one at a time, each its own calendar, acts and finale)

What you carry: money, unlocked towers and their levels, guns, armor, skills, pets, staff, chapter perks, the
store tier (the new town builds your store at the same tier). What starts fresh: placed towers, pads, lanes,
branches, the town's chapters and its creatures.

Each town brings: a bigger map, new lanes and pads, new customers and goods, one or two new towers, 8 to 10
new chapters with perks, a local creature roster, and a holiday finale. Folklore is public domain; all brand
names stay parodies.

| Town | Biome | Creatures (folklore) | Finale |
|---|---|---|---|
| 2. Harbor town (Southeast Asia) | Docks, stilt houses, a night market | Pontianak, Penanggalan, Toyol, Krasue, Jiangshi (hopping) | Lunar New Year |
| 3. Mountain village (Europe) | Snow, pine forest, a stone bridge | Draugr, Werewolf, Banshee, Krampus | Krampusnacht |
| 4. Desert bazaar (North Africa, Middle East) | Dunes, an oasis, tents | Ghoul, Djinn, Mummy, Sand serpent | Night of the full moon |
| 5. Neon city (Japan) | Alleys, a shrine, a train line | Kappa, Oni, Rokurokubi, Jorogumo | Obon |

## Build order (backlog #35, after #34)

1. Calendar and acts in CampaignRules: night to date, act gates, the HUD line, chapters remapped; tests.
2. Difficulty by HP and damage with a count cap per lane (with #34 A).
3. Christmas Eve finale night and the "not ready" advent rule; tests.
4. Ending scene, credits, the Stay / Move on choice.
5. Town 2 (Harbor town): map, lanes, pads, customers, 5 creatures, 1 new tower, chapters. Then the others.
