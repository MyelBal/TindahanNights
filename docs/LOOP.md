# Autonomous Dev Loop — Tindahan Nights

The overnight loop reads this file first on every wake-up. Keep it current: it is the only memory that survives a session reset.

## Mission
A Christmas 2026 gift (deadline **Dec 25**, feature-complete **Dec 18**). A co-op voxel game for the user and his girlfriend:
- sari-sari store days in first person
- Filipino-folklore night defense in third person
- pets
- memory chapters

It should feel like home, battlefield and keepsake, with reward and challenge at every step. Full spec: `docs/design.md` (read the "v2 scope" section). Phase plan: `docs/superpowers/plans/2026-11-22-master-plan.md`.

## User rules (must follow)
- **Never trigger permission prompts and never run destructive commands.** Do not delete files outside the repo or %APPDATA%, do not touch system settings. The user is away and cannot click Allow.
- **English-first game.** All UI and common game terms in English (Day 1, Wave 1, Exit, Shop...). Filipino only for names of things: sari-sari store, tindahan, bodega, utang/listahan, creature names, customer names, store tiers. The game font has no emoji, so use none.
- Free tools and libraries only. Prefer proven free libraries over building from scratch when they fit Godot 4.7.
- **No subagents.** Do all work in this session yourself.
- Caveman-terse chat. Commit after each working step. Never push or publish anywhere.
- Parody e-wallet names only (GPera, Mayamaya Pay); never real logos. No copyrighted songs or quotes.
- The memory placeholders are public-domain lines. The user adds real lines, voice and photos later.

## Per-iteration workflow (repeat every wake-up)
1. `git log --oneline -8`, then read this file's **Backlog** and **Learnings**.
2. Take the top unchecked backlog item. Write a 3-line plan in "Current" below.
3. Build it:
   - Pure logic goes in testable static classes with tests in `game/tests/` (TDD when practical).
   - Godot exe: `C:\Users\bauti\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe` (bash: `/c/Users/bauti/...`).
   - After adding a `class_name` script, run `--headless --path game --import`.
   - Tests: `--headless --path game -s res://tests/run_tests.gd`. All must pass. A file showing "no tests found" means a compile error.
4. **Play it as the tester.** Use these flags, then LOOK at the PNGs (scratchpad `shots/`):
   - `--solo`, `--host`, `--join=127.0.0.1`
   - `--bot`, `--storebot`, `--autopay`, `--fastday=12`
   - `--look=her|him`, `--yaw= --pitch= --zoom=`
   - `--shot=ABS.png --shot-at=S`, `--burst=N`, `--quit-at=S`, `--fps`
   - Effect toggles: `--no-ssao`, `--no-ssil`, `--no-fog`, `--no-glow`, `--no-dof`
   - Check online play with two instances: host, then join 127.0.0.1.
   - Fix what looks wrong or feels bad.
5. Export: `powershell -ExecutionPolicy Bypass -File tools/export_windows.ps1`. Smoke-test `export/TindahanNights.exe -- --solo ...`.
6. Commit. Update this file: tick the item, add a **Done log** line, add **Learnings**, and reorder the backlog if priorities changed.
7. If time is left, take the next item.

## Current
- (idle; next wake-up takes the top unchecked item)

## Previous
- (empty: write a plan here when starting an item)

## Backlog (priority order)
- [x] **T1. Real tower defense.** Done 2026-11-22 (follow-ups in T1b).
- [x] **T1b.** Target modes, wave preview, and evolve branch choice done 2026-11-22. Level 3 offers 2 forms: Plasma Gatling or Sumpit Sniper, Anito Spirit or Babaylan Flame, Meteor Mortar or Lantaka Battery, Holy Spring or Bawang Ward.
- [ ] ~~T1b original~~
  - Evolve branch choice (2 options at level 3).
  - Targeting mode toggle (first / strongest / nearest).
  - Tower sound effects.
  - Wave preview card (which lanes and creatures).
  - Pad marker icons on the minimap.
