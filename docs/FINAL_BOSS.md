# The final boss night (backlog #40)

User, 2026-11-26: "only one boss will remain that is so big that is just summoning when all of the other mobs
and sub bosses are killed so it has all spotlights make scenematice entrance ... no towers will hit it right away
when he comeout or break the cave opening from where he's from and make him speak but slow and deep and scary
horrory ... the overall scenery will change after that cutscene ... the skies will turn red ... the pathway the
grass will rot the trees will rot like silent hill ... gradually transforming the environment in directional
from the final boss's origin, the boss can use skills such as stun the towers around him unleash powerfull
devastating negative effects that only parol tower and kampana tower can purify debuffs or stuns on their range
these towers has skills when they detect debuffs ... it comes with cooldown it will show above them the skill
picture and the cooldown on it optimize this and think thouroughly for this final boss night before unlocking
next town"

## Where it sits

The town's finale night (map 1: Christmas Eve, December 24) is the last night before the Stay / Move on choice
that unlocks the next town. Today the finale's last wave brings the three act bosses. Now they become the
sub-bosses: when every creature of the night, those three included, is dead, the night does not end. The
final boss is summoned. Dawn comes only when he falls. Each town has its own final boss (data per town);
map 1's is **Sitan, Lord of the Underworld** (Tagalog folklore: the keeper of the realm of the dead, master of
the four agents of evil). The harbor town gets its own later, with the same machinery.

## Flow (host decides, every peer plays it)

| Stage | What happens | Who |
|---|---|---|
| `fight` | The finale's ten waves (the only night with ten: CampaignRules.WAVE_PLAN). | host |
| `summon` | Night cleared on the finale: stage moves `fight -> summon` once (conditional transition, never twice). The night clock stops ("Dawn will not come"). Event `final_boss {lane, at}`. | host |
| cutscene | 28.5 s, the same on every peer from the event (`FinalBossRules.BEATS`: dark 0, spotlights 1.0, rumble 3.2, burst 5.0, speak 15.5, bleed 26.0, awake 28.5): letterbox, lights die, spotlights wake and sweep to the caves, rumble; at the burst BOTH twin caves blow apart at once (`broken_caves`) and leave a glowing pit from the underworld (`pit_at`, `FxKit.pit`); Sitan climbs out of it with real limb movement (`SitanClimb.pose_at`: hands grip the rim, a knee comes up, he hauls himself out and stands, impacts and a roar), cut between camera shots; his goons scramble out round him from 8.4 s; he speaks three lines, raises his arms: the sky bleeds red and the rot begins. Players cannot move; towers cannot fire at him. | all |
| `awake` | Letterbox out, title card, his bar. Sitan is targetable. He blinks in violet smoke in front of each standing neighbor's house (nearest first, 1.2 s, untargetable mid-blink) and smashes it: each blow shows on the house (`HouseHurt`: cracks, smoke, fire, tilting walls; the killing blow blasts it away from him, `HouseCrumble.blast`); then blinks back to his cave mouth and walks his lane to the store. His skills begin; each cast roots him 2.5 s, staff raised (the window to hit him). | host |
| goons | From the pit: a pack of `GOON_FIRST` (6) during the cutscene, then `GOON_PACK` (2) every `GOON_EVERY` (14 s) of the fight, never more than `GOON_ALIVE` (10) alive nor `GOON_TOTAL` (30) in all. Light creatures, their HP together a small share of his; each pays its bounty once (`_on_goon_killed`, never the night-ending `_on_killed`) and they all die with him. | host |
| `down` | He dies: his death scene (9.5 s, every peer): he kneels facing the camera and says his last line, light cracks out of him, he bursts, the rot heals and the sky clears, VICTORY; then the normal finale dawn (ending, Stay / Move on). If the store falls first, the night is lost as usual and the finale is tried again. | host |

Sitan is spawned at the start of the cutscene (so every peer has the node to animate) with `untargetable` on:
towers skip him, bullets pass through, skills wait. The host clears it at `awake`.

## Sitan

