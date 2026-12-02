# Tindahan Nights: How to Play

Run `export/TindahanNights.exe`. New here? Click **How to play** on the title screen (it also opens by itself before your first game, and it's in the Esc menu). To play online together, see `docs/play-online.md` (Tailscale).

## The loop
1. **Day: your sari-sari store (first person).**
   - Customers line up at the window with an order card.
   - Click shelves to put items on the counter, then click the window to hand the order over.
   - **Cash:** count the change on the register. Too little and they complain; too much is a loss.
   - **E-wallet (GPera / Mayamaya Pay):** check the phone receipt against the store details. Accepting a fake loses the sale; refusing a real one angers the customer.
   - **Suki:** a customer you serve happily on 3 different days becomes your suki (regular): they wait longer, tip more and get a heart tag.
   - **Utang:** write it in the listahan (counts as a loss today) or say no (reputation drops).
   - **Restock:** carry boxes from the BODEGA to the shelves. The fridge opens with a click.
   - **Pets:** Queenchie and Queenie (her two shih tzus) arrive on day 2, then Muning (cat) and Sisiw (chick). Walk up close and click to pet them. Three pets a day grows their bond, and their perks grow with it.
2. **Closing time: Results.**
   - Buy stock boxes and upgrade the store tier: Dale, then Osev, then Sebin Evelyn.
   - Hire Ate Lorna (tindera) and Kuya Ramon (restocker).
   - Buy and upgrade guns and armor.
3. **Night: tower defense (third person).**
   - The build phase lasts 25 s. Press **B** and click glowing pads to build towers; **N** starts the night early.
   - **Towers:** Turret, Albularyo Tower, Lantaka Cannon, Asin Shrine. Level 3 **EVOLVES** them, and you pick one of two forms: Plasma Gatling or Sumpit Sniper, Anito Spirit or Babaylan Flame, Meteor Mortar or Lantaka Battery, Holy Spring or Bawang Ward.
   - Click a tower to see its range, stats and damage numbers, change its target mode, upgrade/evolve it, or sell it.
   - Towers live underground by day. Each pad is a steel trapdoor: at night the towers ride up out of them one after another, in the order you built them, and they sink again when you are back behind the counter in the morning. Towers on the store's roof stand under solar panels that flip over.
   - Creatures follow the dirt paths. A path is not there until the night it opens: that night its dirt rises from the town out to the hills, then the place its creatures come from rises at the end (a cave, a dense thicket or a giant balete tree). The night before, the next path glows as a dashed ghost under a column of red smoke ("opens next night"), and the map shows it dashed, so you can plan for it. Its pads come up with it. Mist rolls in round the edge of the town and its paths' far ends through the build phase, lifts a little when the waves start so you can see where the creatures come from, and by morning leaves the town clear under a hazy horizon. Kill bounties pay for towers. Red arrows mark the lanes that will attack tonight. From night 2, the flying **Manananggal** ignores the paths and flies straight at the store; cannons cannot hit it.
   - **Bosses:** Kapre Lord (night 2), Aswang Matriarch and Tikbalang King (night 3). From night 4 the nights keep growing, with tougher creatures and rotating bosses (two at once from night 6).
4. **Dawn.**
   - Repairs are paid automatically.
   - Walk into the glowing EXPEDITION portal, or press its button, to explore the endless forest and open gold chests (they pay more the further out you go). Buy a LOT FOR SALE (press F) to open a branch store: it pays you every morning and can be upgraded twice (up to 3 branches). Creatures ambush you out there, with more and tougher ones on later days; each kill pays a bounty. Walk into HOME to start the next day.
5. **Memories.** After the first night: **"How it started"** (classroom, pen spin, the bike lesson).
6. **Campaign.** The goal line under the top bar shows your current chapter (13 in all, from "Open for business" to "Forever partners"). Each chapter pays a reward. Esc > Campaign lists them all.

## Controls
| Key | Action |
|---|---|
| WASD | Move |
| Mouse | Aim / look |
| Left click | Shoot / use |
| F | Interact, revive your partner (hold), open chests |
| 1-4 | Switch gun |
| R | Reload |
| V | Walis tingting sweep |
| Shift | Dash (tap), sprint (hold) |
| Space | Jump (small steps are hopped automatically) |
| H | Heal pulse (heals your partner too) |
| B | Build mode (night) |
| N | Start the night early (host) |
| Q / E, right-drag (or middle-drag), wheel | Rotate, tilt, zoom the camera |
| M | Map (or click the minimap) |
| Ctrl / Tab | Lock on to the creature nearest the cursor / next target |
| X | Ride your bike or vehicle (outside) |
| G | Your own window's shutter (keeps a disguised aswang out). A partner without a window of their own (the first store has one) cannot pull the host's. |
| Esc | Pause and settings |
| F2 / F3 | FPS counter / quality |

## Make it yours (no coding)
- **Music:** drop your own .ogg tracks in. See `docs/ASSETS.md` for file names and free sources.
- **Memory lines:** edit `game/data/memory_chapter1.json` (classroom lines, dialogue, montage, bike scene, ending).
- **Your voice:** record lines on your phone and save them as `game/voice/memory_01.ogg` (and so on). See `game/voice/README.md`.
- **Photos:** `game/photos/memory_01.png` and so on. See `game/photos/README.md`.
- **Pet names:** `game/scripts/store/pet_rules.gd`, the `"name"` fields.
- After editing, re-export with `powershell -ExecutionPolicy Bypass -File tools/export_windows.ps1`.

## Saves
The host saves automatically every morning and at closing time. The title screen shows **Continue (Day N)**.