- [ ] ~~T1 original spec~~ (kept below for reference). Famous-TD feel.
  - TD-friendly terrain: clear winding enemy paths (lanes) from the map edges to the store, with no blockades. Creatures follow path waypoints, not straight lines.
  - Placeable **build pads** only, beside the paths.
  - Towers:
    - Turret (rapid fire).
    - Wizard tower (Albularyo mage, magic bolts with splash).
    - Cannon (slow, splash).
    - Salt-and-garlic tower (slow aura).
  - Money from kills (bounty) pays for building and upgrades.
  - Upgrade levels 1 -> 2 -> 3:
    - Each level changes the look slightly.
    - **Level 3 = EVOLVE:** a completely new, otherworldly form with a damage spike and a new mechanic (e.g. turret becomes a twin plasma gatling, wizard becomes an Anito spirit that chains lightning, cannon becomes a meteor mortar, salt becomes a holy-water fountain that freezes).
    - Evolve choice of 2 branches if time allows.
  - Click a tower: show its range circle, stats, upgrade/evolve/sell panel, and live damage numbers for that tower only. Unselected towers show no damage numbers.
  - Enemy health bars over every creature.
  - Pure rules in a `TowerRules` static class with tests: cost, upgrade cost, sell refund, targeting (first / strongest / nearest), DPS table.
- [x] **U1. Polished game shell.** Done 2026-11-22: minimap and full map (M), pause menu with saved settings, Fredoka font, app icon (.png/.ico), title intro.
- [x] **U1b. UI kit pass.** Done 2026-11-22: `UiKit` (tested), used by store_ui, tower_ui, hud and pause_menu. Was: One shared `UiKit` for buttons and panels (stamped borders, signage colors) used by every panel (store_ui, tower_ui, hud, pause). Sound on hover and click.
- [ ] **ORDER NOTE (2026-11-22, gift priority):** after T1b and U1b do J (audio and juice), then Save/load, T2 guns + shop, L memory chapter, K pets, T3 enemy tiers, S2 store tiers, C1 campaign/big world, S3 staff, A1 portals.
- [ ] ~~U1 original spec below~~
  - Circular minimap in a corner. It must not block play.
    - Marks: red for enemies, gold for the main store, pins for other stores and branches, players as arrows, tower pads.
    - Click it to open a full map.
  - Pause menu (Esc): Resume, Settings (volume, mouse sensitivity, quality, fullscreen), Controls, Quit to menu, Quit game.
  - Branded UI kit (not generic AI cards). Use the `impeccable`, `anti-flop-design-system` and `ui-ux-pro-max` skills for direction:
    - A custom theme: palette from the warm sari-sari signage (red, cream, teal, gold).
    - A display font plus a readable body font (Google Fonts, OFL).
    - Stamped or painted button shapes, consistent icons.
  - App icon (voxel store with a heart) for the .exe and window: set `config/icon` and the Windows export icon (.ico).
  - Intro: a short in-engine animated title sequence (camera flythrough of the barangay at dawn, logo stamp, "Press any key"). Skippable.
- [x] **C1 (part). Campaign chapters.** Done 2026-11-22: CampaignRules (tested), 13 chapters with goals and rewards, HUD goal line, completion banner, pause-menu Campaign page. Still open: lots and roads in the world, chapters unlocking memories (needs L2).
- [ ] **C1. Campaign and big world.**
  - A procedurally generated barangay world that extends in chunks (seeded, effectively infinite).
  - Nodes and lots (empty lots to buy for new stores, bases or shops), roads linking them.
  - Campaign chapters with goals (e.g. "Survive 3 nights", "Open your second store", "Reach Osev tier"), each unlocking a memory.
  - Portals (A1) connect distant lots.
- [x] **T2. Gun mechanics.** Done 2026-11-22: 4 guns, magazines, reload, 1-4 switching, Armory in the summary.
- [x] **T2b (part).** Walis melee, dash, heal pulse and armor tiers done 2026-11-22. Still open: tsinelas throw, bolo, per-gun models.
- [ ] ~~T2b original~~
  - Melee: walis tingting sweep, tsinelas throw, bolo slash.
  - Armor tiers: damage reduction.
  - Skills: dash, heal pulse.
  - A distinct gun model per type.
