# RDR2 Companion

Native iOS and Android companions for **Red Dead Redemption 2** Story Mode on PC.

- `plugin/` — the `.asi` mod, written in Rust. It reads game state about 5 times a second and serves it as JSON over a WebSocket on your LAN.
- `ios/` — the native SwiftUI app (iOS 17+). The original companion: live map, vitals, journal, codex, and waypoints.
- `android/` — the native Kotlin + Jetpack Compose client. It speaks the same protocol and mirrors the five iOS tabs.
- `web/` — the browser dashboard, kept as a protocol test bench.

Unofficial fan project. Story Mode only: the plugin pauses itself in Red Dead Online.

## Install (players)

You need RDR2 on PC (Steam, Rockstar Games Launcher or Epic) and a phone on the same network as the PC. Everything below is free.

### 1. Install ScriptHookRDR2

1. Download **Script Hook RDR2** by Alexander Blade from [dev-c.com/rdr2/scripthookrdr2](http://www.dev-c.com/rdr2/scripthookrdr2/).
2. From the zip, copy `ScriptHookRDR2.dll` and `dinput8.dll` into the game folder, next to `RDR2.exe`. You don't need `NativeTrainer.asi`.

   Steam's game folder is usually `C:\Program Files (x86)\Steam\steamapps\common\Red Dead Redemption 2`. In Steam: right-click the game › Manage › Browse local files.

Tested with ScriptHookRDR2 1.0.1491.17 on game version 1.0.1491.50. After a game update, ScriptHook (and so the companion) may stop working until ScriptHook is updated.

### 2. Install the companion plugin

1. Close the game completely. Windows locks the plugin file while the game runs.
2. Download `rdr2_companion.asi` from the [latest release](../../releases/latest) and copy it into the same game folder.
3. Start the game and load **Story Mode**. When Windows Firewall asks about RDR2.exe, allow it on **private** networks.
4. Check `rdr2-companion.log` in the game folder. It should say `listening on ws://0.0.0.0:8765`.

If the phone can't connect, allow the port yourself (run PowerShell as administrator):

```powershell
New-NetFirewallRule -DisplayName "RDR2 Companion" -Direction Inbound -Protocol TCP -LocalPort 8765 -Action Allow
```

To uninstall, delete `rdr2_companion.asi` (and `rdr2-companion.log`) from the game folder.

### 3. Install an app

- **Android:** download `rdr2-companion.apk` from the [latest release](../../releases/latest) and open it on the phone. Android asks you to allow installing apps from your browser or file manager the first time.
- **iPhone:** not in the App Store yet. You can build it yourself with Xcode on a Mac (see [The iOS app](#the-ios-app)).
- **Browser (any device):** download `rdr2-companion-dashboard.zip` from the release, unzip it, and open `index.html`. On the gaming PC it connects by itself; from another device, type the PC's address into the box.

### 4. Connect

Find the PC's local address: run `ipconfig` and look for the IPv4 address (for example `192.168.1.20`). Enter it in the app. The app adds port 8765 for you. Start the game first: the plugin only listens while Story Mode is loaded.

There's no password, so anyone on your network can see your game state and set waypoints. Never forward port 8765 on your router.

## The iOS app

<p align="center"><em>Live map · condition rings · journal · codex · waypoints</em></p>

**Requirements:** Xcode 27 on macOS 27, an iPhone on iOS 17 or later, and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`). The app is built for iPhone.

### Run it

```bash
cd ios
xcodegen generate
open RDR2Companion.xcodeproj
```

Select the `RDR2Companion` scheme, choose your iPhone (or an iOS simulator), and press Run. If Xcode asks for a development team, pick yours; the bundle id is `dev.golubaca.rdr2companion`.

From the command line, simulator builds need no signing:

```bash
cd ios
xcodebuild -project RDR2Companion.xcodeproj -scheme RDR2Companion \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' build
```

The first launch asks for the gaming PC's LAN address (for example `192.168.1.20`). The plugin listens on port `8765`; the app adds it for you. Keep the phone on the same Wi-Fi as the PC and allow RDR2.exe through Windows Firewall on private networks. On iOS, allow **Local Network** access when prompted.

The app permits cleartext WebSockets (`ws://`) so it can reach the plugin directly; it only uses that exception for the PC address you enter. Map tiles use HTTPS.

### Tailscale / remote play

The plugin listens on `0.0.0.0:8765`, so it accepts Tailscale connections. Enter the PC's `100.x` Tailscale IP (or its MagicDNS name).

If the app says **“No answer from …:8765”**, the WebSocket never opened. That is outside the app:

1. Start RDR2 in **Story Mode** first. The plugin only starts listening once the game script runs; opening the app with the game closed will time out.
2. On the PC, check `rdr2-companion.log` for `listening on ws://0.0.0.0:8765`.
3. Allow inbound TCP `8765` on **all** Windows firewall profiles (Tailscale's adapter is often treated as Public):
   ```powershell
   New-NetFirewallRule -DisplayName "RDR2 Companion" -Direction Inbound -Protocol TCP -LocalPort 8765 -Action Allow
   ```
4. Verify the PC's Tailscale IP with `tailscale ip -4`, and that the phone's Tailscale app shows the PC online. Check ACLs if you have a restrictive tailnet.
5. Check that the phone did not deny **Local Network** access in Settings › Privacy & Security › Local Network.

Once the WebSocket opens but the game is still loading, the app says **“WAITING FOR THE GAME”** instead of “LINK LOST”. That distinction is intentional: it tells you whether the problem is the PC/network or just the game.

The app reconnects automatically, remembers recent PCs, and keeps the last state on screen if the link drops.

### What's in it

- **Map** — Rockstar's Social Club map tiles, cached on disk (the overview is prefetched so it still opens offline). Pinch to zoom, drag to pan, double-tap to zoom in. Tap empty land to set a waypoint; tap a marker to inspect it first. The gold trail follows Arthur, and a dashed line and distance/bearing run to the companion waypoint.
- **Map layers** — shops, hunting and treasure, collectibles, sights, plus live horses, animals, fish, gold, and money. Live pelt ratings show as stars, and perfect animals have their own layer.
- **Species filter** — Layers › Animal species. Search every animal, fish and horse; selecting one turns on the live layers and hides every other species. Multiple selections work, and perfect animals stay on their own layer so you can isolate 3-star animals only.
- **Find** — search all 749 places by name or type, nearest first, then fly the map there or set a waypoint. The nearby list shows every loaded animal and loot item, sorted by distance.
- **Arthur** — health, stamina, and Dead Eye bars with cores; horse condition and distance; the in-game clock, date, weather, cash, bounty, and coordinates.
- **Journal** — all nine story challenges with rank progress, plus the lifetime stats grouped as a ledger.
- **Codex / Animals** — the in-game discovered counts for animals, fish, herbs, horses, and gangs, plus per-entry killed/skinned/tracked tallies for all 230 animals, fish, and herbs. Tap an animal for a full field page: photo, clean-kill guide, habitat and best spot, quality yields, live tallies, and every Trapper/Pearson item that uses its parts.
- **Crafting** — the full Trapper sets and items, Fence trinkets and talismans, Pearson camp upgrades and satchels, campfire and tonic recipes, and a plant guide. Check items off as you craft them: the checklist is saved on the phone and appears under My Collection. The game does not expose crafting progress through ScriptHook, so this is your own tracker.
- **Campfire (settings)** — connection details, auto-reconnect, map trail, haptics, keep screen awake, and the map tile cache. Keep screen awake is on by default and stops iOS auto-locking while the app is open; it uses more battery.

The field guide data comes from the MIT-licensed **RDR2 Field Ledger** (animal locations, clean-kill notes, Trapper/Pearson/Fence recipes, sets and recipes) and **LukyVj/rdr2-naturalist-almanac** (animal prose and Rockstar compendium photo links). Crafting item prices are shown where the source provides them; photos are © Rockstar Games.

The map intentionally uses the same world-to-map fit as the dashboard
(`lat = 0.01552·y − 63.6`, `lng = 0.01552·x + 111.29`), so both clients agree on
where every marker belongs. Positions are game-world coordinates in metres;
heading is 0 = north, counter-clockwise.

### Trying it without the game

`tools/mock_server.mjs` speaks the same protocol as the plugin, with a rider
looping around Valentine and a populated codex. No dependencies:

```bash
node tools/mock_server.mjs
```

Add `--online` to send only the Red Dead Online paused notice. Set `PORT` to use a port other than 8765.

- **iOS Simulator:** connect to `127.0.0.1`.
- **Android emulator:** connect to `10.0.2.2` (the emulator's host alias).
- **Phone:** connect to the host machine's LAN address. The host and phone must be
  on the same network, and macOS may ask you to allow incoming connections for Node.

It is a development tool, not a clone of the game state.

For a Debug build, `RDR2_COMPANION_HOST` pre-fills the PC address so a fresh
install skips typing. Set it in the scheme's environment, or launch a paired
phone from the terminal:

```bash
xcrun devicectl device process launch --device <UDID> \
  --environment-variables '{"RDR2_COMPANION_HOST":"192.168.1.20"}' \
  dev.golubaca.rdr2companion
```

The variable is compiled out of Release builds.

### Game data

Both apps read their game data (compendium, field guide, crafting, horses, map locations, animal models) from the JSON files in `data/v1/`. The apps bundle a copy, and the `Publish data` workflow serves the folder on GitHub Pages at `https://golubaca.github.io/rdr2-unofficial-companion/data/v1/`. When an app opens (at most once an hour), it fetches `manifest.json`, downloads only the files whose SHA-256 changed, and swaps them in while the app is open. So **a data fix reaches players when it's pushed to `main`, without an app release.** If a download fails, the app keeps the data it has. An app update drops the downloaded copies and starts from its own bundled data.

Data changes that older apps can't read (a renamed or retyped field) go in a new `data/v2/` folder with an app release that reads it. Old apps keep reading `v1`. Adding a field is fine in `v1`.

- `python3 tools/build_app_data.py` bakes `web/locations.js`, `web/compendium.js`, and `web/models.js` into `data/v1/`. Run it after updating any of those.
- `node tools/build_guide_data.mjs` rebuilds the animal field guide and crafting database in `data/v1/` from RDR2 Field Ledger (MIT) and the naturalist almanac. It needs network access. Fixes for species the source files under the wrong animal go in its `OWN_GROUP` table.
- `tools/build_manifest.py` writes the manifest; the workflow runs it, so there's no need to commit one.
- `swift tools/make_icon.swift` redraws the 1024 px app icon.

The app fetches map tiles from `s.rsg.sc` and needs internet the first time an
area is viewed. They are cached under the app's Caches directory; “Clear” in
settings empties that cache. Low zoom levels are prefetched after the first
successful connection so the overview survives offline.

## Android app

The Android client lives in `android/` and uses Kotlin, Jetpack Compose, OkHttp WebSockets, and the same `data/v1` JSON as the iOS app. It targets Android 26+ and compiles against SDK 36. The Gradle wrapper is committed, so only JDK 17 and the Android SDK are required.

```bash
cd android
./gradlew assembleDebug
# Windows: gradlew.bat assembleDebug
```

Install `android/app/build/outputs/apk/debug/app-debug.apk` on a device or emulator. The app asks for the gaming PC address exactly like the iOS app.

- **Emulator:** use `10.0.2.2` for the host machine, not `127.0.0.1`.
- **Physical phone:** use the PC's LAN or Tailscale IP. `adb reverse tcp:8765 tcp:8765` is a useful development shortcut.
- The Android manifest permits cleartext `ws://` for the plugin. Do not expose port `8765` to the internet.
- The app reconnects when it returns to the foreground; Android can suspend the socket in the background.

The Android client uses the same `watchStats`/`watchObjects` paging as the iOS app. It includes the map, character, journal, codex, crafting guide, local checklist, species filter, and connection settings. Map marker glyphs and labels are still being aligned with the iOS visual treatment.

## Plugin build and install (Windows)

```powershell
cd plugin; cargo build --release
```

1. Install [ScriptHookRDR2](http://www.dev-c.com/rdr2/scripthookrdr2/). Copy `ScriptHookRDR2.dll` and its ASI loader (`dinput8.dll`) into the game folder.
2. Copy `plugin/target/release/rdr2_companion.dll` into the game folder and rename it to `rdr2_companion.asi`.
3. Start the game in **Story Mode**. When Windows Firewall asks about RDR2.exe, allow it on **private** networks.
4. Check `rdr2-companion.log` in the game folder. It should say `listening on ws://0.0.0.0:8765`.

## Releasing

Each part has its own version, so a fix to one part doesn't force a release of the others:

| Part | Version lives in | Released through |
|---|---|---|
| Plugin (and the dashboard, which ships with it) | `plugin/Cargo.toml` | GitHub releases |
| Android app | `android/app/build.gradle.kts`: `versionName`, plus `versionCode` +1 for every build you hand out | GitHub releases |
| iOS app | `ios/project.yml`: `MARKETING_VERSION`, plus `CURRENT_PROJECT_VERSION` +1 for every TestFlight upload | TestFlight / App Store |

Versions follow semver: patch for fixes, minor for new features. Bump a version only in the release that ships it.

What keeps the parts compatible is the **protocol** number, not the versions. The plugin's `PROTOCOL` (`plugin/src/lib.rs`) must match `GameRepository.PROTOCOL` (Android) and `GameStore.protocolVersion` (iOS). Raise all three only for a change that breaks existing clients, such as a field removed or its meaning changed. New fields don't need it, since clients ignore what they don't know. On a mismatch the apps tell the player whether to update the plugin or the app.

To release, bump the version, commit and push, then run:

```powershell
.\tools\build_release.ps1 -Component android -Changes "Fixes the map freezing after a reconnect."
```

`-Component` takes `plugin`, `android` or both. The script rebuilds only those parts and copies the others from the latest GitHub release, so every release carries the current `.asi`, APK and dashboard (the README's "latest release" link always has everything). It writes `dist/notes.md` with the changes, each part's version and checksums, and checks the `.asi` doesn't contain your Windows user name. Look it over, then run it again with `-Publish` to create the release, tagged like `android-1.0.1` or `plugin-1.1.0-android-1.1.0`.

The APK is signed with a release key described in `android/keystore.properties` (git-ignored):

```properties
storeFile=../rdr2-companion-release.jks
storePassword=...
keyAlias=rdr2companion
keyPassword=...
```

Keep the keystore and its password backed up outside the repo. Android only installs an update signed with the same key, so losing it means players must uninstall to update.

## Web dashboard

Open `web/index.html` in a browser on the gaming PC. It connects to `127.0.0.1`
by default; to connect from another device, use `?host=<PC-IP>` or type the
address into the box. It shows live stats and a position map with your trail.

- Click the map or an icon: set a waypoint
- Mouse wheel: zoom
- Drag: pan
- Map icons panel: turn shop and collectible icons on or off (the browser remembers your choice)
- **Nearby (live)**: horses (breed and coat), animals, fish, plants, gold and money bags that the game has loaded around you, refreshed every second. Plants load within about 70 m. That's roughly what's within a few hundred metres, not the whole map. Dead animals are faded. Animal tooltips show pelt stars (★★☆), and perfect (3-star) animals have their own layer, which is on by default.
- Right-click an icon: mark it collected (faded with ✓); right-click again to undo. The "Collected" button switches between fading and hiding them. Treasure icons mark themselves when you pick up gold or money within 4 m and the nearest treasure icon is within 30 m. The game doesn't expose which collectibles you've already taken, so nothing older is known, and other kinds (cards, hats, ...) are marked by hand. Marks are saved in this browser only.

The map uses Rockstar's Social Club tiles, so it needs internet. The game-to-map formula comes from the RDR2 Collectors Map project (jeanropke/RDR2CollectorsMap).

Icon locations are baked into `web/locations.js` by `python tools/build_locations.py`:
- **Shops and most collectibles:** jeanropke/RDOMap (public domain). Online-only shops are left out.
- **Legendary animal zones:** Evasion3356/Rampagio (MIT), extracted from the game's hunting data.
- **Legendary fish, treasure and gold, cigarette cards, unique weapons, hats, rare items, mysteries:** the0neWhoKnocks/red-dead-redemption-2-map (MIT), whose markers were collected from IGN's map. Their coordinates are fitted onto this map from the collectibles both sources share (median error about 4 m).
- **Rare horses and gold-bar spots outside the treasure hunts:** no open source found, so they only show up live, under Nearby.

After regenerating, reload the dashboard with Ctrl+F5 so the browser doesn't keep the old file.

Animal and horse names come from the game's ped model list in femga/rdr3_discoveries, baked into `web/models.js` by `python tools/build_models.py`.

The compendium list (178 animals, 30 fish, 43 plants) follows the in-game Compendium: names and order are in `tools/compendium_ingame.json`, and `python tools/build_compendium.py` bakes it into `web/compendium.js`. The stat ids are checked against Evasion3356/Rampagio (MIT), which extracted them from the game scripts; 24 ids Rampagio lacks (some animals and 14 legendary fish) are marked unverified until a save confirms them.

## Protocol (for clients)

Connect to `ws://<PC-IP>:8765`. The server sends a text frame whenever the state changes, at most every ~200 ms:

```json
{
  "type": "state",
  "version": "1.1.0", "protocol": 1,
  "player": {
    "x": -297.4, "y": 791.2, "z": 118.3, "heading": 87.5,
    "health": 150, "healthMax": 150, "stamina": 80.0, "staminaMax": 100.0,
    "healthCore": 100, "staminaCore": 72,
    "deadEye": 40.0, "deadEyeMax": 100.0, "deadEyeCore": 55,
    "dead": false, "bounty": 0, "wantedLevel": 0
  },
  "horse": { "...same fields as player, without deadEye...": 0, "riding": true },
  "cash": 12345,
  "time": { "hour": 14, "minute": 30, "weekday": 3, "day": 12, "month": 5, "year": 1899 },
  "weather": { "current": "SUNNY", "next": "CLOUDS", "blend": 0.25 },
  "onMission": false,
  "waypoint": { "x": -300.0, "y": 800.0 },
  "challenges": { "sharpshooter": { "rank": 3, "max": 10 }, "...": "bandit, explorer, gambler, herbalist, horseman, masterHunter, survivalist, weaponsExpert" },
  "stats": { "KILLS": 55, "DIST|MOUNT": 10448 },
  "compendium": { "animals": 1, "fish": 0, "herbs": 2, "horses": 1, "gangs": 1 },
  "nearby": {
    "peds": [[3846669566, -280.5, 801.2, false, 2]],
    "objects": [["s_pickup_goldbar01x", -305.0, 805.3]]
  }
}
```

- `horse` and `waypoint` can be `null`. `horse` is the horse you are riding, otherwise your saddle horse, otherwise your last mount.
- `cash`, `bounty` and money stats are in **cents**.
- `stats` holds only what a client asked for with `watchStats`, keyed `BASE` or `BASE|PERMUTATION`. A value is `null` if the game doesn't know that stat.
- `compendium` is the game's discovered count per category (`_COMPENDIUM_GET_NUM_OF_ENTRIES_IN_CATEGORY`), matching the in-game compendium (checked). Totals and per-entry flags aren't exposed.
- Cores are 0–100 (the inner rings). The other stat values are raw game numbers; divide by `…Max` to get a bar.
- `heading` is in degrees.
- `nearby` is refreshed about once a second. `peds` is every loaded non-human ped (animals, horses, fish) other than you, as `[model hash (unsigned), x, y, dead, quality]`. `quality` is the pelt rating from `_GET_PED_QUALITY`: 0, 1 or 2 for 1–3 stars, or -1 for none. `web/models.js` maps the hash to a name. `objects` holds only the models some client asked for with `watchObjects`, as `[model name, x, y]`.
- Any float the game returns as NaN is sent as `null`.
- `weather.*` is a name, or a hex hash if the weather is not in the plugin's list.
- `version` is the plugin version and `protocol` the protocol number (see [Releasing](#releasing)). Plugins before 1.1.0 send neither; treat that as protocol 1. Both are also in the paused frame.
- In Red Dead Online the plugin sends `{"type": "paused", "reason": "online", "version": "1.1.0", "protocol": 1}` instead of the state, at the same rate. Clients should show that the companion is paused, and must not treat it as a lost connection.

Commands a client can send:

```json
{ "cmd": "setWaypoint", "x": -300.0, "y": 800.0 }
{ "cmd": "clearWaypoint" }
{ "cmd": "watchStats", "stats": [["KILLS"], ["DIST", "MOUNT"]] }
{ "cmd": "watchObjects", "models": [["s_pickup_goldbar01x"], ["p_moneybag01x"]] }
```

The server ignores anything else, and any coordinate with an absolute value of 10000 or more. It also closes the connection on a message over 4 KB.

`watchStats` and `watchObjects` each replace *your connection's* list of that kind (at most 256 entries; plugins before 1.1.0 keep 128). The state includes the stats every connected client is watching, merged. A list is dropped when its client disconnects, so re-send it after you connect. The app's `Catalogue.stats` holds the stats confirmed to work, and it pages the ~570 compendium stats through `watchStats` 70 at a time.

### Stats found in game

Stat names come from femga/rdr3_discoveries (`AI/EVENTS/stat_values.lua`).
- **Empty permutation:** about 150 stats work, including `KILLS`, `HEADSHOTS`, `WEAPON_ACCURACY` (%), `FURTHEST_KILL` (m), `HONOR_CURRENT`, `LIFETIME_MONEY_EARNED` (cents), `MISSIONS_PROGRESSED`, `FISH_CAUGHT`, `DEATHS`, `BATHS_TAKEN` and `TOTAL_PLAYING_TIME` (ms).
- **`DIST` needs a travel mode:** `WALKING`, `RUNNING`, `SPRINTING`, `STEALTH`, `SWIMMING`, `MOUNT`, `WAGON`, `COACH`, `CART`, `CANOE` or `ROWBOAT`. The train is `DIST_TYPE|TRAIN`. The unit is metres (checked against a ride). `TOTAL_PLAYING_TIME` is milliseconds.
- **Compendium stats use the item id as the permutation:**
  - Animals: `KILLED`, `SKINNED` and `TRACKED`, for example `KILLED|at_wolf` (not every animal has `TRACKED`).
  - Fish: `CAUGHT|at_fperch`.
  - Herbs: `PICK|herb_wild_mint`.
  - That's about 570 values, more than the 128-stat cap. Clients request them in pages of 70 every second, sending their normal stats with each page.
- **Discovered/studied** isn't a stat. The plugin reports per-category discovered counts instead. The per-entry natives (`COMPENDIUM_GET_ENTRY_BY_STAT_ITEM`, the subcategory getters) were tried in game: they return an entry ID hash whether or not the entry is discovered, so they can't tell discovered from not.
- `TIME_PLAYED`'s permutation is still unknown.

### Map

Positions are game world coordinates, not map pixels. Pick 2–3 places you can find on your map image, read their `x`/`y` in game, and fit a linear transform from world to pixel. RDR2's map is not rotated, so you only need a scale and an offset per axis.

The iOS map uses Rockstar's map tiles (`https://s.rsg.sc/sc/images/games/RDR2/map/game/{z}/{x}/{y}.jpg`, 256 px, zooms 2–7). The projection is above; tile `(x, y)` at zoom `z` starts at Leaflet map pixel `(256x, 256y)`, and Leaflet map pixels are `lng·2^z` and `−lat·2^z`.

## Known limits

- Tested in game (Story Mode, Nov 2026): the state stream, cash, and `setWaypoint` (route and marker both show).
- `setWaypoint` draws a GPS route plus a waypoint-icon map blip (both checked in game), not the real player waypoint. No documented native sets that. The route starts from where you stood when it was set, and `waypoint` in the state shows only a waypoint you place yourself.
- Commands run only while the game is unpaused.
- No mission name. The game exposes only "on a mission: yes/no" (`GET_MISSION_FLAG`) through natives.
- No authentication. Anyone on your LAN can read the state and set waypoints. Don't port-forward 8765.
- Story Mode only. In Red Dead Online (`NETWORK_IS_GAME_IN_PROGRESS`) the plugin sends only a paused notice instead of the state, ignores commands, and logs "online session: plugin paused". The dashboard and both apps show the notice. It resumes when you return to Story Mode.
- The iOS app is iPhone-only for now, iOS 17+. Both apps need the map tiles to be reachable the first time an area is viewed. Everything else works offline.

## Contributing

Fixes are welcome, especially to the game data (missing or misnamed animals, wrong guide pages, misplaced markers). Fork the repo, make the change and open a pull request into `dev`. [CONTRIBUTING.md](CONTRIBUTING.md) explains where each piece of data comes from and how to regenerate it.

## License

MIT, see [LICENSE](LICENSE). This is an unofficial fan project, not affiliated with Rockstar Games or Take-Two Interactive. Third-party code and data, their licenses, and the Rockstar content the apps load are listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
