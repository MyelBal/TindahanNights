# Tindahan Nights: development life cycle (GDLC)

The project follows the usual game development life cycle: concept, pre-production, production, testing, release, then post-release support. This page records where each phase stands and the quality gates every change must pass. `docs/LOOP.md` is the day-to-day backlog.

## 1. Concept (done, 2026-11-21)
- **Pitch:** a co-op Christmas gift. Days running a sari-sari store, nights defending it from Filipino folklore creatures, and memory chapters of the couple's story.
- **Pillars:** *Home* (the store, pets, suki), *Battlefield* (towers, guns, bosses), *Keepsake* (memories, personal touches).
- **Audience:** two players (him and her), on two Windows laptops online. Mobile later.
- **Documents:** `docs/design.md` (design, v2 scope).

## 2. Pre-production (done, 2026-11-21)
- **Tech choice:** Godot 4.7 (GDScript), ENet co-op over Tailscale, voxel art built in code, procedural audio.
- **Vertical slice:** walk-in store, one night, online host and join.
- **Plan:** `docs/superpowers/plans/2026-11-22-master-plan.md`.

## 3. Production (in progress)

| System | State |
|---|---|
| Store day: serving, change counting, e-wallet checks, utang, restock, tiers, staff, pets, suki | Done |
| Night: lanes, 4 tower lines with 2 evolutions each, guns, melee, skills, armor, 7 creature types, bosses, endless scaling | Done |
| Dawn: expedition forest, chests, ambushes, branches on lots | Done |
| Campaign: 15 chapters with goals and rewards | Done |
| Memories: chapter 1 (placeholder lines) | Done; real lines, voice and photos from the user still to add |
| Shell: title, pause, settings (master, music and SFX volume, sensitivity, quality, fullscreen), controls, How to play (14 illustrated pages), map | Done |
| Branding: UiKit buttons and panels, global theme for sliders, toggles, fields and tooltips, app icon, fonts | Done |
| Audio: synthesized SFX; music per area (title, day, night, forest, memory); drop-in real tracks | Done (real tracks optional, see `docs/ASSETS.md`) |

## 4. Testing (continuous)
Every change passes these gates before commit:
1. **Unit tests:** `run_tests.gd` (130+ tests). Game rules are pure static classes, so the logic is tested headless.
2. **Launch check:** a real `--solo` run with no `SCRIPT ERROR` in the log. The headless tests do not compile scene scripts.
3. **Playtest by screenshot:** test flags (`--storebot`, `--autopay`, `--bot`, `--spawn`, `--tutorial`, `--pause-page`, and more) drive the game to the feature, then the screenshot is checked by eye.
4. **Online regression:** host and join on the same machine; both must exit 0 and reach dawn.
5. **Export smoke test:** the exported .exe starts and quits cleanly.

## 5. Milestones to release (written 2026-11-22)

**Where we are:** Production, start of M2. The whole game loop is playable: store day, night defense, dawn expedition, campaign, memory chapter 1. It runs on Windows, solo or online for 2 players over Tailscale. What is left is depth, polish, the real memory content, and testing with two people.

| # | Milestone | Dates | Exit gate |
|---|---|---|---|
| M0 | Concept and pre-production | Nov 21 | Done |
| M1 | Production core (vertical slice grown to the full loop) | Nov 21-22 | Done |
| M2 | Polish and depth | Nov 23 - Dec 4 | Items below closed, tests green, online regression passes |
| M3 | Content and story | Dec 5 - Dec 14 | Real memory chapters in, big world in |
| M4 | Feature-complete (alpha), feature freeze | Dec 18 | Nothing new after this, only fixes |
| M5 | Beta: the two of you play it | Dec 18 - 22 | A full session (nights 1-5) on both laptops, bugs listed and fixed |
| M6 | Release candidate | Dec 23 - 24 | Fresh save, final export, tested on both laptops |
| M7 | Gift | Dec 25 | Installed and played together |
| M8 | Post-release: other people on their own devices | Jan 2027 on | See below |

### M2. Polish and depth (agent, autonomous)
- [ ] General gameplay polish pass (started: settings toggles with icons)
- [ ] H2: creatures stop getting stuck on trees and houses (navigation)
- [ ] Economy balance: day 1 profit about ₱400-700 (now about ₱1500)
- [ ] I: night shop defenses (barricade, garlic-and-salt trap), tsinelas throw, bolo
- [ ] S2b: tier interiors (customers walk in at Osev and above, coolers at Sebin Evelyn)
- [ ] S3b: manager NPC (staff speed, auto-buys stock)
- [ ] A2: expedition depth (map pins, dusk timer and danger, pet rescue, more biomes)

### M3. Content and story (needs you)
- [ ] C1: big barangay world in chunks, lots linked by roads
- [ ] L2: more memory chapters. **Needed from you by Dec 5:** the memories to tell (place, what happened, who said what), voice lines recorded per line, photos if wanted.
- [ ] Memory plaza and bike scenes polished to the classroom's level
- [ ] Optional: real music tracks (`docs/ASSETS.md`)

### M4. Feature-complete
- [ ] Credits screen (fonts, any CC BY music)
- [ ] Every open backlog item closed or cut

### M5. Beta (needs you and your partner, about 1-2 hours)
- [ ] Install on both laptops, join over Tailscale (`docs/play-online.md`)
- [ ] Play nights 1-5 together; note anything confusing, too hard, too easy or broken
- [ ] Agent fixes and rebalances from the notes

### M6. Release candidate
- [ ] Fresh save: delete `%APPDATA%\Godot\app_userdata\Tindahan Nights\save.dat`
- [ ] Final export, zip with `HOW_TO_PLAY.md`, tested on both laptops over Tailscale

### M8. Other people on their own devices (post-release, each step needs your decision)
- **Windows friends, works today:** send them the zip. Each pair plays online over Tailscale, the host invites the other into their tailnet. No store or account needed beyond Tailscale.
- **A public build without your private story:** the memory chapters are personal. A "public" build would leave them out (one export flag) before anyone outside the two of you gets a copy.
- **Online without Tailscale:** either port forwarding on the host's router (free, fiddly) or a relay server (costs money and needs a service account). Your choice.
- **More than 2 players:** the game is 2 players now (`Net.MAX_PLAYERS`). 3-4 needs wave scaling, spawn points and UI work (about 1 week).
- **Mac:** Godot exports to macOS, but unsigned apps need a Gatekeeper bypass, and it must be tested on a real Mac.
- **Android phones:** needs touch controls, the Mobile renderer and a lighter scene (about 2-3 weeks); installed by sideloading the APK.
- **A public page (e.g. itch.io):** only if you decide to publish; the agent never publishes.

## 6. Post-release
- Bug fixes from your play sessions; more memory chapters for anniversaries; the M8 steps you choose.