- [ ] ~~T2 original~~
  - Gun types: pistol, SMG, shotgun (spread), rifle (pierce), each with magazine size, reload time (R key + auto reload), fire rate, damage and spread.
  - Ammo HUD and reload animation.
  - Gun shop at dusk (buy and upgrade guns with day money and kill bounty).
  - Rules in a `GunRules` static class with tests.
- [x] **T3. Enemy tiers.** Done 2026-11-22: elites; Aswang Matriarch, Kapre Lord, Tikbalang King with abilities, crowns and a boss bar.
- [ ] ~~T3 original~~
  - Normal, elite (glowing aura, +HP), and named bosses with distinct looks and abilities: Boss Aswang (fast lunge, summons tiyanak), Boss Kapre (smoke cloud, tree slam), Tikbalang king.
  - Boss health bar at the top of the screen.
- [x] **H. Night defense core.** Done 2026-11-22. Leftovers moved to H2.
- [ ] **H2. Night depth.**
  - Navigation: creatures get stuck on trees and houses; use NavigationRegion3D baked at runtime or simple steering.
  - [x] Lane warning markers: pulsing red chevrons plus INCOMING at each lane mouth the night uses, during the build phase. Done 2026-11-22.
  - [x] Manananggal flyer: hovers, flies straight over houses to the store, cannons cannot hit it (TowerRules.hits_air, tested). Appears from night 2; endless nights add more. Done 2026-11-22.
  - [x] Night 4+ scaling: WaveDirector.endless_night (+20% creatures per night, more brutes, faster waves, rotating bosses, 2 bosses from night 6) and hp_mult (+12% HP per night). Done 2026-11-22.
  - Balance pass with real play: the store still falls on night 1 with only the circling bot. Rerun after shop defenses exist.
- [x] **S1. Bigger walk-in store (user request 2026-11-22).** Done 2026-11-22.
  - A larger sari-sari interior to walk around.
  - Aisles of shelves, a glass-front cabinet (estante), a softdrinks refrigerator with a door that opens and cold items inside, the counter, the bodega.
  - The exterior footprint grows to match.
  - Keep the customer window and serve flow working.
- [x] **S2. Store tier upgrades.** Done 2026-11-22: StoreTiers (tested), summary upgrade button, storefront decor per tier.
- [ ] **S2b. Tier interiors.** Customers walk inside at Osev and above (aisles, checkout counter), coolers wall at Sebin Evelyn, new products per tier.
- [ ] ~~S2 original~~
  - Sari-sari -> "Dale" (low-tier discount grocer look: plain warehouse shelves, boxes, yellow and blue signage) -> "Osev" (mid-tier bright mini-mart) -> "Sebin Evelyn" (high-tier 24h convenience store: glass front, coolers, hotdog roller, coffee machine).
  - Visual references only. Never name or copy the real brands or logos.
  - Each tier unlocks more products, customers walking inside to the counter, and more capacity.
- [x] **S3. Staff (part 1).** Done 2026-11-22: tindera and restocker with wages (StaffRules tested).
- [ ] **S3b. Managers and branches.** Branches done (see A2). Still open: a manager NPC (staff speed, auto-buy stock); branch portals from town. A manager (boosts staff speed, auto-buys stock), a branch manager and a second branch on a new lot (needs C1 world lots).
- [ ] ~~S3 original~~ Hire a tindera or cashier and a restocker (automation with wages), then a manager, then a branch manager (opens a second branch). Staff are voxel NPCs with simple state machines.
- [x] **A1 + C1 (part 1). Portals and endless expedition.** Done 2026-11-22: ExpeditionRules (tested), ExpeditionWorld chunk streaming, Portal shader and arch, teleport FX, dawn -> expedition -> HOME -> next day.
- [ ] **A2. Expedition depth.**
  - [x] Ambushes: folklore creatures hunt explorers (ExpeditionRules.ambush_types/cap/kill, tested), bounty to wallet, toast, cleared on HOME. Done 2026-11-22.
  - Day spirits to fight (wisps).
  - [x] Buy a LOT FOR SALE to open a branch. Done 2026-11-22: BranchRules (tested), up to 3 branches, levels 1-3, income every morning, voxel branch model in the forest, F to buy and upgrade.
  - Map pins for branches and chests (map_view has no expedition view yet).
  - Rescue pets out there.
  - Expedition timer and danger at dusk.
  - Map pins for chests.
  - More biomes per chunk noise: river, bamboo, rice field.
