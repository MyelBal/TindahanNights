# Week 1 Foundation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A playable online slice: two players in a voxel tilt-shift town, moving, aiming and shooting a target dummy together over ENet.

**Architecture:** Godot 4.7 project in `game/`. Pure logic (motion math, health, address parsing) lives in small scripts with no scene dependencies so a headless test runner can exercise it. Networking goes through one `Net` autoload wrapping `ENetMultiplayerPeer`; gameplay scenes use `MultiplayerSpawner`/`MultiplayerSynchronizer`. Each player owns its own movement; the host owns bullets and damage.

**Tech Stack:** Godot 4.7.2 (GDScript, Mobile renderer), ENet, git.

**Spec:** `docs/design.md`

## Global Constraints

- Free tools only; Godot 4.7.2 standard (not Mono).
- Renderer: Mobile (`rendering/renderer/rendering_method="mobile"`).
- Online: `ENetMultiplayerPeer`, default port `7777`, max 2 players; host also plays.
- All networking calls go through autoload `Net` (`game/autoload/net.gd`).
- Host-authoritative for bullets, damage, enemies. Each player authoritative over own movement/aim.
- Controls: WASD move, mouse aim, LMB shoot, E interact. Gamepad: left stick move, right stick aim, RT shoot.
- Camera: perspective, ~50° pitch, low FOV, DOF near+far blur (tilt-shift).
- Placeholder art: colored box voxels only this week.

## Review Focus

1. Join to a wrong/unreachable IP → menu shows an error within 5 s, no freeze. (Task 5 test: `test_parse_address_*`; manual: join 10.255.255.1.)
2. Partner disconnects mid-game → remaining player keeps playing, partner's avatar removed. (Task 5: `_on_peer_disconnected` removes node; manual check.)
3. Host quits → client returns to menu with "Host left" message. (Task 5 manual.)
4. Mouse aim when cursor is off the ground plane (sky / edge) → no NaN direction, keeps last valid aim. (Task 3 test: `test_aim_direction_degenerate`.)
5. Diagonal movement faster than straight → must be normalized. (Task 3 test: `test_velocity_diagonal_normalized`.)

---

### Task 1: Project, Godot install, git

**Files:** Create `game/project.godot`, `game/icon.svg`, `.gitignore`.

- [ ] Install Godot 4.7.2 via `winget install GodotEngine.GodotEngine`; confirm `godot --version` prints `4.7.2`.
- [ ] Create `project.godot`: name "Tindahan Nights", Mobile renderer, main scene `res://scenes/main_menu.tscn`, autoload `Net`, input actions `move_left/right/up/down`, `shoot`, `interact`, `aim_*` (gamepad).
- [ ] `git init`; commit.

### Task 2: Headless test runner

**Files:** Create `game/tests/run_tests.gd`, `game/tests/test_case.gd`.

**Interfaces:** Produces `class_name TestCase` with `assert_eq(a, b, msg := "")`, `assert_true(c, msg := "")`, `assert_almost(a: float, b: float, eps := 0.001)`. Runner loads every `res://tests/test_*.gd`, calls each `test_*` method, prints `PASS`/`FAIL` lines and `N passed, M failed`, exits code 1 on any failure.

- [ ] Write runner + a self-test `test_sanity.gd` (`assert_eq(1+1, 2)`).
- [ ] Run `godot --headless --path game -s res://tests/run_tests.gd` → `1 passed, 0 failed`.
- [ ] Commit.

### Task 3: Player motion math + Health

**Files:** Create `game/scripts/player_motion.gd`, `game/scripts/health.gd`, `game/tests/test_player_motion.gd`, `game/tests/test_health.gd`.

**Interfaces (Produces):**
- `PlayerMotion.compute_velocity(input: Vector2, speed: float) -> Vector3` — input x→world x, input y→world z, length clamped to 1.
- `PlayerMotion.aim_direction(from: Vector3, target: Vector3, fallback: Vector3) -> Vector3` — flat (y=0) normalized; returns `fallback` if distance < 0.01.
- `Health` (Node): `max_hp: int = 100`, `hp: int`, `signal died`, `signal changed(hp: int)`, `take_damage(amount: int) -> bool` (true when this hit kills), `heal(amount: int)` clamps to max, damage on dead is ignored.

