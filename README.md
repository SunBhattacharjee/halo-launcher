# Halo

A native macOS launcher in the spirit of Alfred and Spotlight. It is built to be instant: everything typed is matched in memory on every keystroke, with no indexing service in between.

## Build

### Without Xcode (GitHub Actions)

Every push builds `Halo.dmg` on a GitHub macOS runner. Download it from the run's **Halo-dmg** artifact under the **Actions** tab, or from **Releases** for tagged versions (`git tag v0.1.0 && git push origin v0.1.0` publishes one).

Open the DMG and drag Halo into Applications. Builds are not notarized, so the first launch is blocked: open **System Settings › Privacy & Security** and click **Open Anyway**, or run:

```bash
xattr -dr com.apple.quarantine /Applications/Halo.app
```

### Locally with Command Line Tools only

```bash
xcode-select --install
```

```bash
./scripts/make-dmg.sh && open build/Halo.dmg
```

Builds are ad-hoc signed, so macOS asks for Accessibility again after each new build. To keep the permission across builds, create a self-signed code-signing certificate in Keychain Access and pass its name as `SIGN_IDENTITY="Halo Dev" ./scripts/build-app.sh`.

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
| Delete clipboard item | ⌘⌫ |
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

Keywords followed by a space (`clip`, `snip`, `f`/`find`, and web search keywords such as `g`) show only that feature's results. Without the space, they search everything as usual.

## Architecture

```
Halo/
  App/            Composition root (AppEnvironment), menu bar, app delegate
  Core/           Query, ResultItem, providers protocol, FuzzyMatcher, QueryEngine, UsageStore, storage helpers
  UI/             Nonactivating NSPanel, SwiftUI views, view model, icon cache
  Hotkeys/        Carbon global hotkeys
  Providers/      One folder per feature; each implements ResultProvider or AsyncResultProvider
  SystemControl/  Brightness, volume, power, Wi-Fi, appearance, Finder, default browser, settings panes
  Settings/       Preferences and the Settings window
  Permissions/    Accessibility and Automation helpers
```

To add a feature, write a provider and register it in `AppEnvironment`.

How it stays fast:

- **Synchronous providers** (apps, system commands, web, clipboard) run on the main thread and match against pre-folded byte arrays, which takes microseconds per keystroke.
- **Async providers** (file search) run in the background, can be cancelled, and merge in when they finish. They never block typing.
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

- **Upgrading from 0.1.0:** the app ID changed to `com.sunbhattacharjee.halo`. Settings migrate automatically, but grant Accessibility again, and if you used Launch at login, remove the old Halo entry under System Settings › General › Login Items before turning it back on in Halo.

- The app is not sandboxed, because Accessibility, Apple Events and private frameworks require that. Distribute it with Developer ID signing and notarization, not through the App Store.
- Brightness on built-in displays uses the private DisplayServices framework, with media keys as the fallback. External monitors (DDC) are not supported yet.