- [ ] ~~A1 original~~
  - Expedition maps reached through glowing portals with a cool teleport animation: swirl shader, voxel dissolve-out/in, flash, camera FOV punch, sound.
  - Pets are rescued there. Portal network between branches.
- [ ] **I. Night shop.**
  - Opens before the night starts and spends day money.
  - **Guns:** blaster upgrades, shotgun, rifle.
  - **Melee:** walis tingting, tsinelas throw, bolo.
  - **Armor tiers.**
  - **Skills:** dash, heal pulse, lightning.
  - **Defenses** placed on lane spots: turret, barricade, garlic-and-salt trap (slow + damage).
  - Pure purchase rules go in a `ShopRules` static class with tests.
- [x] **J (audio).** Done 2026-11-22: procedural Sfx autoload (all sounds and music synthesized, no assets). Still to do: per-material hit VFX, screen shake (J2).
- [x] **J2. Visual juice.** Done 2026-11-22: material debris (TownBuilder.shape_tags), camera shake. Hit-stop and coin sparkle still open.
- [ ] ~~J2 original~~
  - Per-material hit debris: creature, rock, tree, wood, store.
  - Screen shake on boss hits and explosions; hit-stop on kills.
  - Coin pickup sparkle.
- [ ] ~~J. Juice (original)~~
  - Hit VFX per material: creature, rock, tree, wood, metal.
  - SFX: shots, hits, ka-ching, coins, customer bell, UI clicks.
  - Screen shake and damage numbers.
  - Free packs: Kenney audio (CC0) from kenney.nl, REEBOO stylized VFX (MIT) on GitHub, SquigglyFish hit sampler (CC0). Use only official sources, put each download in its own folder, and verify licenses.
- [x] **Save/load.** Done 2026-11-22: user://save.dat (store_var); Continue in the title menu.
- [ ] ~~Save/load (original)~~ The host writes `user://save.json` at dawn and at summary. Add Continue to the menu.
- [x] **K. Pets.** Done 2026-11-22: Muning, Bantay, Sisiw arrive on days 2-4, wander the store, pet with a click (bond 0-5, perks).
- [x] **K2 (part).** Pets follow at night; Bantay bark-freezes creatures. Still open: pet food product, rescue events.
- [ ] ~~K2 original~~ Pets follow players outside at night (dog barks to stun), a pet food product, pet names editable, rescue events.
- [x] Crate label grammar fixed.
- [ ] ~~K original~~
  - Rescue a cat on day 2, a dog on night 2, a chick on day 4.
  - Feed and pet in the store with clear heart feedback.
  - Bond levels: a store perk (faster restock, coin magnet, tip luck) and a night assist (pounce, bark stun, peck).
- [x] **L. Memory chapter 1 "How it started".** Done 2026-11-22: MemoryRules (tested, AI plays both roles), MemoryStage (classroom and plaza sets, puppets, cinematic camera), MemoryUI (letterbox, captions, meters). Lines are in data/memory_chapter1.json. Debug with `--solo --memory`.
- [ ] **L2. More memory chapters.** Ask the user for the next memories; build them on the same framework, unlocking at later milestones (night 3, store tier 2...). Hook up his recorded voice per line (voice/<chapter>_<n>.ogg).
- [ ] ~~L original~~
  - Unlocks after night 1.
  - Classroom (window seat, pen-spin rhythm input for her, his "turuan mo ako" approach), then a montage, then a bike lesson co-op mini-game, ending with the title card "Good friends".
  - Use Dialogue Manager 3 (MIT, Godot 4.6+ build) or a small built-in dialog. Hook up `memories.gd` and `memory_dialog.gd`, which already exist.
