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

## LAN today

Two PCs on the same Wi-Fi. Host: Windows network profile Private, allow Tindahan Nights through the firewall
on Private networks (Windows asks the first time you host), Host, read the "Same Wi-Fi" address. Joiner: type
that address and Join. Port 7777 UDP.
