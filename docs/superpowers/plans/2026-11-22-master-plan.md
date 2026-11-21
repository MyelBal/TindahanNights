# Tindahan Nights: Master Plan (v2, 2026-11-22)

> **Execution:** Native (built directly in this session). Spec: `docs/design.md` (v2 scope section).

**Goal:** A Christmas-ready co-op game. Days run the sari-sari store in first person. Nights defend it in hybrid action tower defense. Pets bond with you and help. Memory chapters reward progress.

## Design principles (from research)

1. **Home that visibly grows.** Every night survived funds a visible store change: tier, paint, lights, sign, shelves, more product lines. That is the store-sim "watch it transform" hook, and it gives belonging: you defend what you built.
2. **Predictable core loop, surprise rewards.**
   - Day: serve, restock, count. Small surprises: tips, a suki's gift, a rare golden customer, a fake-receipt scammer.
   - Night: the wave preview is predictable; elite and boss spawns are the surprise.
3. **No grindy start.** Day 1 has a short timer and generous margins, and unlocks something every day.
4. **Hybrid tower defense.**
   - Players fight while traps and defenses hold the lanes.
   - Three lanes (north, east, west) to split between partners.
   - Defenses have trade-offs: cost vs coverage, slow vs damage.
   - Enemy types need different counters: tiyanak fast, kapre tanky, manananggal flying (ignores barricades), aswang walker.
5. **Co-op roles, equal value.**
   - Day: counter (cash and receipts) vs runner (restock and fetch).
   - Night: gunner vs caster. A downed partner gets revived.
6. **Pets = ownership.**
   - Rescued on expeditions, fed and petted at home with clear heart feedback.
   - Bond levels unlock a store perk and a night ability.
7. **Memories as milestones.**
   - Chapter 1 unlocks after night 1, and later chapters at later milestones.
   - Placeholders are public-domain lines; his real lines replace them.
8. **Compensation feedback everywhere.** Coin pops, cash register "ka-ching", day summary tally animation, level-up flashes, hit effects per material, screen shake on big hits.

## Phases

| Phase | Content | Status |
|---|---|---|
| A | Third-person camera: orbit, tilt, zoom; camera-relative controls | this session |
| B | GameState autoload: phase machine (day, summary, night, dawn), money, reputation, stock, listahan; host-authoritative with snapshot sync | this session |
| C | First-person controller and camera blend; store interior inside the real store building (counter at the window, shelves, bodega crates, register, warm bulb) | this session |
| D | Products catalog (8 Filipino staples, voxel models); shelf slots with visible stock; restock from bodega | this session |
| E | Customers at the window: random looks, order bubble, patience, queue of 3 | this session |
| F | Payments: cash change mini-game, GPera / Mayamaya Pay receipt check, utang listahan | this session |
| G | Day summary (tally, wholesale buying), transition to night | this session |
| H | Night: folklore creatures on the zombie code, 3 lanes, store HP, wave preview, revive | week 3 |
| I | Night shop: guns, melee, armor, skills, defenses (turrets, barricades, garlic and salt traps) | week 3 |
| J | Hit VFX and SFX per material (REEBOO hit spark MIT, SquigglyFish CC0, Kenney CC0 audio) | week 3 |
| K | Pets: rescue, feed and pet, bond levels, store perk, night assist | week 3–4 |
| L | Memory chapter 1 (classroom pen spin, montage, bike co-op) with Dialogue Manager 3 | week 4 |
| M | Store visual tiers; music; polish; real looks | week 5 |

## Library decisions
- **Camera:** my own rig, plus a tween blend between the FPS camera and the rig. Phantom Camera's 3D third-person mode needs editor setup; the code path is simpler and already working.
- **Customer AI:** a small GDScript state machine (5 states). LimboAI is reserved for night creatures if their behavior grows (GDExtension build must match 4.7).
- **Dialogue Manager 3:** for memories and customer lines (week 4).
- **VFX and audio packs:** week 3.

## Testing
- Pure logic (change math, receipt tells, order matching, economy, phase machine) is unit-tested headless.
- Scenes are verified with screenshot bursts and two-instance netplay runs.