- [ ] **Store polish.** Done 2026-11-22: grille (verified clear), customer speech lines (CustomerTalk, tested), suki regulars, morning jingle. Still open: economy balance.
  - [x] Remove the center grille bar from the line of sight (already clear).
  - [x] Customer voice bubbles with variety; suki regulars who remember you (3 days with a happy visit: +30% patience, +₱3 tips, ♥ Suki tag).
  - Store visual tiers (paint, lights, sign) bought at the summary.
  - [x] A day-start radio jingle (synth).
  - Balance the economy: day 1 profit is too high, about ₱1500. Aim for about ₱400–700.
- [x] **M. Music per area.** Done 2026-11-22: generated title, day, night, forest and memory loops; Music and SFX buses; drop-in tracks from user://music/<name>.ogg or res://music/ (docs/ASSETS.md). Still open: drop-in untested with a real .ogg file.
- [x] **Settings.** Master, music and SFX volume, mouse sensitivity, quality, fullscreen, keycap Controls page. Done 2026-11-22.
- [ ] **Final:** credits screen listing every library and asset license.

## Done log
- 2026-11-21: Week 1 foundation:
  - voxel town, tilt-shift look, online ENet co-op, tests
  - zombie and wave logic (not wired in)
  - memory data and dialog, placeholder TTS voice
  - Tailscale guide, Windows export
- 2026-11-22: forest see-through (one shared voxel material in the expedition; trees in front of a player fade). User fixes: normal pointer over cards, right-drag camera, chest lid no longer spins.
- 2026-11-22 (user request): How to play: 14 illustrated pages from real screenshots, on the title screen and in pause, auto-opens before the first game. Global branded theme (sliders, toggles, fields, tooltips, scrollbars) merged into the default theme. Music per area. docs/GDLC.md and docs/ASSETS.md. Customer bubbles now fixed size on screen. New flags `--tutorial=N`, `--pause-page=settings|controls|campaign`.
- 2026-11-22: customer talk and suki regulars, morning jingle, campaign chapter "Suki". Fixed a non-English toast ("sa istante").
- 2026-11-22: Manananggal flyer, lane warning arrows, creature gallery tool. New flags `--keep-prep`, `--night-tp=X,Z`, `--spawn=TYPE`.
- 2026-11-22: branches on forest lots (BranchRules, morning payout, campaign chapter "Second home"). New flags `--exp-lot`, `--buy-lots`.
- 2026-11-22: night 4+ scaling (nights past 3 repeated night 3 before). C1 campaign chapters. Event log lines now carry `t=` seconds. New flags `--chapter=N`, `--pause-page=campaign`.
- 2026-11-22: U1b UiKit. Stamped signage buttons (dark lip sinks on press, scale pop, gold focus ring, muted disabled state, auto ink color) and one panel board. Fixed the results screen overflowing 900 px: Staff and Armory moved to the left column. New flag `--pause-at=S`.
- 2026-11-22: T1b evolve branches (TowerRules.BRANCH_B, 4 new voxel forms, side-by-side EVOLVE cards). Fixed --no-dof crash. New flags --money=N, --tower-cap=N, --branch-b, --near-pad. Dev tool game/tools/tower_gallery.gd.
- 2026-11-22 (after K2): A2 expedition ambushes. Also fixed: expedition entered from day stayed first person; store hover hint leaked outside. New flag `--exp-walk=M`.
- 2026-11-22 ~10:30am: K2 pets at night, docs/HOW_TO_PLAY.md.
- 2026-11-22 ~10am: T1b target modes and wave preview; T2b melee, dash, heal and armor; minimap store badge.
- 2026-11-22 ~9:30am: J2 debris and shake.
- 2026-11-22 ~9am: regression pass. Fixed the exit crash (music thread); online memory chapter verified on the client.
- 2026-11-22 ~8am: portals + endless expedition world.
- 2026-11-22 ~7:30am: S3 staff (tindera, restocker), readable disabled buttons, --hold flag keeps the summary open.
- 2026-11-22 ~7am: S2 store tiers.
- 2026-11-22 ~6:30am: T3 enemy tiers.
- 2026-11-22 ~6am: K pets (PetRules tested, PetActor voxel cat, dog and chick).
- 2026-11-22 ~5-6am: L memory chapter 1 (classroom pen spin, approach, montage, bike lesson, Good friends).
  - Test saves now go to user://save_test.dat via --testsave, or automatically with --storebot or --shot, so the real save is never touched.
  - The user asked: no destructive commands, nothing that triggers permission prompts (no deleting outside the repo).
