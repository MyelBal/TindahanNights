# Tindahan Nights on Android

Version 1.0 runs on Android phones and tablets (Android 7 or newer, 64-bit). It plays together with
another phone or with the Windows PC game over **the same Wi-Fi or a phone's hotspot**. Online play from two
different houses is off in this version (see "Playing together" below).

## Installing on a phone

1. Download `TindahanNights.apk` from the GitHub release onto the phone. This link always gives the newest
   one: https://github.com/MyelBal/TindahanNights/releases/latest/download/TindahanNights.apk
2. Open it from the Downloads notification or the Files app.
3. Android asks to allow installs from this source (the browser or the Files app). Allow it, go back, and
   tap **Install**.
4. Play Protect may say it does not know the app. Tap **More details**, then **Install anyway**. The app is
   not on the Play Store, so Google has never scanned it. That is expected.

## Updating

Install the new APK over the old one, the same way. The saves stay.

Android only accepts an update that is signed with the same key as the installed app. Every release must be
built with the key in `.keys/` (see "Signing key"). If the key is lost, the only way to install a new build is
to uninstall the old one first, and uninstalling deletes the app's saves.

## Playing together (same Wi-Fi or hotspot)

Both devices must be on the same network: the same home Wi-Fi, or one phone turns on its hotspot and the
other device (phone or PC) connects to that hotspot.

1. One player taps **Host a new game** (or **Continue and host** to keep playing a save), types a name,
   and taps **Start hosting**.
2. The other player taps **Join partner**. Under **GAMES ON THIS WI-FI** the host's game appears with the
   host's name and day. Tap it.
3. If the game does not appear within a few seconds, type the address shown on the host's screen (for
   example `192.168.1.20`) into the box and tap **Join**.

Both devices must run the same version. A game from another version shows in the list, but it cannot be
joined until both are updated.

### When the game is not found

- **Guest Wi-Fi, café or school Wi-Fi.** These networks often keep devices apart ("AP isolation" or "client
  isolation"), so the devices cannot see each other at all. Use a phone hotspot instead.
- **PC as host.** Windows asks to allow Tindahan Nights through the firewall the first time it hosts. Allow it
  on **Private** networks, and set the Wi-Fi network itself to Private (Settings > Network & internet >
  Wi-Fi > the network > Network profile type > Private). The game uses UDP ports 7777 (the game) and 7778
  (the search).
- **Mobile data.** The phone must be on Wi-Fi (or hosting the hotspot). Mobile data alone does not work.
- **VPN apps** on the phone can hide the local network. Turn them off while playing.

## Touch controls

- **Left side:** the move stick appears where the thumb lands. Push it to the edge to run.
- **Right side:** drag to look or turn the camera. At night the big button fires; a quick tap on it aims at
  the nearest creature by itself.
- **In the store:** tap the shelf, the box, or the window itself to use it. A drag only turns the view.
- **Memories play themselves on a phone.** The phone does its part on its own, alone or with a PC partner, who
  plays theirs as usual. Only a capsule's **Go on** button is there, to move on sooner.
- **At night, USE shows only next to a knocked-down partner** (hold it to revive them).
- **The gun button** (bottom middle) opens a half-circle of guns. Tap one to switch.
- **Building:** tap a glowing pad to see the towers, or a tower to upgrade it.
- **Back gesture:** closes the open panel, leaves build mode, or opens the pause menu. It never quits the
  game.
- **Pause > Settings > Edit touch controls:** drag any button to move it, tap it, then Smaller or Bigger.
  Reset all puts everything back. Settings also has button size, see-through, look speed, vibration,
  text size, and 30 or 60 fps (30 saves battery).

## Automatic releases (developer)

Every push to `main` runs the tests and the boot check on GitHub (`.github/workflows/release.yml`). When the
push changed `game/` since the last release, it also builds the APK and the Windows zip and publishes them as
the next version (1.0.1, 1.0.2, ...). A docs or CI change makes no release, because both players need the same
version to play together. `tools/ci_plan.sh` picks the version: the last release plus one, or the version in
`game/project.godot` when that is higher (change it there for 1.1.0).

Actions > Release > Run workflow builds by hand: `build` attaches the files to the run without publishing,
`release` publishes even when the game did not change.

The workflow signs with the release key from three repository secrets: `ANDROID_KEYSTORE_BASE64` (the
keystore, base64), `ANDROID_KEYSTORE_USER` and `ANDROID_KEYSTORE_PASSWORD` (from `.keys/release.env`). It
refuses to publish an APK whose certificate is not the release key's.

## Building the APK (developer)

The tools live on `D:\DevTools` (nothing on C:):

- `D:\DevTools\Godot`: Godot 4.7.2 with the Android export templates.
- `D:\DevTools\jdk17`: the Java 17 JDK.
- `D:\DevTools\Android\Sdk`: the Android SDK (platform-tools, build-tools 35.0.1, platform 35).

Build the signed release APK:

```powershell
powershell -ExecutionPolicy Bypass -File tools\export_android.ps1
```

The APK goes to `export\TindahanNights.apk`. Add `-Install` to install it on a phone connected with USB
debugging (adb). Add `-DebugBuild` for a debug build. A debug build has another key, so it does not update a
release install.

### Signing key

The release key is `.keys\tindahan-release.keystore`. Its password is in `.keys\release.env`. Both files are
gitignored and must never be committed.

**Back up the whole `.keys` folder somewhere safe** (a USB drive, or a password manager that stores files).
Without it, no future update installs over the current app.
