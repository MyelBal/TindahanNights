# Limits of this machine and of the autonomous workflow

Read this before running the game for tests. It records what has gone wrong and the rules that came from it.

## CURRENT RULE (user, 2026-11-26 16:00): "you can do launches as long as no simultaneous"
- Launches (game runs and exports) one at a time, never two at once (one game window, one export, never
  overlapping). The per-hour count, the 2-minute gaps and the pause after 3 are lifted by the user.
- Still in force: never launch or export while the user's TindahanNights.exe runs (the tasklist check in
  every launch command), never kill the user's game, keep each run short with `timeout` and `--quit-at`.
- The incidents below are why the old limits existed: if the machine shows heat trouble again, go back to them.

## Incident: GPU driver crash (2026-11-22, 8:15 PM)
- **What happened:** the laptop blue-screened with `0x116 VIDEO_TDR_FAILURE` and rebooted by itself. All open apps closed. The crash dump is `C:\Windows\Minidump\112226-23484-01.dmp`.
- **When:** in the middle of an autonomous test batch: several Godot runs in a row (memory scene, a night with towers), rendering Forward+ 3D on the RTX 5050 at an uncapped frame rate (often 160+ FPS), sometimes two game windows at once (online host + client).
- **Cause (most likely):** sustained heavy GPU load. The graphics driver stopped responding for more than 2 s and Windows could not reset it. The laptop switches between two GPUs (AMD Radeon 780M and NVIDIA RTX 5050, driver 32.0.16.2101 from October), which makes this more likely.
- **Not the cause:** the Windows sleep and screen timeouts (sleep keeps apps open and wakes to the lock screen, not the Lenovo logo).

## Incident: CPU at 79°C (2026-11-23, crash hunt)
- **What happened:** five long game runs back to back (soak tests of 3 to 5 minutes each, plus an export) pushed the CPU (Ryzen 7 260) to 79°C. The user had to raise the cooler to 2800 rpm; it dropped to 46°C. Nothing broke, but this must not happen again.
- **Cause:** sustained CPU load with no pauses: Godot runs physics, chunk building and the game loop on the CPU even at 60 FPS and low graphics, and each export also loads the CPU.

- Windows 11 laptop (Lenovo), AMD Radeon 780M + NVIDIA GeForce RTX 5050 Laptop GPU.
- One person's daily computer: a crash closes their apps and can lose their unsaved work.
- The owner updates drivers themselves (Lenovo Vantage or the NVIDIA app). The agent never changes drivers or system settings.

## Incident: CPU at 79°C again (2026-11-23, evening)
- **What happened:** about a dozen SHORT launches (10 to 16 s each: screenshot bursts for the aswang scare, startup profiling at --hq) in one session took the CPU back to 79°C, even with the 90 s rule.
- **Cause:** every launch spends its first seconds building the whole world on one core (town 0.6 s, memory sets 0.75 s, then the outskirts terrain at about 7 FPS for 6 s). Many short launches add up like one long run.

## Rules for test runs (from now on)
00. **Launch budget: at most 4 game launches per iteration (any length), at least 2 minutes apart.** Plan screenshots so one launch answers several questions (bursts aligned with the `t=` on SHOT lines), use headless tests for logic, and when the user reports heat, no more launches in that iteration.
0. **Heat budget (CPU and GPU).** At most ONE run longer than 90 s per iteration, and never more than 3 minutes. After any run over 60 s, or after an export, wait at least 2 minutes before the next game launch (do code or docs meanwhile). Never chain more than 3 game launches without a pause. Soak or stress tests: one at a time, the shortest that proves the point (catch the bug in the first minute: log errors, then stop). Prefer headless tests for logic. If the user reports heat, stop all runs at once, check no Godot or TindahanNights process is left running, and continue with code only.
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
