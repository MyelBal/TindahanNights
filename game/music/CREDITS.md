# Music credits

Tindahan Nights makes its day, dawn/title and memory music in code (autoload/sfx.gd). The tracks in this
folder are by other people. All four are **CC0 1.0** (public domain dedication): no credit is required, they
are credited anyway, here and on the in-game Credits screen (scripts/ui/credits.gd, `Credits.MUSIC`).

Each license was read on the track's own OpenGameArt page ("License(s): CC0") on 2026-11-27.

| File | Plays | Title | Author | License | Source |
|---|---|---|---|---|---|
| `night.ogg` | every night but the finale | Post Apocalyptic Wastelands (page: "Horror Atmosphere") | Juhani Junkala (SubspaceAudio) | CC0 | https://opengameart.org/content/horror-atmosphere |
| `boss.ogg` | while a boss is out | Heavy Boss Battle 1 | MintoDog | CC0 | https://opengameart.org/content/heavy-boss-battle-1 |
| `final.ogg` | the finale night and the final boss | Epic Boss Battle [Seamlessly Looping] (page: "Boss Battle Music") | Juhani Junkala (SubspaceAudio) | CC0 | https://opengameart.org/content/boss-battle-music |
| `forest.ogg` | the forest (expedition) | Cathedral in the forest (ambient loop) | congusbongus | CC0 | https://opengameart.org/content/cathedral-in-the-forest-ambient-loop |

## How they were prepared

Downloaded into an empty folder outside the repo, then re-encoded with ffmpeg to Ogg Vorbis (metadata
stripped) at one loudness, about -18 LUFS integrated (night -19.8: its peaks reach full scale, so it sits a
little lower), every true peak under 0 dBFS:

| File | Length | Size | Vorbis quality | Loudness |
|---|---|---|---|---|
| `night.ogg` | 5:24 | 2.9 MB | q1 | -19.8 LUFS |
| `boss.ogg` | 1:48 | 1.4 MB | q3 | -18.0 LUFS |
| `final.ogg` | 2:03 | 1.7 MB | q3 | -18.1 LUFS |
| `forest.ogg` | 2:17 | 1.1 MB | q2 | -18.1 LUFS |

7.2 MB in all. They loop because `Sfx` sets `loop = true` when it loads a track (autoload/sfx.gd); the
`.import` files are not in git (`*.import` is ignored), so a fresh checkout does not depend on them.
tests/test_music.gd checks the tracks load, loop, and stay at most 4 MB each and 20 MB together.

To replace one for yourself without re-exporting, drop `<name>.ogg` into the game's user folder
(`%APPDATA%/Godot/app_userdata/Tindahan Nights/music/`): it wins over the shipped one.
