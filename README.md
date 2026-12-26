# Halo

A native macOS launcher in the spirit of Alfred and Spotlight. It is built to be instant: apps, commands and clipboard history are matched in memory on every keystroke, and file search uses your Mac's existing Spotlight index. Halo keeps no index of its own.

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

Unit tests live in `Tests/HaloTests` and cover query parsing, fuzzy matching, keyword routing, full-text search, file search patterns, URL detection, command scoring and settings backups.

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
| Delete clipboard item | ⌘⌫ (in clipboard results) |
| Clear the query, or close | Esc |

### Query examples

| Type | Result |
|---|---|
| `saf`, `vsc` | Apps, matched by fuzzy match, initials and learned picks |
| `g swift actors`, `yt lofi`, `gh xcodegen` | Web search by keyword |
| `apple.com` | Open the URL |
| `bright 60`, `vol 30` | Set an exact level |
| `brightness`, `volume`, `mute`, `dark`, `wifi off`, `awake` | System toggles |
| `shut`, `restart`, `log out`, `lock`, `sleep` | Power commands (press ↩ twice to confirm) |
| `default browser`, `default browser fire` | Change the default browser |
| `displays`, `sound`, `battery` | Open a System Settings pane |
| `clip invoice` | Search clipboard history from the main bar |
| `f report`, `find budget` | Search file names in your chosen folders (via Spotlight) |
| `out`, `out air` | Switch audio output (speakers, AirPods, displays, AirPlay) |
| `12usd to inr`, `12$ to inr`, `100 euro to inr` | Convert currencies (↩ copies, ⌘↩ pastes) |
| `12usd`, `€30` | Convert into your base currency (Settings › Search) |

Keywords followed by a space (`clip`, `f`/`find`, `out`, and web search keywords such as `g`) show only that feature's results. Without the space, they search everything as usual, so `f` alone still finds apps. Every built-in keyword can be changed in **Settings › Keywords**.

Audio output lists devices macOS currently sees, so Bluetooth headphones must already be connected. It changes the main output; the alert-sound output stays as set in System Settings. Typing something like `speakers` or `headphones` also offers **Switch Audio Output…**.

Clipboard search covers the full text of each item, and ignores accents and capitals.

## Settings

Open **Settings…** from the menu bar icon (or ⌘, while its menu is open).

| Tab | What's there |
|---|---|
| General | Hotkeys, Launch at login, and **Backup**: Export Settings… / Import Settings… to move settings between Macs (clipboard history is never exported) |
| Appearance | Two themes: Spotlight (rounded, translucent) and Mono (square, flat, pure black/white, JetBrains Mono). Living placeholder lines (word of the day, movie quotes, jokes, quotes, tips, greetings), optional city/postal-code morning weather (Open-Meteo, no location permissions), and panel open/close animations |
| Web Search | Add, edit or disable keyword searches and choose fallbacks. To add one, paste the link of any search results page from that site and pick a keyword. Halo blocks keywords that are already in use |
| Search | Turn file search on or off, choose which folders it covers (Desktop, Documents and Downloads by default), and pick the base currency (Automatic follows your Mac's region) |
| Keywords | Change the trigger keywords for clipboard, file search, audio output and other built-in features. Halo blocks keywords already used by another feature |
| Clipboard | History on/off, how many items to keep, apps to ignore, Clear History |
| Permissions | Accessibility status, plus shortcuts to Automation settings |

If a hotkey you pick is already used by macOS (for example ⌘Space while Spotlight still has it) or by another app, Halo keeps your previous hotkey and shows the reason in red.

## Permissions

| Permission | Why |
|---|---|
| Accessibility | Pasting from clipboard history, media keys, reading selected text |
| Automation (System Events, Finder) | Shut Down, Restart, Log Out, Dark Mode, Empty Trash, Eject. macOS asks the first time you run one |
| Files and Folders | File search in Desktop, Documents and Downloads. If access is denied, Halo shows a notice with a shortcut to the right setting |

## Where data lives

- **Settings:** the `com.sunbhattacharjee.halo` preferences domain.
- **Clipboard history, images, learned rankings and cached exchange rates:** `~/Library/Application Support/Halo/`.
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

- **Synchronous providers** (apps, system commands, web, clipboard) run on the main thread and match against pre-folded byte arrays, which takes microseconds per keystroke.
- **Async providers** (file search) run in the background, can be cancelled, and merge in when they finish. They never block typing. File search waits 80 ms after you stop typing, asks Spotlight for exact name matches first, and only then falls back to scattered-letter matches.
- **Clipboard full-text search** is prepared on a background queue when items are loaded or copied.
- **The panel is created once and prewarmed at launch.** Showing it is only `orderFront`, with no window animations.
- **App icons are preloaded** in the background, and image thumbnails go through ImageIO.
- **Ranking:** fuzzy score, plus frequency and recency, plus learned query-to-result picks.

## Features behind flags

The foundations are in place but switched off:

```bash
defaults write com.sunbhattacharjee.halo feature.snippets -bool YES
```

```bash
defaults write com.sunbhattacharjee.halo feature.contextSearch -bool YES
```

- **Snippets:** store, provider and a `TextExpander` protocol. Search with `snip <name>`. There is no editor UI or keystroke expansion yet.
- **Context search:** a hotkey (⌃⌥Space) reads the selected text through Accessibility and opens Halo pre-filled with it.

## Notes

- **Roadmap and bugs:** tracked as [GitHub issues](https://github.com/SunBhattacharjee/halo-launcher/issues), labelled by priority.
- **Upgrading from 0.1.0:** the app ID changed to `com.sunbhattacharjee.halo`. Settings migrate automatically, but grant Accessibility again, and if you used Launch at login, remove the old Halo entry under System Settings › General › Login Items before turning it back on in Halo.

- The app is not sandboxed, because Accessibility, Apple Events and private frameworks require that. Distribute it with Developer ID signing and notarization, not through the App Store.
- Brightness on built-in displays uses the private DisplayServices framework, with media keys as the fallback. External monitors (DDC) are not supported yet.
