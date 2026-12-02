# Overnight QA, 2026-12-02

Asked for: play start to finish on fast forward, play it like a careless stranger who clicks random things and
tries to break it, find and fix bugs, resume by itself after a session limit, report by morning.

## Summary

Eleven real bugs found and fixed, in six commits. Tests: 785 passed, 0 failed. Boot check: PASS. Nothing was pushed,
and the export zip was not rebuilt.

The worst ones a player could hit:

1. **A dead end for a struggling store.** With ₱0 and nothing on the shelves, the store could never earn again.
   The 10x-speed campaign bot sat at ₱0 from day 10 to day 35. Now the supplier fronts two boxes of the
   cheapest goods on any morning that finds the store broke and empty.
2. **An empty store after New game.** Grow the store to Dale or higher, quit to the title, start a new game: the
   sari-sari store had no shelves, no light and no register, plus thousands of errors every frame. Quitting to
   the title now builds the world anew. That also drops what a session left behind: the finale's red sky, a
   memory scene still on the title screen, the last town's pets and staff.
3. **A payment panel stuck on screen for good.** Opening a panel while a payment was due could open the cash
   register twice; the first copy stayed on screen and threw errors at every click.
4. **Free goods.** After handing an order over, the goods could be taken back off the tray, or the tindera could
   be called over (which put the tray back on the shelf), and the customer still paid.
5. **The joiner's crash in the two-player boss run** (yesterday's open item). Traced to the dummy renderer that
   headless test runs use: terrain chunks loading on a worker thread raced the main thread over its
   non-thread-safe mesh list and corrupted the heap. Headless runs now load on the main thread. The same pair
   run then went through the whole Sitan fight on both sides with 0 script errors. **This is a test-harness
   crash, not the crash you saw in the real game** (see "Not fixed" below).
6. **Saves could be destroyed by a crash mid-write.** The save was written in place. It is now written to a
   temporary file, the last good save is kept as `save.dat.bak`, and a damaged save falls back to the backup and
   is kept as `save.dat.broken` instead of being overwritten. Starting a New game over an existing town keeps
   the old one as `save.dat.old`.

The rest are below. The rules fixes (1, 5 to 12) have tests; the UI and quit-to-title fixes were checked by rerunning the monkey seeds that found them.

## Checklist

- [x] 1. Joiner crash seen in the two-player boss run: found (headless test harness only) and fixed
- [x] 2. Fuzz every server request (wrong types, wrong phase, huge and negative numbers, strangers, repeats)
- [x] 3. Monkey: random clicks, keys and menus, every phase, several seeds (headless; see "Not tested")
- [~] 4. Full playthrough on fast forward: day 1 to day 35 at 10x. The bot cannot beat the finale (see below)
- [~] 5. Two players: the boss run over the relay link passed; monkey on both sides not done
- [x] 6. Save files: cut short at 7 points, garbage, wrong types, a newer version, a crash between renames
- [x] 7. Sitan's entrance, goons and houses with two players: the joiner sees the same beats
- [x] 8. Final: full tests, boot check

## Findings

| # | What happened | How it was found | Status |
|---|---|---|---|
| 1 | Broke and empty store never recovers (₱0 from day 10 to 35) | 10x campaign bot | Fixed `ad10798`: `StoreRules.supplier_help` |
| 2 | New game after a grown store: sari-sari interior gone, errors every frame | monkey seed 7 | Fixed `fc60eb6`: the title rebuilds the world (`world.gd` `_leave`) |
| 3 | After quitting a memory scene, its UI stayed on the title; a finale's red sky stayed | monkey seed 5 | Fixed `fc60eb6` (same) |
| 4 | Cash register opened twice; the first stayed on screen for good | monkey seed 4 | Fixed `fc60eb6`: `StoreUI._drop_modal` |
| 5 | Goods taken back off the tray after handover, still paid | request fuzz | Fixed `687bad7`: `take`/`return` answer "busy" while paying |
| 6 | Calling the tindera mid-payment put the sold goods back on the shelf | reading the rules | Fixed `687bad7`: refused while paying |
| 7 | Change bigger than the money in the drawer made money negative | request fuzz | Fixed `687bad7`: "You do not have that much to give" |
| 8 | `buy` with a negative count paid the player | request fuzz | Fixed `687bad7` |
| 9 | Towers could be built on pads that do not exist, or towers not unlocked | request fuzz | Fixed `687bad7` |
| 10 | A double click on Upgrade upgraded a tower twice (also branch upgrade, 2x speed, tindera) | reading the rules | Fixed `687bad7`: each request carries the level or state the player saw |
| 11 | Every request is now checked against a table (`RequestRules`) before a rule sees it: unknown action, wrong type, missing or extra argument, NaN, huge numbers, unknown ids, wrong phase. A refused one is answered, so a waiting button comes back | request fuzz (14,000 random requests: 0 errors after) | Fixed `687bad7`, `fc60eb6` |
| 12 | A crash or full disk during a save could destroy it | reading the code against the save-systems guide | Fixed `de85275`: `SaveFile` |
| 13 | Joiner crash in headless two-player runs (heap corruption from threaded terrain loading in the dummy renderer) | monkey seed 5 printed the RID errors that precede it | Fixed `fc60eb6` |
| 14 | Towers read a creature freed earlier the same frame (script errors in normal nights) | campaign bot | Fixed `ad10798` |
| 15 | Camera blend after quitting to the title read a freed camera (errors) | monkey seed 3 | Fixed `fc60eb6` |
| 16 | Tab lock-on with a creature that had just died (script error) | monkey seed 5 | Fixed `fc60eb6` |
| 17 | Joiner: Sitan's death camera read his copy after it left the tree (1 error) | pair run | Fixed `ad10798` |
| 18 | "Sold for ₱0" toast on the second click of a double click on Sell | request fuzz | Fixed `687bad7` |
| 19 | A test preview of a memory chapter set the save path back to the REAL save, even in test runs | reading the code | Fixed `de85275` |

