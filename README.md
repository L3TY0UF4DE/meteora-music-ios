# Meteora Music for iPhone

> **This repository is archived and no longer maintained.**
>
> Development has moved to **[Meteora Music Mobile](https://github.com/L3TY0UF4DE/meteora-music-mobile)**. Please use the new repository for the latest releases, issues, and pull requests.

A native SwiftUI Jellyfin music client for iOS. It streams the **original file**
from your server, so the codec, sample rate, bit depth, bitrate and channel
count shown in the app are exactly what you're hearing.

This is the standalone iOS repository in the Meteora Music suite. The Mac,
Android and Linux versions live in their own repositories.

## Features

- Sign in to any Jellyfin server (URL + username + password). The session is
  kept in the Apple Keychain.
- Five tabs: **Home**, **Albums**, **Search**, **Artists** and **Songs**.
- **Music library switcher:** a Layers button beside Settings in the Home toolbar opens the server's music libraries (Jellyfin views). The choice is remembered per account + server and scopes every collection and Search.
- **Home** shows recently added albums and shortcuts into the library; the gear
  button opens Settings.
- Album detail with large cover, Play / Shuffle, and track rows with audio
  detail. Artist pages list their albums and songs.
- **Now Playing** is its own full-screen page with an artwork-tinted ambient
  background, large artwork, scrubber, transport and an **Audio Quality card**.
- **Synced lyrics from Jellyfin** — the active line highlights and auto-scrolls
  while the track plays; tapping a timed line seeks to that point. Plain lyrics
  and "Lyrics not found" / retry / error states are included.
- Full-width mini player with artwork, progress and a whole-bar tap target.
- **Queue controls:** long-press any album or song (or use the ⋯ menu on an album page) for **Play Next** (the whole album for album cards), **Play After Current Album**, and **Add to Queue**.
- **Queue visibility & feedback:** a top-right **Queue** button in Now Playing opens a sheet with the current track and **Up Next**; tap an upcoming row to jump there. Successful queue actions show a brief top toast (“Added to queue”, “Added N tracks to queue”, “Playing next”, etc.) with a success haptic.
- **Launch experience:** the system launch screen uses the same deep purple as the splash, then a short logo bloom with a soft orbit ring and a synthesized chime (`ios/Resources/meteora-startup.wav`, reproducible with `python3 Tools/make_startup_sound.py`). Reduced Motion gets a simple fade instead of the animation.
- Background audio, lock-screen and Control Center controls via MediaPlayer.
- **Jellyfin dashboard reporting:** starts, 8-second progress heartbeats,
  pause/resume, seeks, track changes and stops go to `/Sessions/Playing`, so the
  server dashboard shows this iPhone playing the current track.
- **Settings:** auto-open player, audio details in lists, refresh library,
  clear artwork cache, account/server details and sign out.
- Only Apple system frameworks (SwiftUI, AVFoundation, MediaPlayer, ImageIO).
  No packages, analytics or web view.

## Requirements

- Xcode 26 or newer (built and tested against Xcode 27.3)
- iOS 26.0+ (Liquid Glass design)
- A Jellyfin server (10.x; 10.10+ for the lyrics endpoint)

## Run in Simulator

```bash
./Tools/run_simulator.sh
```

That builds the app, creates or reuses a simulator named "Meteora Music Test",
installs, and launches it. Or open `MeteoraMusic.xcodeproj` in Xcode, choose the
**MeteoraMusic** scheme and press Run.

The simulator build is ad-hoc signed by Xcode. That matters: an unsigned build
cannot use the keychain on recent iOS runtimes, so sign-in would not persist
between launches.

To skip typing credentials in a debug build:

```bash
METEORA_SERVER=http://192.168.1.10:8096 \
METEORA_USER=thomas \
METEORA_PASS=secret \
./Tools/run_simulator.sh
```

## Install on your iPhone

**Unsigned IPA:** the [latest GitHub Release](https://github.com/L3TY0UF4DE/meteora-music-ios/releases/latest) includes
`Meteora.Music.1.3.2-unsigned.ipa`. It is **unsigned** — no signing certificate,
provisioning profile, team ID, device UDID or other device-specific data — and
therefore will not install on an iPhone as-is. Re-sign it with your own Apple ID
using Xcode, AltStore, Sideloadly, or a similar tool before installing.

Or build and sign from source:

1. Clone this repository and open `MeteoraMusic.xcodeproj` in Xcode.
2. Select the **MeteoraMusic** scheme. In **Signing & Capabilities**, choose your
   Apple ID's Team (and change the bundle identifier if Xcode asks you to).
3. Connect your iPhone, unlock it and tap **Trust This Computer**. Enable
   **Settings → Privacy & Security → Developer Mode**, restart, then confirm
   after unlocking.
4. Select your iPhone as the run destination and press **Run**.

From the command line, with your iPhone connected and unlocked:

```bash
DEVELOPMENT_TEAM=<your-team-id> ./Tools/run_device.sh
```

If auto-detection misses your connected iPhone, pass it explicitly:
`METEORA_DEVICE_ID=<device-udid>`.

5. If the first launch says the developer is not trusted, open
   **Settings → General → VPN & Device Management**, tap your Apple
   Development entry and tap **Trust**. Then open Meteora Music.
6. Enter your Jellyfin server address, username and password.

The checked-in project uses the developer team that built it; changing
`DEVELOPMENT_TEAM` in `Tools/generate_project.py` and re-running it (or choosing
a team in Xcode) points it at your own team. A free (personal) Apple ID
provisioning profile expires after 7 days — re-run the build to refresh it. A
paid developer team gives a one-year profile.

## Testing without a server

`Tools/mock_server.py` implements just enough of the Jellyfin API (auth, items,
search, artwork, ranged audio streaming, artists and `/Audio/{id}/Lyrics`) and
serves four fictional albums covering FLAC 24/96, MP3 320, ALAC 16/44.1 and
FLAC 16/48. It uses only the Python standard library.

```bash
python3 Tools/mock_server.py --port 8096
```

`Tools/ModelChecks.swift` and `Tools/LyricsChecks.swift` are small Swift
command-line checks for the model formatting and lyrics parsing.

## Project layout

```
ios/Sources/App        app entry, navigation and debug auto-login
ios/Sources/Models     Jellyfin models and audio stats formatting
ios/Sources/Net        Jellyfin client, session store, keychain, lyrics
ios/Sources/Player     AVPlayer engine, playback clock, reporting, Now Playing
ios/Sources/Shared     library store, artwork loader, shared tokens
ios/Sources/Views      login, tab screens, album/artist pages, Now Playing
ios/Resources          Info.plist and Assets.xcassets
MeteoraMusic.xcodeproj standalone iOS Xcode project (MeteoraMusic scheme)
Tools                  project generator, mock server, run scripts, checks
```

`Tools/generate_project.py` regenerates the Xcode project after source files
are added or removed:

```bash
python3 Tools/generate_project.py
```