Tests:
- `test_velocity_straight`: `(1,0)`, speed 5 → `(5,0,0)`.
- `test_velocity_diagonal_normalized`: `(1,1)` speed 5 → length 5.
- `test_aim_direction_basic`: from origin to `(3,7,4)` → `(0.6,0,0.8)`.
- `test_aim_direction_degenerate`: target == from → fallback.
- `test_health_damage_and_death`: 100hp, `take_damage(60)` false, `take_damage(60)` true, hp 0.
- `test_health_heal_clamps`, `test_health_dead_ignores_damage`.

- [ ] Write tests → run → FAIL. Implement → run → PASS. Commit.

### Task 4: Town scene, tilt-shift camera, player, shooting (solo)

**Files:** Create `game/scenes/town.tscn` + `game/scripts/town_builder.gd`, `game/scenes/camera_rig.tscn` + `.gd`, `game/scenes/player.tscn` + `game/scripts/player.gd`, `game/scenes/bullet.tscn` + `.gd`, `game/scenes/target_dummy.tscn` + `.gd`.

- `town_builder.gd` builds placeholder voxel ground (grass/path), a sari-sari store block (rust roof, window with counter), 4 houses, trees, fences from box meshes via `MultiMeshInstance3D` per material at `_ready`. Deterministic seed.
- `WorldEnvironment`: tonemap ACES, SSAO on, glow on, warm afternoon sun, soft shadows. `CameraAttributesPractical` DOF near+far blur.
- Camera rig follows local player with smoothing, pitch -50°, FOV 30, distance ~28.
- Player: `CharacterBody3D`, capsule-ish voxel body, colour per peer. Mouse aim via ray to plane y=0. Shoot cooldown 0.15 s.
- Bullet: speed 40, life 1.5 s, damage 10, hits `Health` children.
- Dummy: `Health` 200, flashes on hit, respawns 3 s after death, floats damage number.

- [ ] Run game solo; screenshot; confirm look + shooting kills dummy. Commit.

### Task 5: Online host/join

**Files:** Create `game/autoload/net.gd`, `game/scenes/main_menu.tscn` + `game/scripts/main_menu.gd`, `game/tests/test_net.gd`. Modify `town.tscn` (add `Players` node + `MultiplayerSpawner`), `player.gd` (authority), bullet spawn via host.

**Interfaces (Produces):**
- `Net.DEFAULT_PORT := 7777`, `Net.MAX_PLAYERS := 2`.
- `Net.parse_address(text: String) -> Dictionary` → `{ok: bool, host: String, port: int, error: String}`; accepts `"1.2.3.4"`, `"1.2.3.4:9000"`, `"name.tailnet.ts.net"`; rejects empty and bad ports.
- `Net.host(port: int = DEFAULT_PORT) -> Error`, `Net.join(host: String, port: int) -> Error`, `Net.solo()`, `Net.leave()`.
- Signals: `connected`, `connection_failed(reason: String)`, `peer_joined(id: int)`, `peer_left(id: int)`, `server_closed`.
- Join timeout 5 s → `connection_failed("Could not reach host")`.

Tests: `test_parse_address_ip`, `test_parse_address_ip_port`, `test_parse_address_hostname`, `test_parse_address_empty`, `test_parse_address_bad_port`.

- Player node name = peer id; `set_multiplayer_authority(id)`; `MultiplayerSynchronizer` syncs `position`, `aim_yaw`.
- Shooting: owner calls `request_shoot.rpc_id(1, origin, dir)`; host spawns bullet through `MultiplayerSpawner`.
- Menu: Host, Join (address field), Solo, status label, shows local IPs for the host to read out.

- [ ] Tests FAIL → implement → PASS.
- [ ] Manual: launch two instances on this PC (host + join `127.0.0.1`), both move/shoot, dummy health synced; close client → avatar removed; close host → client back to menu.
- [ ] Commit.

### Task 6: Verify + Tailscale guide

**Files:** Create `docs/play-online.md` (Tailscale install, how to host/join, port 7777, Windows firewall prompt).

- [ ] All tests pass; screenshots of town and two-player session; commit.
