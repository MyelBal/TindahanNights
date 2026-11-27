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
| Player sync | every frame (144 Hz on a 144 Hz screen) | 30 Hz in the network tick | see "One tick a direction" below (the round-3 30 Hz try timed states by arrival and was jerky; reverted, then redone on the sender's clock) |
| Creatures | position and facing every frame, each creature | 15 Hz in the network tick, clients glide | `NetFeed`; `Zombie._follow_net` (snap past 4 m) |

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

## One tick a direction, and congestion control (2026-11-27, round 4)

User report: fine for the first minutes; around 3 PM in game (3 minutes in) the host lagged on the partner's
screen, then the partner on the host's, on and off; at 6 PM the partner dropped to the title screen.

What the logs and a relay-like test showed:
- Both real sessions (11:39, 12:01) sent the 35 MB memory capsule the whole session and never finished it.
- On 144 Hz screens each machine sent ~230 packets a second: the player syncs every rendered frame, the
  joiner's inputs 60 a second (only `--net-auth` reads them), and every creature's own sync on its own timer.
  Over DERP each packet costs ~170 bytes of tunnel (WireGuard, the DERP frame with its 32-byte key, TLS,
  TCP/IP): the joiner alone sent 62 KB/s. The tests had run at 60 fps with the capsule skipped, so they missed it.
- Tailscale had no direct path (`tailscale ping desk-troyer`: "via DERP(hkg)"), and Tailscale's DERP servers
  limit each client's throughput for fairness (no figure published). Model: `slow_link.py --overhead 170
  --burst-kb 6000 --peak-kbit 8000 --kbit 500`. The old build on it: 55 ms round trip until the burst ran out
  (75 s), then 250-420 ms for the rest of the session, host to joiner pinned at the cap with 200-370 ms queued.

The design (the standard pieces: Quake 3 / Source snapshots, Gambetta's entity interpolation, LEDBAT / BBR
delay-based congestion control, the TCP / QUIC timestamp echo):
1. **`NetFeed` + `TickCodec`**: one binary packet a tick in each direction on its own ENet channel (1,
   unreliable): the joiner's player, or the host's player plus up to 64 creatures (round-robin past that,
   every other tick). 37 bytes for a joiner's tick. The players' and creatures' engine Sync nodes now carry
   only spawn values and on-change flags.
2. **`NetInterp`**: each state carries the sender's physics frame, so the partner is drawn on the sender's
   clock between two states that really arrived. The playout delay is one send interval plus the last 2 s of
   arrival jitter (~45 ms on a steady link), and the playout clock slews at most 10% instead of jumping. A
   steady walk stays within 15% of its speed at every frame through 20 ms of jitter (test_net_interp).
3. **`LinkGovernor`** (`Net.link`, on both machines): every tick packet echoes the other machine's newest
   timestamp and how long it held it, so each machine reads its round trip every tick. Queue = smoothed round
   trip minus the lowest of the last 30 s. Over 120 ms it steps the tick down at once (30, 20, 15, 10 Hz; the
   host's snapshots 1x to 4x apart); under 50 ms for 4 s it steps back up one level.
4. **The capsule is a scavenger** (`CapsuleStream`, 4 KB pieces): paced at `Net.link.bulk_rate()`, which
   climbs 2 pieces/s each second while the queue is under 30 ms, halves (at most every 0.5 s) over 60 ms, and
   is 0 while the game backs off; at most 16 pieces on the way. A window of pieces sent the moment it opened
   arrived as one burst (1-2 s of queue every ~20 s on the test link), so it is paced, not windowed.
5. **ENet timeouts**: 15 s of silence before a partner counts as gone (default 5 s), 40 s at most.
6. **`NETSTAT`** every 10 s on both machines (round trip, base, queue, tick, bulk, KB/s and packets a second
   each way, ENet loss) and a `NET link` line at each level change: the next real session's logs say what the
   link did. The guest's log is on the guest's PC: `%APPDATA%\Godot\app_userdata\Tindahan Nights\logs`.

Test it: `bash tools/relay_pair.sh OUTDIR SECONDS ["LINK ARGS"] ["HOST ARGS"] ["JOIN ARGS"]` (both at 144 fps;
`--capsule` in the host args forces the capsule over the link; `--pos-log` + `tools/pos_lag.py` for the drawn
partner's lag and jerk).

Measured (one PC, both at 144 fps; "throttled" = 22 ms each way, 170 B/packet, 6000 KB at 8 Mbit/s then
500 kbit/s; the game's reliable ping on the joiner, after the burst ran out at ~75 s):

| Run | Round trip median / p90 | Pings over 150 ms | Notes |
|---|---|---|---|
| Old build, throttled, capsule on | 306 / 375 ms | 96% | host to joiner pinned at the cap, 200-370 ms queued |
| New, capsule windowed (first try) | 61 / 65 ms | 4% | a 1-2 s spike every ~20 s: the window went out as a burst |
| New, capsule paced + ceiling | 62 / 63 ms | 3% | a few spikes (180-700 ms) while the ceiling finds the relay's sustained rate, each gone in ~5 s |
| New, night, 500 kbit/s from the start, capsule on, bots shooting | 79 / 135 ms | - | creatures in the same places on both screens; no drop |

The partner drawn on the joiner (night, bots walking, `pos_lag.py`), clean 8 Mbit/s link: old build 94 ms behind,
jerk p90 0.022 m; new 58 ms behind, jerk p90 0.002 m. Packets a second each way: ~230 before, ~30 + acks now
(54-74 with the capsule moving).

**A direct path would beat all of this**, but the host's Globe line is behind CGNAT (the router's WAN address is
10.x), so a port forward there cannot work. Options: ask Globe for a public IP, or forward UDP 41641 on the
partner's router if hers is not CGNAT (Tailscale needs one open side).

Next, in order of value (references: Gambetta "Fast-Paced Multiplayer"; Valve "Source Multiplayer
Networking" and "Latency Compensating Methods"; Fiedler "Snapshot Compression" and "Reliability and
Congestion Avoidance"; Overwatch GDC 2017 netcode talk):
1. **Instant feedback for the partner's store actions** (optimistic UI): show the item in hand at once and
   correct when the host answers, instead of waiting a round trip (about 100 ms over the relay).
2. ~~Congestion control~~: done (round 4, `LinkGovernor` on both machines).
2b. **Keep a half-received capsule on disk**: on a 500 kbit/s relay the 35 MB take 10+ minutes, and a restart
   of the partner's game starts it over (the pieces live in memory only).
3. **Finer deltas**: the customer queue (2.2 KB) is one top-level key, so any customer change resends the
   whole queue; per-customer deltas would cut the day stream again.
4. **Interest management**: creatures far from both players at lower rates.
5. **Turn on `--net-auth`** (host-simulated movement with prediction) once the two-window test passes.
6. **A direct path**: the host's Globe line is CGNAT (see round 4): ask Globe for a public IP, or open UDP 41641 on
   the partner's router if hers is not CGNAT.

## Events after their state, memory input, capsule rests (2026-11-27, round 5)

User QA after a full online evening (laptop host, desktop partner): the partner's closing screen still offered
an order the host had bought; at night only the host switched to the fight (the partner stayed in the store
view, no T, no damage); after the memory the partner sat on a grey screen; her pen spin (Q/E on the beat) was
laggy, then the host's walk lagged.

Causes and fixes:
1. **An event ran before its state** (the night, the grey screen, part of the closing screen). The host sends a
   reliable `_event` and then the unreliable snapshot carrying the new state, so the partner's handler read the
   old phase (`EVENT night_start ... phase=day` in her log). Each event is now stamped with the snapshot number
   that carries its state, and `EventGate` holds it on the partner until that snapshot (or a later one) is
   applied, at most `HOLD_MAX` 2 s. Order is kept. Soft night counters carry 0 and go at once.
2. **Memory input** (`MemInput`): keys go reliably and only when they change (was every frame, unreliable,
   ~100 packets a second, and the host kept only the newest, so a one-frame press was often lost). Each press
   is also a tap the host latches for one tick, with the scene time and part she saw. `MemoryRules.press_time`
   judges it at that time (rewind at most 0.4 s). The host publishes each role's held keys and owner
   (`s.memory.held`, `s.memory.who`); a role stays live while its player is connected.
3. **Memory on the partner's screen** (`MemoryView`): the rules run locally on a copy of the host's memory, played
   forward by half the round trip, corrections faded over a few frames, never moving to the next part on its
   own. Her beat sounds the moment she lands it.
4. **The capsule waits during play**: no bulk in the night, the forest and memory scenes (except a chapter's
   capsule part). A jam while the capsule was sending rests it 20 s, doubling to 160 s.

Measured (relay pair, 22 ms each way, 1 Mbit/s sustained): the memory scene played to its end over the link,
the partner (`--look=her --mem-bot`) landed all 5 pen beats, one per ring, 4 of them sounding on her screen at
once (the 5th did not; fixed and tested). Day with the capsule, 150 s: 2 jams before, 1 after.


## Riding through relay stalls, the 4 MB capsule, who can host (2026-11-27, round 6)

User QA for the final export: the connection must hold through a DERP relay's stalls (Tailscale through
`hkg`), come back by itself after a drop, never send an unreliable datagram that the 1280-byte Tailscale MTU
splits, and the screens must say plainly who can host. The answer stays free: no relay, TURN, STUN, lobby or
server of our own (Tailscale is the CGNAT answer).

What changed:
1. **ENet timeouts** 35-60 s (`Net.PEER_TIMEOUT_MIN_MS`, `MAX`; was 15 s). A 40 s blackout on the relay model
   rides through with no disconnect: the guest's round trip backs up to 39 s and drains.
2. **Goodbye** (`Net._bye`): a player who quits says so, reliably, and the host keeps the peer 300 ms
   (`BYE_GRACE_MS`) so the goodbye is read before the disconnect (Godot drops packets that arrive in the same
   poll as one). The host then knows "left the game" from "lost the connection".
3. **Away seat** (`GameState._away`, `AWAY_KEEP_SEC` 180 s): a partner who drops without a goodbye keeps their
   place 3 minutes. Their window shutters by day (the line moves next door) and opens again when they are back.
   On return the new peer id takes over the old one's keys (`PeerList.remap`: carrying, treats, riding, angkas,
   pets, cashier).
4. **Reconnect** (world.gd): the guest, on a server it did not hear say goodbye, tries again every 3 s, 12
   times, behind a "Connection lost. Reconnecting... (try n of 12)" overlay with Back to title. A host that quit
   on purpose sends the guest straight to the title. The guest resets its snapshot counter on every connect
   (it kept the old one: a fix found here).
5. **No datagram over the MTU**: a snapshot over `SNAP_UNRELIABLE_MAX` (1100 B) goes reliably (ENet fragments
   reliable data and resends a lost piece; an unreliable fragment set dies whole). The tick packet's creature cap
   is 56 (`TickCodec.MAX_CREATURES`): worst case 1091 B, tested.
6. **The capsule is a 4 MB copy** (`CapsuleSendCopy`): photos to 1280 px JPEG 0.8, videos to 640 px Theora at
   the bitrate that fits a 5 MB budget, built once on a worker thread and kept until the source changes. The
   partner writes each piece to disk and resumes from the last one after a drop (`CapsuleRules.resume_partial`).
7. **Host / Join wording** (`HostSetup.online_message`, the Join screen's "Who hosts?"): which side can host,
   and the free ways around CGNAT (the partner hosts, or Tailscale).
8. **tools/slow_link.py weather**: `--stall-every LO,HI --stall-sec LO,HI` (packets held, as DERP does),
   `--loss PCT`, `--blackout AT,SECS` (everything lost), `--seed`.

Measured (relay pair, 22 ms each way, 1 Mbit/s with a 6 MB burst, per-packet cost 170 B):
- 40 s blackout: no disconnect. 45 s: the host says "lost the connection ... kept 3 minutes", the guest is
  back on try 1, its storebot serves on. 55 s at Dale: "away: window 1 shut", "window 1 open again",
  "partner back", back after 6 tries. Host quits: the guest goes to the title at once, no reconnect loop.
- Snapshots: day at most 906 B, night at most 1025 B (the first), late night about 300 B. The user's real
  day-3 save makes a 2076 B full snapshot: it goes reliably, by the same path as the join snapshot.
- Capsule: 35,163,066 B (8585 pieces) became 4,370,214 B (1067 pieces); a drop at piece 474 resumed there and
  finished in about 45 s over the relay model.
- Soak (2026-11-28, tools/relay_pair.sh 1600 s, host `--soak --storebot --autopay`, link stalls every 40-70 s
  for 1-2 s and 3% loss): day 1 -> closing -> night 1 (10 waves) -> dawn -> forest -> memory -> day 2 (window
  shutters, an aswang) -> night 2 (a house fell) -> memory -> day 3 -> night 3, then the guest quit on its timer.
  29 relay stalls (43.8 s in all, 4032 packets lost): 29 round trips over 500 ms (worst 3.2 s), median 56 ms,
  p90 69 ms, no disconnect, no reconnect needed, 0 script errors. 158 SNAPS lines: biggest snapshot 1023 B,
  none went reliably. The 4,370,214 B capsule copy arrived during day 1. Not covered: the final boss night
  (it needs the finale act; seen solo with --final-boss, all phases and his death).

Also in round 6, on the wire:
- Shots (2d2d87b): the shooter draws its own rounds the frame the trigger is pulled; others get one 26-byte
  unreliable shot message (ShotCodec) and draw the same pellets from its seed; the host batches hit confirms
  (18 B each) back to a guest shooter. No replicated bullet nodes (the BulletSpawner is gone).
- Pets (9fab5a5): the host runs every pet (place, look target, carrier) and the partner draws them from the
  snapshot, so both screens show the same pet in the same spot.
- Window shutters (1cc0fe8): one per window; a shut window's real customers move to the next open line.
- One camera authority (1d0a74c): a memory keeps the stage camera and turns fighting off on every screen.

Who can host, and what works:

| Host's line | Partner's line | Works how |
|---|---|---|
| Public IP, UPnP router | anything | Host screen opens UDP 7777, invite code, direct |
| Public IP, no UPnP | anything | forward UDP 7777 by hand, or Tailscale |
| CGNAT (Globe 10.x WAN) | public IP | the partner hosts instead (their screen says "You can host online") |
| CGNAT | CGNAT | Tailscale on both: direct if it punches through, else its free DERP relay (this round's target) |
| Same home network | same | LAN address, no code needed |

Limits, honestly: over DERP the round trip is what the relay gives (the model here: 34-40 ms base, a 1-2 s
stall about every minute; the real hkg relay was not measured this round); a stall shows as the partner freezing and catching up, not as a drop. A blackout
over the 35 s floor of the timeout drops the link; the reconnect covers up to about 36 s more (12 tries, 3 s
apart). The shop, pets and capsule wait through it; a night fight in progress goes on without the absent
player.
