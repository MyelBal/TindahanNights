# Tindahan Nights — Design (working title)

Date: 2026-11-21 · Deadline: playable gift on 2026-12-25 (34 days)

## 1. Intent

A Christmas gift: a voxel, tilt-shift, top-down co-op action game made for the user and his girlfriend, played online on their own laptops. It must feel personal (their memories, his voice) and be genuinely fun for both — not a game one partner plays out of obligation. Later: a version other couples can play, and Android/iOS ports.

Look reference: Voxborn trailer (voxel diorama, tilt-shift blur, per-biome lighting, twin-stick combat, portrait dialogue). Genre and style only — no copied names, art, characters or levels.

## 2. Players

- **Her:** skilled at action (Roblox Hypershot), Minecraft PvP/server culture, Graal Online nostalgia, Roblox store/mission games (sari-sari store with objectives), loves cute things and animals.
- **Him:** gun games, tower defense, zombie games, RPG, MOBA.
- Overlap: shooting, build-and-defend, open-world RPG. Her additions: cute pets, shop running, objectives, nostalgia.

## 3. Goals / non-goals / anti-goals

Goals
- Online 2-player co-op on two Windows laptops, from day one.
- Core loop fun for both: cozy store + objectives (day), horde defense + shooting (night), exploration + loot (expedition).
- 5–8 memory moments with line, voice and optional photo; final message cutscene.
- Codebase ready for later Android/iOS export and public matchmaking.

Non-goals (for Christmas)
- Public release, matchmaking, accounts, Steam.
- Mobile builds (architecture only).
- Procedural world, crafting trees, more than 2 players.

Anti-goals (failure even if it "works")
- She can out-skill it in 10 minutes — combat must have real challenge.
- Feels like a generic template; no personal moments.
- Disconnects or desync on Christmas day.
- Too heavy for her laptop.

## 4. Constraints

- Free tools only. Godot 4 (MIT), MagicaVoxel, CC0 assets, Windows built-in TTS for placeholder voice.
- Two Windows laptops, different homes/networks. GPU of her laptop unknown — assume integrated graphics.
- Gift-safe content: no copyrighted song lyrics or modern film quotes; placeholders are public-domain lines.

## 5. Approaches

Engine (picked: **Godot 4**)
- Godot 4 — best match for the look, native .exe, built-in multiplayer, exports to Android/iOS. **Chosen.**
- Web/Three.js — link-to-play, but weaker look and needs a server for online.
- Roblox Studio — free online, but voxel tilt-shift look is hard and personal photos/voice go through public moderation.
- Estella (esengine/estella, Apache-2.0) — editor is itself an MCP server (agent builds, screenshots, playtests), one project to desktop/Android/iOS. Rejected for Christmas: engine is under a year old (repo created 2026-01-25), multiplayer is server-authoritative over WebSocket so it needs a hosted Node server, small English community. Revisit for the mobile version after Christmas.

Online connection (picked: **ENet + Tailscale for the gift; swappable peer later**)
- Godot `ENetMultiplayerPeer`, host/join by IP, both laptops on a free Tailscale network. Zero servers to run, works across NAT, Tailscale also has Android/iOS apps. **Chosen for Christmas.**
- netfox + noray relay — public-ready NAT punch/relay, but needs a self-hosted noray server. Later, for other couples.
- WebRTC + signaling server — best for mobile/public later, more setup now.
- Networking code goes through one `Net` autoload so the peer type can be swapped without touching gameplay.

## 6. Design

### Loop (one in-game day ≈ 12–15 min)
1. **Day — Store.** Run the sari-sari store: customers walk in with orders (objectives), you stock shelves from storage, collect coins. Quests from neighbors ("bring 3 mangoes from the forest"). Spend coins on store tiers, decorations, turrets, weapons.
2. **Expedition (optional per day).** Leave town into a biome: loot crates, enemies, rare animal to rescue, one memory moment per biome.
3. **Night — Defense.** Zombie waves come at the store. Place/upgrade turrets (tower defense), fight twin-stick. Pets fight alongside. Store HP = lose condition; retry the night, keep coins.
4. Night 3 = boss. Surviving all nights unlocks the final memory cutscene.

### Co-op roles (asymmetric, equal)
- Either player can do anything, but each picks a loadout: **Gunner** (rifle/shotgun, turret repair) or **Caster** (spells: lightning, ice ring, heal pulse, pet command). Both needed at night; switchable at the store.
- Revive: downed partner revived by holding interact nearby (forces teamwork).

