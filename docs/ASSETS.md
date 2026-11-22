# Music and assets

Everything in the game today is made in code: voxel models, effects and all sounds and music. That means there are no license problems, and nothing to credit except the fonts (Fredoka and Nunito, SIL Open Font License, in `game/fonts/`).

You can replace any music track with a real recording. No coding is needed.

## Music per area

| File name | Plays during | Built-in sound | What to look for |
|---|---|---|---|
| `title.ogg` | Title screen and dawn | Music-box waltz | Gentle, warm, a little nostalgic (ukulele, music box, soft guitar) |
| `day.ogg` | Store day and results | Plucked pentatonic over soft chords | Bright, cozy, easygoing (acoustic guitar, rondalla, light percussion) |
| `night.ogg` | Night defense | Drone, heartbeat drum, eerie bells | Tense but not scary-loud (low strings, kulintang or gongs, taiko-like drums) |
| `forest.ogg` | Expedition forest | Bamboo marimba, wood blocks, birds | Adventurous, outdoorsy (bamboo flute, marimba, birdsong ambience) |
| `memory.ogg` | Memory chapters | Slow warm piano | Soft piano or guitar, romantic, unhurried |

### How to add your own track
1. Get the track as **.ogg** (Ogg Vorbis). For an .mp3 or .wav, convert it with the free [Audacity](https://www.audacityteam.org/): File > Export > Ogg.
2. Rename it to one of the file names above.
3. Put it in this folder (paste the path into the Windows Explorer address bar; create the `music` folder if it is missing):
   `%APPDATA%\Godot\app_userdata\Tindahan Nights\music\`
4. Restart the game. Your track replaces the built-in one and loops. Delete the file to get the built-in track back.

To ship tracks inside the .exe instead, put them in `game/music/` with the same names and re-export.

## Where to get free music and sounds (safe licenses)

| Source | License | Notes |
|---|---|---|
| [Kenney](https://kenney.nl/assets/category:Audio) | CC0 (public domain) | UI clicks, impacts, jingles, RPG sounds. No credit needed. |
| [OpenGameArt](https://opengameart.org/art-search-advanced?field_art_type_tid%5B%5D=12) | Filter to **CC0** | Lots of loopable game music. Check each track's license line. |
| [FreePD](https://freepd.com/) | Public domain | Music in every mood. No credit needed. |
| [Pixabay Music](https://pixabay.com/music/) | Pixabay Content License | Free and no credit needed, but you may not resell the track on its own. Fine for a gift. |
| [Incompetech](https://incompetech.com/music/royalty-free/music.html) (Kevin MacLeod) | CC BY 4.0 | Free, but needs a credit line (add it to `CREDITS.md`). |
| [Freesound](https://freesound.org/) | Mixed: CC0 or CC BY | Ambiences and birds. Filter by license; credit CC BY sounds. |

Good search words for a Filipino feel: "kulintang", "gong ensemble", "rondalla", "bandurria", "bamboo flute", "jungle birds ambience", "lo-fi piano".

Avoid songs from Spotify or YouTube, and anything labeled only "royalty free" without a clear license.

## Your own memories (voice and photos)
- Voice lines: `game/voice/README.md`
- Photos: `game/photos/README.md`
- Memory text: `game/data/memory_chapter1.json`
