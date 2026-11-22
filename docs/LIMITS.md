# Limits of this machine and of the autonomous workflow

Read this before running the game for tests. It records what has gone wrong and the rules that came from it.

## Incident: GPU driver crash (2026-11-22, 8:15 PM)
- **What happened:** the laptop blue-screened with `0x116 VIDEO_TDR_FAILURE` and rebooted by itself. All open apps closed. The crash dump is `C:\Windows\Minidump\112226-23484-01.dmp`.
- **When:** in the middle of an autonomous test batch: several Godot runs in a row (memory scene, a night with towers), rendering Forward+ 3D on the RTX 5050 at an uncapped frame rate (often 160+ FPS), sometimes two game windows at once (online host + client).
- **Cause (most likely):** sustained heavy GPU load. The graphics driver stopped responding for more than 2 s and Windows could not reset it. The laptop switches between two GPUs (AMD Radeon 780M and NVIDIA RTX 5050, driver 32.0.16.2101 from October), which makes this more likely.
- **Not the cause:** the Windows sleep and screen timeouts (sleep keeps apps open and wakes to the lock screen, not the Lenovo logo).

## The machine
- Windows 11 laptop (Lenovo), AMD Radeon 780M + NVIDIA GeForce RTX 5050 Laptop GPU.
- One person's daily computer: a crash closes their apps and can lose their unsaved work.
- The owner updates drivers themselves (Lenovo Vantage or the NVIDIA app). The agent never changes drivers or system settings.

## Rules for test runs (from now on)
1. **Test runs are light by default.** Any run with a test flag (`--shot`, `--storebot`, `--bot`, `--testsave`, `--quit-at`, `--log`) caps the frame rate at 60 and uses low graphics quality. The game enforces this (world.gd, `_parse_args`). Pass `--hq` only for the one screenshot that must show the real look.
2. **One game window at a time**, except the online regression (host + client), and that one runs once per commit, not per edit.
3. **Short runs.** Use `--quit-at` as soon as the needed moment has passed. Prefer `--fastday`, `--keep-prep`, `--spawn` and friends to get there quickly.
4. **Pause between heavy runs.** No back-to-back loops of 4+ full renders. Use the headless tests (no GPU) for logic.
5. **Plugged in.** If the laptop is on battery, keep tests to the headless suite.
6. **If a crash happens again:** stop testing, read the newest file in `C:\Windows\Minidump` and the System log (`Get-WinEvent` Id 41, 1001, 6008), and tell the user. Never retry the same heavy batch.

## Other known limits of the workflow
- **Session limits:** long turns can be cut off mid-command (it happened at the same moment as the crash). Commit after every working step so nothing is lost; uncommitted edits may be half-applied.
- **Screenshots can't hear:** audio (music, effects) is checked only by its state (`playing`, volume), never by ear. Ask the user how it sounds.
- **The agent sees single frames:** motion (animation feel, camera moves) is judged from bursts of stills. Ask the user to play and report.
- **Headless tests do not compile scene scripts:** always do one real launch and grep for `SCRIPT ERROR` after edits.
- **No paid or keyed services, no downloads of unknown code** (e.g. spritecast was reviewed and not installed).