### Pets
- 3 rescuable animals (placeholder: cat, dog, chick). In store: passive helper (cashier speed, guard, coin magnet). At night: follow owner, small attack/ability. Cute idle animations, pettable (interact = hearts).

### Duel arena
- One small map, best-of-5, unlocked after night 1. Loser buys real-life food (shown as a joke banner).

### Memory moments
- Data-driven: `data/memories.json` → `{id, trigger_location, speaker, text, voice_file, photo_file?}`.
- Placeholder text: public-domain romantic lines (Brontë, Austen, Shakespeare). User replaces text later.
- Voice: `voice/<id>.ogg`; if missing, play placeholder TTS `voice/placeholder/<id>.wav`. User records on phone, drops files in, no code change.
- Photos: `photos/<id>.png`, optional.
- Shown with portrait dialogue box, music duck, slow camera push-in.
- Optional (week 4, only if on schedule): final cutscene as a pixel-art diorama of a real place that matters to them. Pipeline: scan the place with a free phone scanner app → export GLB → `cobanov/pixelart-gaussiansplat` (MIT, three.js) `npm run convert` → record an orbit in the browser with ffmpeg → convert to `.ogv` → play in Godot with `VideoStreamPlayer`. Its bundled creature models are not MIT; do not ship them.

### Controls
- Keyboard+mouse: WASD move, mouse aim, LMB shoot, RMB ability, E interact, Q/R skills.
- Gamepad: twin-stick. Input layer abstracted so touch virtual sticks drop in later for mobile.

### Art and rendering
- Voxel models: CC0 itch.io packs + MagicaVoxel custom (store, pets, two player characters) via MagicaVoxel importer plugin.
- Camera: perspective, ~50° down, low FOV, DOF near/far blur for tilt-shift.
- Renderer: **Mobile** (runs on integrated GPUs, same renderer for future phones, supports DOF). Day/night via `DirectionalLight3D` + `WorldEnvironment` tween.
- Placeholder art first (colored voxel primitives), real models swapped in.

### Networking model
- Host-authoritative for enemies, waves, store state, loot, pets. Each player authoritative over own movement/aim (smooth on bad connections). Shots/damage resolved on host.
- `MultiplayerSpawner` / `MultiplayerSynchronizer`. Single-player works (host alone).

### Save
- Host saves `user://save.json` (day, coins, upgrades, pets, unlocked memories).

### Project layout
```
game/
  project.godot
  autoload/ (Net.gd, Game.gd, Save.gd, Memories.gd)
  scenes/ (main_menu, town, biome_forest, arena, player, enemy_*, pet_*, turret_*, ui/)
  data/ (memories.json, items.json, waves.json)
  voice/ photos/ assets/
docs/design.md
```

## 7. Schedule

- Week 1 (Nov 21–27): Godot install, project, camera/tilt-shift, player movement + shooting, online host/join over Tailscale. Test online with her laptop early (secretly or as "help me test something").
- Week 2 (Nov 28–Dec 4): store day loop, customers/objectives, coins, upgrades; night waves, turrets, enemies.
- Week 3 (Dec 5–11): pets, expedition biome, boss, revive, memory system + placeholder TTS.
- Week 4 (Dec 12–18): duel arena, real voxel art swap, audio/music, save, UI polish. **Feature-complete Dec 18.**
- Dec 19–22: user's real lines, voice, photos; balance; export .exe; Tailscale install guide for her.
- Dec 23–25: buffer.

## 8. Decided by user
- Godot. Online co-op on two laptops. Future mobile/iOS. Placeholder lines now, his voice and real lines later. Christmas deadline, speed first.

## 9. My calls (correct if wrong)
- Working title "Tindahan Nights".
- Tailscale + ENet for the gift instead of a relay server.
- Mobile renderer.
- 3 nights + boss, 1 biome, 3 pets, 1 arena as Christmas scope.
- Gunner/Caster loadouts.
- Duel arena loser-buys-food joke.

## 10. Left to the builder
- Exact wave sizes, prices, upgrade numbers, enemy stats (tune in playtest).
- Which CC0 packs; MagicaVoxel modeling details.

## 11. Open (user provides later, not blocking)
- Her laptop specs (GPU) — affects quality settings.
- Look of the two player characters (hair, outfit, colors).
- Real pets she has or loves (replace cat/dog/chick).
- Real lines, voice recordings, photos, places for the biome.