## How it was tested

- `tools/monkey.sh OUTDIR SEED SECONDS [flags]` runs `game/tests/qa_monkey.gd` (not in the exported game). It
  presses random keys, holds movement keys, clicks random buttons and spots (double clicks too), scrolls, types
  junk into text fields and, with `--fuzz`, sends the host random requests. It checks invariants every second:
  money, day, reputation, store HP and stock never negative or a wrong type; phase known; towers on real pads;
  players in the world. It flags a phase that lasts 4 minutes. Each run uses its own empty user folder
  (APPDATA), so your save, settings, logs and memory capsule were never touched. It runs headless, so no real
  file dialog opens. File pickers are also forced shut.
- `--ff=N` (new test flag): the whole game runs N times faster.
- Seven monkey seeds of 1 to 4.5 minutes each, about 60,000 actions in all, through the menu, day, closing,
  night, dawn, memory and back to the title.
- A campaign bot at 10x: day 1 to day 35 before the supplier fix, day 1 to day 21 after it. After it, the supplier
  stepped in 10 times and the store earned ₱53 to ₱185 every day again (before: ₱0 every day from day 10). The
  bot still lost the store every night, so the repair bill took that money each dawn (see "Not fixed").
- The two-player relay pair with the finale: host and joiner both went through Sitan's whole scene; the joiner
  logged every beat (dark 0, spotlights 1.0, rumble 3.2, burst 5.0, speak 15.5, bleed 26.0, awake 28.5, death
  70.0 to 79.5) and "FINAL scene gone, caves back: 2".

## Not fixed (needs you)

- **Your real game's crashes.** The Windows event log shows TindahanNights.exe crashing on 11/22 to 11/27: heap
  corruption (0xc0000374 in ntdll) three times, and access violations at two fixed addresses six times. Tonight's
  crash was the headless test harness, which your exported game does not use (it has a real renderer). Whether
  your crashes share a cause is not known. Without symbols they cannot be traced from here. If it happens
  again, the newest file in `%APPDATA%\Godot\app_userdata\Tindahan Nights\logs` holds the last lines before it.
- **The campaign bot loses the store almost every night** and never reaches the finale on its own. The bot plays
  badly: it builds on random pads and keeps ₱200 in hand. Its runs say nothing about balance. It does show that
  a losing player falls into a spiral: repair bills, -8 reputation per fall, then no money for stock. The
  supplier fix stops the dead end, not the spiral: after it the store sold ₱53 to ₱185 a day again, and each
  night's repair bill (₱63 to ₱204) took all of it, because the bot never kept enough to build a tower. Worth a look by hand: is losing three nights in a row
  recoverable for a real player?
  **Update, later on 12-02 (`a9c08cb`):** a dawn's repair bills now take at most half the wallet (bayanihan),
  and the early nights lost the bosses that were never meant to be there (the Kapre Lord on night 2, two
  bosses on night 3...), which the night pressure check (docs/STRATEGY.md) showed as walls on nights 2 to 8.
- "Lambda capture was freed" engine errors (3 to 17 per run). They are harmless (the call is skipped) but noisy;
  they come from timers whose node was freed first. Not traced.

## Not tested

- Nothing was played in a real window or looked at on screen tonight. The monkey ran headless, so it found
  logic and UI-flow bugs, not visual ones.
- The monkey on both sides of a two-player game, and leaving or rejoining at bad moments.
- Your partner's weaker GPU, and sound by ear.
- The ending and the move to the next town (the bot never won the finale).
- `export\TindahanNights_signed.zip` is still the round-6 build. It has none of the last two days' work.

## Used tonight

The gamedev-skills repo you shared (github.com/gamedev-skills/awesome-gamedev-agent-skills): its save-systems guide
pointed at the in-place save (finding 12). Its tower-defense guide's advice to tune waves and income together
fits finding 1. Nothing from it was installed. A pointer is saved in memory for future games.

Also disclosed: the portal and water commit of 12-01 (95d7b03) had a seam bug, fixed in 4c92e04; my first
diagnosis of it was wrong and made it worse.
