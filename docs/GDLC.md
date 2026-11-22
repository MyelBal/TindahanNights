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

## 5. Release (target: feature-complete Dec 18, gift Dec 25)
- [ ] Real memory lines, voice recordings and photos from the user (L2)
- [ ] Optional: real music tracks dropped in (`docs/ASSETS.md`)
- [ ] Balance pass with two human players (economy, night difficulty)
- [ ] Credits screen (fonts, any CC BY music)
- [ ] Final export, tested on both laptops over Tailscale
- [ ] Fresh save: delete `%APPDATA%\Godot\app_userdata\Tindahan Nights\save.dat` before gifting

## 6. Post-release
- Bug fixes from your play sessions; more memory chapters for anniversaries; mobile build.