- Lane: the cave of the last sub-boss to die (fallback: the night's first open lane). Both twin caves break at once; the pit stays until the scene ends, and the caves are rebuilt when it does (also when the store falls first: `FinalScene.lost()` clears the red sky and the rot at that dawn).
- Size: about 8 m tall (three brutes). Slow (0.8 m/s), heavy steps that shake the camera when near.
- HP: `FinalBossRules.hp(s)` = a fixed base times the night's HP scaling and players (one boss, never capped).
- Store damage: a slam that takes a big share of the store; the fight must be won before he reaches it.
- Voice: the Sfx babble engine with a new `demon` voice: very low pitch, slow syllables, a sub-octave and a
  long reverb tail. Subtitles appear word by word in step with it. Original lines only:
  1. "So... this is the little light... that kept my children out of the dark."
  2. "Twenty-four nights... you lit your stars... you rang your bells."
  3. "Tonight... every light goes out."

## His skills (host, on a cycle; each warns for 1 s with a ground ring first)

| Skill | Effect | Radius | Cooldown |
|---|---|---|---|
| Gaze of the Pit | Every tower in range is **stunned** (no shots) | 12 m | 14 s |
| Blight | Every tower in range is **blighted**: half damage, fire rate 0.6x | 18 m | 20 s |
| Unmaking | The highest-level tower within 25 m: stunned 7 s **and** blighted | 25 m | 26 s |

Stun 5 s, blight 10 s (Unmaking 7 s stun). A tower already warded (just purified) ignores them.

## Purify: Parol and Kampana

Only these two cleanse. Each has the skill **Star's Mercy** (Parol: a burst of light rays) or **Angelus Toll**
(Kampana: a bell ring). It triggers by itself: when it is ready and any tower inside its range is stunned or
blighted, it cleanses every tower in its range and wards them for 3 s. Cooldown by level: 18 / 13 s, evolved (level 3)
8 s. Above each Parol and Kampana at night: a round icon with the skill's picture (a star, a bell);
while it recharges a dark sweep covers it and the seconds left sit on it. Stunned and blighted towers show
their own small icon (chains, a sickly drop) and tint.

Host decides (cooldowns live on the host); event `purify {from, pads}` plays the effect and clears the
statuses everywhere. Events `tower_fx {pads, kind, sec}` apply statuses everywhere.

## A voice from below (the month before him)

Added 2026-12-02. He used to appear out of nowhere on night 24, though his entrance lines talk about the month
("that kept my children out of the dark", "Twenty-four nights... you lit your stars"). Now he speaks at four
dawns before the finale, unnamed ("A voice from below"); the title card on night 24 names him. `OmenRules`
(pure, tested) picks at most one line per survived dawn, in order, never twice:

| Dawn | Line |
|---|---|
| The first night survived | "A little light... down here in my dark. How sweet." |
| After the Kapre Lord falls (night 6) | "My Kapre... sleeps. You will answer for every child." |
| After the Aswang Matriarch (night 15) | "Your light grows... I can see it from below." |
| After the Tikbalang King (night 23) | "Christmas Eve... I am coming up to meet you." |

The host puts the line in `s.night.omen` at dawn (NightDirector._finish); every peer's dawn screen shows it
(`OmenBanner`: the screen darkens, the words come one by one in his demon voice, `Sfx.omen`, then the report
is back; it never takes input). A wrecked dawn brings no line; it waits for a survived one. Heard lines are
kept in `s.campaign.omens`. The acts' bosses come only on their own nights now (WaveDirector.calendar), so
each line follows the fight it names. Preview: `res://tools/dawn_shot.tscn -- OUT_PREFIX kapre --testsave`.

## The nightmare (environment)

- Sky: tween to blood red over 3 s at the end of the cutscene (sky top, horizon, ground, fog, moon), the
  ambient light reddens, the stars go out.
- Rot: two global shader parameters, `rot_origin` (the cave) and `rot_radius` (grows from 0 at 3 m/s until
  it covers the town, about 40 s). Inside the front: the town's voxels (ground, paths, houses, trees) turn
  grey-brown and blackened with dark red veins; grass browns, darkens and droops. The edge is a soft band, so
  the change reads as a wave rolling out from the cave. Only the town's materials rot (a `rot_ok` material
  flag): people, creatures and towers do not.
- Cost: one global parameter write per frame while it moves, no per-node material changes, a few ALU ops
  per pixel; nothing new to compile at the moment it starts (the shader already has the branch).
- Dawn: the radius shrinks back to 0 over 6 s (healing toward the cave), the sky returns.

## Optimization budget

- Skills: one pass over the tower list (at most about 40) with squared distances, every 0.25 s, host only.
- Statuses: a small dictionary per tower; firing checks one float compare.
- Icons: one Sprite3D per Parol/Kampana with a radial-sweep shader (an instance uniform), textures drawn once
  and cached.
- Rubble: one MultiMesh, stops updating once landed (like HouseCrumble).
- Spotlights: three SpotLight3D without shadows plus additive cone meshes for the beams; freed after the fight.

## Build order (each slice tested, seen on screen, committed)

1. Rules (`FinalBossRules`): stage transitions, lane choice, timeline beats, HP, skills (targets, cooldowns),
   purify (trigger, cooldown by level), status math, rot radius over time. Tests.
2. Tower statuses and Purify with the icons; test flag to apply a status.
3. Night flow: summon after the finale clears, clock freeze, untargetable Sitan, skills on the host, his
   death ends the night. Test flag `--final-boss` (finale night, straight to the summon).
4. Sitan's model and walk; the cave breaking.
5. The cutscene: camera, letterbox, spotlights, voice and subtitles, title card.
6. The nightmare: sky, rot in the voxel and grass shaders, healing at dawn.
7. (user, during the build) His bar, the house tour by blinks, casting roots him, the staff and his own
   animations, the death scene. Balance: `test_a_strong_defense_beats_him_and_a_weak_one_does_not` uses
   `FinalBossRules.fight_seconds` (blinks and smashing per house, the lane slowed by the cast stalls).

All seven slices are done (2026-11-26).