- 2026-11-22 ~4:30am: T2 guns with Armory.
- 2026-11-22 ~4am: J audio (procedural Sfx, music loops), save/load with Continue.
- 2026-11-22 ~3-4am: U1:
  - Pause menu (resume, settings saved to user://settings.cfg, controls, quit).
  - Circular minimap plus full map (M or click).
  - Fredoka font from Google Fonts (OFL), pixel-art icon, title intro.
- 2026-11-22 ~2-3am: S1 bigger 10x8 m walk-in store (checkered floor, shelves, gondola, fridge with opening door, cabinet, bodega room, display goods).
  - English-first UI, no emoji.
  - T1 tower defense:
    - LaneMap lanes carved into the terrain, stone build pads.
    - 4 tower lines with level-3 EVOLVE forms; build mode (B), select shows range ring, stats and damage numbers.
    - Effects: tracers, orbs, cannon arcs, chain lightning, freeze pulses.
    - Status effects (slow, freeze, burn), enemy HP bars, 25 s build phase (N skips).
    - Bigger bounties, leaner start stock.
  - With bot-built towers, night 1 ends with zero store damage.
- 2026-11-22 ~1-2am (loop iteration 1): H night defense.
  - Folklore voxel creatures: tiyanak, aswang, kapre with glowing cigar, tikbalang.
  - NightDirector on 3 lanes, bounties, store HP 250 (creatures deal half damage to it).
  - Player HP with downed/revive (hold F; solo auto-revives after 6 s); creatures ignore downed players.
  - Moonlit night lighting tween, 6 road lamps, dawn report with repair cost.
  - Phases: summary -> night -> dawn -> day.
  - Fixed: own model visible in first person after the look sync; guns hidden during store hours.
- 2026-11-22:
  - Forward+ quality look, chibi characters
  - orb glitch fix
  - orbit, tilt and zoom camera
  - first-person store day with cash, e-wallet and utang, summary, wholesale buying, unlocks
  - store bot harness; 79 tests

## Learnings
- The headless test runner has no autoloads. Scripts used by tests must not reference autoload names (`Game`, `Net`, `GameState`) at compile time. Use `get_tree().root.get_node("Game")`, or keep logic in static classes.
- MultiMesh data is empty under the headless renderer. Test pure scatter math instead.
- `VoxelMesher.build_chunks` splits parts at the origin into up to 4 chunks: always attach all of them.
- `SceneReplicationConfig` property indices must be sequential in the .tscn file.
- Setting a synced property whose setter calls `add_child` must defer (`call_deferred`).
- GDScript cannot infer `:=` from Dictionary or untyped values: use explicit types.
- Bash heredocs with an apostrophe inside sometimes break: use the Write tool for GDScript files.
- The see-through dither revealed dark interiors: gate it with an occluder raycast and ease it in.
- Town generation must use only `_rng` (never `pick_random`) so peers build identical towns.
- Per-mesh hit flash: `instance uniform float flash` in voxel.gdshader plus `set_instance_shader_parameter`.
- Full-cycle test: `--solo --bot --storebot --autopay --fastday=12 --burst=N --shot-at=50`. It prints EVENT lines (day_start, closed, night_start, wave, dawn).
- Export fails with "Failed to rename temporary file" when a TindahanNights.exe test instance is still running. Kill it first: `Get-Process TindahanNights* | Stop-Process -Force`.
- Bash heredocs with GDScript or apostrophes break randomly. Write edit scripts to the scratchpad with the Write tool, then run `PYTHONUTF8=1 python script.py "$(pwd -W)"`.
- Test bot `--storebot --autopay` also builds and upgrades towers during the build phase, then skips it. `--select=PAD` selects a tower for screenshots.
- Fonts and other new assets need `--headless --path game --import` before running, or the custom font fails to load.
- Intro plays only when no test flags are given; `--intro` forces it.
- **Always check exit codes** (`echo $?`). A segfault on exit (139) came from a WorkerThreadPool task outliving the game; Sfx now waits in `_exit_tree`. Quit through `safe_quit()`.
- Online regression recipe: host `--host --look=him --bot --storebot --autopay --fastday=12 --quit-at=N` in the background, then client `--join=127.0.0.1 --look=her --testsave --log --quit-at=M`. Grep both logs for `SCRIPT ERROR|ERROR:`.
- **Python on Windows defaults to cp1252.** Always run `PYTHONUTF8=1 python` and pass `encoding="utf-8"`. A failed write truncated LOOP.md once.
- Expedition playtest: `--solo --bot --expedition --exp-walk=30 --day=5 --log --zoom=14 --pitch=50`. Without `--exp-walk` the bot circles inside the 8 m safe zone around HOME and no ambush fires.
- StoreRules.night_kill needs `s.night`; outside the night use ExpeditionRules.ambush_kill.
- Judge tower models with `Godot --path game -s res://tools/tower_gallery.gd -- ABS.png` (all forms in one shot). In-game pad shots are blocked by roofs.
- Bash heredocs that contain GDScript with quotes can break with "unexpected EOF". Write the Python edit script with the Write tool, then run it.
- In Python edit strings, write the GDScript newline escape as chr(92)+"n". A bare backslash-n becomes a real newline inside a GDScript string literal.
- New UI goes through `UiKit.button/panel/label` (game/scripts/ui/ui_kit.gd). Do not hand-build StyleBoxFlat buttons.
- Check every panel at 1600x900. The results screen once overflowed its Close button off-screen.
- Results screen recipe: `--solo --storebot --autopay --fastday=12 --hold --money=2000 --shot-at=45`.
- Campaign chapters complete strictly in order. If the storebot serves fewer than 10 customers, chapters 2+ never fire in a regression run; that is not a bug.
- Test runs with `--storebot`, `--testsave` or `--shot` use `user://save_test.dat`. Any other run overwrites the real save, so always pass `--testsave`.
- Seen once (2026-11-22): in the online regression the host stopped logging at t=42 and had to be killed (exit 124). Two reruns were clean. If it happens again, investigate a main-thread stall (music WorkerThreadPool?).
- The headless tests do not load scene scripts. A parse error in expedition_world.gd still passed all tests. Always run one real `--solo` launch and grep for `SCRIPT ERROR` after edits.
- Never put backticks inside `python -c "..."` in bash: they run as commands. Use a script file written with the Write tool.
- To screenshot a creature: `--storebot --autopay --keep-prep --spawn=TYPE --night-tp=18,2.5 --shot-at=28.8 --burst=4 --no-dof`. Towers kill it within seconds, so shoot right after the spawn. Use `game/tools/creature_gallery.gd` to judge models.
- `--shot-at` counts scene time, while the log's `t=` counts engine time. The engine clock runs about 2 s ahead.
- English-first check: grep UI strings for Filipino phrases (`sa `, `po`, `muna`, `salamat`) after adding text. Names of things are fine.
- A theme on the root Window does not reach Controls under a CanvasLayer. Merge into `ThemeDB.get_default_theme()` (Game._ready) instead.
- Tutorial pictures are real screenshots in game/tutorial/*.jpg (1120x630, quality 0.86). When the UI changes a lot, re-capture with the recipes in this log and the scratch tojpg script.
- Never mention the memories in the tutorial (test_tutorial checks this). They stay a surprise.
- VoxelMesher.build_chunks makes a new material per call. Anything that needs the see-through hole must share one material (`material_override`).
- Euler gotcha: never re-read `rotation.x` past +/-90 degrees to decide on a tween; Godot reads it back flipped (x, y=pi, z=pi). Track state with a meta flag.
