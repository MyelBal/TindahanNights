# Tindahan Nights: multiplayer netcode plan (2026-11-28)

User request: "dont upload the movement or the actual action, just build the game on the server and just
upload the controls or keys used and simulate it so that two screens are matched, like W key held for me and
where I'm looking, log it all on the server then build it there ... correct me if I said some principle wrong
... research and implement what will be the best so we can interact realtime".

## What the game does today (audit)

- Host-authoritative already: money, stock, customers, towers, waves, creatures (spawned by the host through a
  MultiplayerSpawner), chapters, the campaign. Clients send requests (`GameState.request`), the host decides
  and checks them (fail closed, duplicate-safe).
- Client-authoritative: each player moves their own character and sends the result (`player.tscn`
  MultiplayerSynchronizer: `net_pos`, `aim_yaw`, `moving`...; the partner's copy lerps to it). Shots and some
  actions are `any_peer` RPCs sent by the shooter.

## The principle, and what to correct

Right: one authority (the host) simulates the world; clients send only their inputs (keys held, where they
look, buttons), stamped with a sequence number; the host applies them, then sends the state back. Nobody can
teleport or invent a hit, and both screens converge on the host's world.

Three corrections:

1. "Upload keys, wait for the server" alone makes your own character lag by a full round trip on every key
   (about 5 ms on home Wi-Fi, 50-150 ms over the internet). The standard fix is **client-side prediction**:
   your machine runs the same movement code on your input at once, and when the host's state for your
   character arrives (with the last input it processed), it **reconciles**: snaps to the host's position and
   replays the inputs the host has not seen yet. If the code is the same, the correction is invisible.
2. "Two screens show exactly the same thing at the same moment" cannot hold: information takes time to
   travel. Each screen shows the other player and the creatures **interpolated** about 100 ms in the past,
   between two host snapshots, so motion is smooth and lands on the same states in the same order. What is
   guaranteed is the same world, not the same instant.
3. Only sending inputs and letting **both** machines simulate (deterministic lockstep, as in RTS games) needs
   bit-identical results on both PCs. Godot's floating-point physics is not deterministic across machines, so
   the right model here is the host-authoritative one with snapshots, not lockstep.

Shots: the host decides hits. Because the shooter saw creatures ~100 ms in the past, the host checks the hit
against where the creature was at that moment (**lag compensation**, a short history of creature positions).
The shooter's muzzle flash and sound play at once (predicted); the damage number comes from the host.

References: Gabriel Gambetta, "Fast-Paced Multiplayer" (prediction, reconciliation, interpolation, lag
compensation); Valve, "Source Multiplayer Networking"; Glenn Fiedler, "Networked Physics"; Godot's own
high-level multiplayer docs; the netfox addon for Godot 4 implements the same ideas.

## Build order (backlog #37)

Each step keeps the game playable and ships with tests; LAN playtests with two windows (host + client) and
an artificial lag/loss flag.

1. **Inputs**: `PlayerInput` (move vector, look yaw/pitch, button bits, tick, sequence). Sampled every
   physics tick on the owner, sent unreliably to the host with the last 3 inputs repeated (a lost packet costs
   nothing). The host validates at the boundary: move length <= 1, finite angles, known button bits only,
   sequence newer than the last (fail closed: anything else is dropped).
2. **Shared movement step**: the movement code in `player.gd` becomes a pure function
   `step(state, input, delta) -> state` used by the host and by prediction.
3. **Host simulates players** from their inputs; snapshots at 30 Hz (position, velocity, yaw, flags, last
   input sequence processed) replace the owner-sent `net_pos`.
4. **Prediction + reconciliation** for my own player; **interpolation buffer** (100 ms) for the partner.
5. **Shooting from inputs**: fire/aim/reload/gun switch are buttons; the host fires, hits with lag
   compensation (creature position history), sends hits; the shooter predicts the cosmetic part only.
6. **Net test harness**: `--net-lag=MS --net-jitter=MS --net-loss=PCT` to playtest bad Wi-Fi; a check that
   both windows agree on the final positions after a scripted walk.

Requests (buy, build a tower, pets, stock) already go through the host and stay as they are.

## Progress

- Step 1 (4f3c909): `PlayerInput`; a joined player sends one input a physics tick (3 per packet); the host takes
  them only from that player's peer, checked at the boundary. `--snap-log` prints NETIN lines on the host.
- Step 2 (ee3af93): `PlayerMotion.step` + `Player._apply_input`: the one movement path (first person, third
  person, rides). `--move-test` reads the same before and after.
- Steps 3-4, opt-in (`--net-auth` on BOTH windows) until a two-window test passes: the host runs a joined
  player's inputs one a tick (jitter buffer of 2, catching up on bursts, `NetReconcile.take_count`) and sends
  its position back 30 times a second; the player predicts its own moves, and when the host's answer for an
  input differs by more than 5 cm it snaps to it and replays the inputs still pending (`NetReconcile`).
  Dashes are an input bit on the host's own dash timer. Teleports go to the host as a reliable message with
  the input number they followed. Not yet tested online.

### The two-window test (one PC: two launches at once, so the user runs it)
1. Window 1: `TindahanNights.exe -- --host --net-auth --snap-log`. Window 2: `TindahanNights.exe -- --join=127.0.0.1 --net-auth --snap-log`.
2. Walk, sprint, dash and jump around in the night with window 2. On window 1 the partner should move smoothly;
   window 1's console shows NETIN with `taken` climbing; window 2's shows NETFIX with `fixes` near 0 on open
   ground (a few after bumping into a creature or a wall is normal).
3. If window 2 stutters or gets pulled back: note what you did; run without `--net-auth` for the old way.

## LAN today

Two PCs on the same Wi-Fi. Host: Windows network profile Private, allow Tindahan Nights through the firewall
on Private networks (Windows asks the first time you host), Host, read the "Same Wi-Fi" address. Joiner: type
that address and Join. Port 7777 UDP.

## Joining over the internet (#41, 2026-11-27)

- The Host screen calls `Net.prepare_online()`: a fresh 4-byte room secret (Crypto) and a `PortOpener` that asks the router (UPnP, own thread, 2 s discovery) to map UDP 7777 and reads the external IPv4. Back, leave and quit take the mapping down (`close_online`, `PortOpener.shutdown` on quit).
- `InviteCode`: address (4 bytes) + port (2) + secret (4) = 80 bits = 16 Crockford base32 characters. The join box takes a code or a plain address (`Net.parse_join`).
- Every connection goes through SceneMultiplayer auth. The joiner sends `[AUTH_VERSION] + secret` (the version byte keeps the message non-empty). The host's `JoinGuard` admits the right secret (constant-time compare) from anywhere, or an empty secret from a home network, Tailscale or loopback address. 5 wrong tries block an address for 60 s, and at most 256 addresses are tracked. Unknown address forms fail closed. The joiner also sets an auth_callback, or Godot skips auth and the host drops it.
- Router answers (`PortOpener.classify`): open, cgnat (the router's own WAN address is private or 100.64/10: nothing is mapped), no_router, refused (a port forwarded by hand still works, so the code is shown).
- Tests: test_invite_code, test_join_guard, test_port_opener, test_net (parse_join), test_host_setup; `tests/net_auth_smoke.gd` runs host + joiner in one process over loopback ENet. Launches use `--upnp-fake=open|cgnat|no_router|refused` (every test launch defaults to no_router).
- Not covered: CGNAT on the host's side. Only a relay server (hosting + cost) or Tailscale gets through it.

## Bandwidth: surviving a slow relay (2026-11-27)

The user's two-PC test runs over Tailscale's DERP relay (no direct path: the router has UPnP off). DERP carries
the tunnel over TCP, so anything the host sends faster than the relay forwards it does not get dropped: it
queues, and every later message (moves, orders, pats) waits behind it. The symptom: fine at first, then slower
and slower, then a disconnect. Reproduced on one PC with `tools/slow_link.py` (a UDP proxy with a delay, a
bandwidth cap and a queue that never drops): at 160 kbit/s the partner's round trip went 0.08 s -> 20 s.

The rule now: **the host's steady traffic stays far under any link it may meet, and bulk data is flow-controlled.**

| Stream | Before | Now | How |
|---|---|---|---|
| Memory capsule (35 MB) | all at once, then a fixed 320 KB/s | one 8 KB piece per ask | `CapsuleStream`: the partner asks for each piece after the last arrived (at most one piece queued ahead of the game, on its own channel 2); SHA-256 so a partner who has it skips it and one who dropped resumes |
| State snapshots (day: 5/s, night counters: 10/s) | the whole 4.5 KB state, fragmented over 4 packets; twice per request | a zstd delta, usually < 200 bytes | `SnapshotCodec`: top-level keys changed since a state the partner acknowledged (Quake 3 / Source model: a ring of sent states by sequence, the partner acks what it applied, a lost packet costs nothing); the join state goes whole and reliable; one snapshot per request |
| Player sync | every frame (144 Hz on a 144 Hz screen) | 30 Hz | `player.tscn` Sync `replication_interval`; `SnapBuffer` interpolates 100 ms behind |
| Creatures | position and facing every frame, each creature | `net_pos`/`net_yaw` at 15 Hz, clients glide | `zombie.tscn` Sync; `Zombie._follow_net` (snap past 4 m) |

Measured on the 160 kbit/s test link with store bots on both sides: day 21 -> 4.6 KB/s, round trip 63-124 ms
for 3 minutes, no drop; night 1 peak 15.4 -> 6.6 KB/s, round trip 64-112 ms.

Check any netcode change the same way (one PC, no second house needed):
```
python tools/slow_link.py --listen 7778 --target 7777 --delay-ms 25 --kbit 160
<godot> --headless --path game -- --host --testsave --log --upnp-fake=no_router --storebot --autopay --snap-log
<godot> --headless --path game -- --join=127.0.0.1:7778 --testsave --log --storebot --snap-log
```
Read: `LINK` lines (bytes and queue per direction), `NET rtt` on the joiner (the game-level round trip, a
reliable ping on the game channel), `SNAPLOG ... bytes=` (state size). The joiner's log in a real game prints
`NET rtt` whenever the round trip passes 250 ms.

What co-op shows of the other player: their moves (30 Hz, interpolated), their name, a "joined/left" note,
their arm reaching to what they use (`Player.reach_anim`), the box or pet they carry (from the state), pats,
their tower ghost at night (`Player.ghost`), their bike in their color.

Next, in order of value (references: Gambetta "Fast-Paced Multiplayer"; Valve "Source Multiplayer
Networking" and "Latency Compensating Methods"; Fiedler "Snapshot Compression" and "Reliability and
Congestion Avoidance"; Overwatch GDC 2017 netcode talk):
1. **Instant feedback for the partner's store actions** (optimistic UI): show the item in hand at once and
   correct when the host answers, instead of waiting a round trip (about 100 ms over the relay).
2. **Congestion control**: halve the snapshot rate while `NET rtt` is high (the classic AIMD back-off), and
   let the host see the joiner's round trip too.
3. **Finer deltas**: the customer queue (2.2 KB) is one top-level key, so any customer change resends the
   whole queue; per-customer deltas would cut the day stream again.
4. **Interest management**: creatures far from both players at lower rates.
5. **Turn on `--net-auth`** (host-simulated movement with prediction) once the two-window test passes.
6. **A direct path**: with UPnP on at the host's router, Tailscale usually goes direct (no relay at all).
