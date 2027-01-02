# Halo

A native macOS launcher in the spirit of Alfred and Spotlight. It is built to be instant: apps, commands and clipboard history are matched in memory on every keystroke, and file search uses your Mac's existing Spotlight index. Halo keeps no index of its own.

## Features

- **Apps, files and the web:** fuzzy app search that learns your picks, file search by name, web searches by keyword.
- **Inline answers:** calculator, unit and currency conversion, time zones and date countdowns.
- **Clipboard history:** full-text search, pinned items, paste as plain text.
- **System commands:** power, volume, brightness, Wi-Fi, media keys, audio output, default browser, Keep Awake and more.
- **Two themes:** Spotlight and Mono, both following light and dark mode.
- **Native and private:** Swift, no third-party packages, no account. Clipboard history stays on your Mac.

Needs macOS 14 or later.

## Install

1. Download `Halo.dmg` from the latest [release](https://github.com/SunBhattacharjee/halo-launcher/releases).
2. Open it and drag Halo into Applications. To update, quit Halo first and choose **Replace**.
3. Open Halo. Builds aren't notarized yet, so macOS blocks the first launch: open **System Settings › Privacy & Security** and click **Open Anyway**. Or run:

```bash
xattr -dr com.apple.quarantine /Applications/Halo.app
```

4. Turn on **Accessibility** for Halo when asked (on macOS 26 it's called **Device Control and Data Access**). It's needed to paste from clipboard history, send media keys and read selected text. If the switch is on but pasting still asks for permission, remove Halo from that list with **–**, reopen Halo and turn it on again.
5. Press **⌥Space**.

## Build

### Without Xcode (GitHub Actions)

Every push runs the unit tests and builds `Halo.dmg` on a GitHub macOS runner. Download it from the run's **Halo-dmg** artifact under the **Actions** tab.

To publish a release, go to **Releases › Draft a new release**, create a tag such as `v0.2.0` targeting `main`, and publish. The tag build attaches `Halo.dmg` to the release automatically.

### Locally with Command Line Tools only

```bash
xcode-select --install
```

```bash
./scripts/make-dmg.sh && open build/Halo.dmg
```

Local builds are ad-hoc signed unless you pass a certificate: `SIGN_IDENTITY="Halo Dev" ./scripts/build-app.sh`.

### Stable signing (keeps Accessibility across updates)

macOS ties Accessibility permission to the app's signature. CI signs every build with the same self-signed "Halo Dev" certificate when two repository secrets are set, so the permission survives updates:

| Secret | Value |
|---|---|
| `HALO_SIGNING_CERT` | The exported `.p12` certificate, base64-encoded |
| `HALO_SIGNING_CERT_PASSWORD` | The password chosen when exporting it |

Without the secrets, builds are ad-hoc signed and Accessibility must be granted again after each update. This doesn't remove the "Open Anyway" step; that needs a paid Developer ID and notarization (#24).

### Tests

```bash
swift test
```

Unit tests live in `Tests/HaloTests` and cover query parsing, fuzzy matching, keyword routing, full-text search, file search patterns, URL detection, command scoring, the calculator, currency, time and date conversions, panel shortcuts, themes, menu bar status and settings backups.

### With Xcode (optional)

```bash
brew install xcodegen && xcodegen generate && open Halo.xcodeproj
```

## Usage

| Action | Default |
|---|---|
| Open Halo | ⌥Space |
| Clipboard history | ⌥⌘C |
| Run selected result | ↩ |
| Alternate action (Reveal in Finder, paste as plain text) | ⌘↩ |
| Run result N | ⌘1 … ⌘9 |
| Autocomplete | Tab |
| Copy the selected result without pasting | ⌘C (if text is selected in the search field, copies that instead) |
| Pin or unpin clipboard item | ⌘P (in clipboard results) |
| Delete clipboard item | ⌘⌫ (in clipboard results) |
| Open Settings | ⌘, |
| Cancel a confirmation, clear the query, or close | Esc |

The selected row shows what ↩ will do. Hold ⌘ to see its alternate action.

### Query examples

| Type | Result |
|---|---|
| `saf`, `vsc` | Apps, matched by fuzzy match, initials and learned picks |
| `g swift actors`, `yt lofi`, `gh xcodegen` | Web search by keyword |
| `apple.com` | Open the URL |
| `bright 60`, `vol 30` | Set an exact level |
| `brightness`, `volume`, `mute`, `dark`, `wifi off`, `awake` | System toggles |
| `shut`, `restart`, `log out` | Power commands (press ↩ twice to confirm) |
| `lock`, `sleep` | Lock the screen or sleep right away |
| `default browser`, `default browser fire` | Change the default browser |
| `displays`, `sound`, `battery` | Open a System Settings pane |
| `clip invoice`, `clip git main` | Search clipboard history from the main bar (every word must match) |
| `f report`, `find budget` | Search file names in your chosen folders (via Spotlight) |
| `out`, `out air` | Switch audio output (speakers, AirPods, displays, AirPlay) |
| `23*4.5`, `(1200/3)^2`, `200*15%` | Calculator |
| `5 km in mi`, `72 f to c`, `2 gb in mb` | Convert length, weight, data, volume, time and temperature |
| `12usd to inr`, `12$ to inr`, `100 euro to inr` | Convert currencies |
| `12usd`, `€30` | Convert into your base currency (Settings › Search) |
| `5pm utc to ist`, `3pm ist in pst` | Convert between time zones |
| `5pm utc`, `5pm to utc` | Convert to or from your base time zone (Settings › General) |
| `time in tokyo`, `london time` | Current time somewhere else |
| `days until dec 25`, `weeks until christmas`, `days since jan 1` | Count days or weeks |
| `30 days from now`, `in 2 weeks`, `3 days ago` | Find a date |

For calculator, conversion, time and date answers, ↩ copies the result and ⌘↩ pastes it. Time zones accept abbreviations (`est`), cities and countries, full names (`America/Los_Angeles`) and offsets (`utc+5:30`).

Keywords followed by a space (`clip`, `f`/`find`, `out`, and web search keywords such as `g`) show only that feature's results. Without the space, they search everything as usual, so `f` alone still finds apps. Every built-in keyword can be changed in **Settings › Keywords**.

Audio output lists devices macOS currently sees, so Bluetooth headphones must already be connected. It changes the main output; the alert-sound output stays as set in System Settings. Typing something like `speakers` or `headphones` also offers **Switch Audio Output…**.

Clipboard search covers the full text of each item, and ignores accents and capitals. For multi-line items, the result shows the line that matched. Pinned items stay at the top, and are kept when you clear the history or reach the item limit.

### Menu bar icon

The Halo ring in the menu bar shows what the app is doing:

| Icon | Meaning |
|---|---|
| Hollow ring | Idle |
| Ring with a solid centre | Keep Awake is on, so the display won't sleep |
| Ring with a soft glow | The Halo panel is open |
| Ring with a **!** badge | A hotkey couldn't be registered. Open the menu for a shortcut to Settings |

The menu also opens Halo or clipboard history, and turns **Keep Awake** on or off. Keep Awake ends when you quit Halo.

## Settings

Open **Settings…** from the menu bar icon (or press ⌘, while Halo or its menu is open).

| Tab | What's there |
|---|---|
| General | Hotkeys, Launch at login, base time zone (your Mac's by default), and **Backup**: Export Settings… / Import Settings… to move settings between Macs (clipboard history is never exported) |
| Appearance | Two themes: Spotlight (rounded, translucent) and Mono (square, flat, pure black/white, JetBrains Mono). Living placeholder lines (word of the day, movie quotes, jokes, quotes, tips, greetings), optional city/postal-code morning weather (Open-Meteo, no location permissions), and panel open/close animations |
| Web Search | Add, edit or disable keyword searches and choose fallbacks. To add one, paste the link of any search results page from that site and pick a keyword. Halo blocks keywords that are already in use. Each site's icon appears automatically |
| Search | Turn file search on or off, choose which folders it covers (Desktop, Documents and Downloads by default), and pick the base currency (Automatic follows your Mac's region) |
| Keywords | Change the trigger keywords for clipboard, file search, audio output and other built-in features. Halo blocks keywords already used by another feature |
| Clipboard | History on/off, how many items to keep, apps to ignore, Clear History |
| Snippets | Save text you type often, such as an address, with a name and a shortcut like `!ad`. Type the shortcut in any app and Halo fills in the text, or type it (or `snip <name>`) in Halo and press ↩. Shortcuts need to start with a symbol to work in other apps, and can't contain `--`, `...` or `->`. Included in settings backups |
| Permissions | Accessibility status, plus shortcuts to Automation settings |

If a hotkey you pick is already used by macOS (for example ⌘Space while Spotlight still has it) or by another app, Halo keeps your previous hotkey and shows the reason in red.

## Permissions

| Permission | Why |
|---|---|
| Accessibility | Pasting from clipboard history, filling in snippets as you type, media keys, reading selected text |
| Automation (System Events, Finder) | Shut Down, Restart, Log Out, Dark Mode, Empty Trash, Eject. macOS asks the first time you run one |
| Files and Folders | File search in Desktop, Documents and Downloads. If access is denied, Halo shows a notice with a shortcut to the right setting |

## Where data lives

- **Settings:** the `com.sunbhattacharjee.halo` preferences domain.
- **Snippets, clipboard history, images, learned rankings and cached exchange rates:** `~/Library/Application Support/Halo/`.
- **Site icons** for web searches are downloaded once and kept in the same folder. Halo asks the site itself first, then DuckDuckGo's icon service, which receives only the site's domain. Your searches are never sent for this, and local or private addresses keep the globe.
- **Exchange rates** come from ExchangeRate-API (Frankfurter as fallback), refresh at most every 12 hours when you convert, and keep working offline from the last download.

## Architecture

```
Halo/
  App/            Composition root (AppEnvironment), menu bar, app delegate
  Core/           Query, ResultItem, provider protocols, KeywordRouter, FuzzyMatcher, TextIndex, QueryEngine, UsageStore, storage helpers
  UI/             Nonactivating NSPanel, SwiftUI views, view model, icon cache
  Hotkeys/        Carbon global hotkeys
  Providers/      One folder per feature; each implements ResultProvider or AsyncResultProvider
  SystemControl/  Brightness, volume, power, Wi-Fi, appearance, Finder, default browser, settings panes
  Settings/       Preferences and the Settings window
  Permissions/    Accessibility, Automation and Files and Folders helpers
Tests/HaloTests/  Unit tests for the pure logic
```

To add a feature, write a provider and register it in `AppEnvironment`. To give it a keyword like `clip`, add a case to `KeywordFeature` with its default keywords and return `keywords(for:)` from the provider's `routedKeywords`. Routing, Settings › Keywords, conflict checks and backups pick it up automatically.

How it stays fast:

- **Synchronous providers** (apps, system commands, web, clipboard, calculator, currency, time) run on the main thread and match against pre-folded byte arrays, which takes microseconds per keystroke.
- **Async providers** (file search) run in the background, can be cancelled, and merge in when they finish. They never block typing. File search waits 80 ms after you stop typing, asks Spotlight for exact name matches first, and only then falls back to scattered-letter matches.
- **System status** (Wi-Fi, volume, brightness and so on) is read in the background when the panel opens, never while you type.
- **Clipboard full-text search** is prepared on a background queue when items are loaded or copied.
- **The panel is created once and prewarmed at launch.** Showing it is only `orderFront`, with no window animations.
- **App icons are preloaded** in the background, and image thumbnails go through ImageIO.
- **Ranking:** fuzzy score, plus frequency and recency, plus learned query-to-result picks.

## Features behind flags

The foundation is in place but switched off:

```bash
defaults write com.sunbhattacharjee.halo feature.contextSearch -bool YES
```

- **Context search:** a hotkey (⌃⌥Space) reads the selected text through Accessibility and opens Halo pre-filled with it.

## Notes

- **Roadmap and bugs:** tracked as [GitHub issues](https://github.com/SunBhattacharjee/halo-launcher/issues), labelled by priority.
- **Upgrading from 0.1.0:** the app ID changed to `com.sunbhattacharjee.halo`. Settings migrate automatically, but grant Accessibility again, and if you used Launch at login, remove the old Halo entry under System Settings › General › Login Items before turning it back on in Halo.

- The app is not sandboxed, because Accessibility, Apple Events and private frameworks require that. Distribute it with Developer ID signing and notarization, not through the App Store.
- Brightness on built-in displays uses the private DisplayServices framework, with media keys as the fallback. External monitors (DDC) are not supported yet.
