# AGENTS.md

Project guide and engineering guardrails for **Halo** — a native macOS launcher (Spotlight/Alfred alternative) built with Swift, AppKit, and SwiftUI.

## Project Identity & Constraints

- **Bundle ID:** `com.sunbhattacharjee.halo` (migrated from `com.example.halo` via `LegacyDefaultsMigration`)
- **Platform:** macOS 14.0+ (`Swift 5.9+`, `SWIFT_STRICT_CONCURRENCY: minimal` in `project.yml`)
- **Dependencies:** Zero third-party packages. Uses macOS system frameworks only: `Carbon`, `CoreWLAN`, `IOKit`, `CoreAudio`, `AudioToolbox`, `ServiceManagement` (plus `AppKit`, `SwiftUI`, `Combine`, `ApplicationServices`, `ImageIO`).
- **Distribution:** Non-sandboxed menu-bar app (`LSUIElement = true`) distributed as `Halo.dmg`. It cannot be sandboxed because Accessibility, Apple Events, and private frameworks (`DisplayServices`, `login.framework`) require unsandboxed execution.
- **Data locations:**
  - Settings: `UserDefaults` domain `com.sunbhattacharjee.halo`
  - Persistent data: `~/Library/Application Support/Halo/` (`usage.json`, `clipboard.json`, `snippets.json`, `exchange-rates.json`, `ClipboardImages/`, `SiteIcons/`)

## Build, Test, Packaging & CI/CD

### Commands

```bash
# Run all unit tests (10 suites in Tests/HaloTests/)
swift test

# Build release Halo.app (ad-hoc signed by default; pass SIGN_IDENTITY="Halo Dev" to preserve Accessibility permission locally)
./scripts/build-app.sh

# Package build/Halo.app into build/Halo.dmg
./scripts/make-dmg.sh

# Always rebuild the app before making a DMG if build/Halo.app already exists:
./scripts/build-app.sh && ./scripts/make-dmg.sh

# Optional: generate Xcode project
xcodegen generate
```

### Critical Build & Release Gotchas

1. **`scripts/make-dmg.sh` skips rebuilding an existing `build/Halo.app`** (`[ -d "$APP" ] || ./scripts/build-app.sh`). Always run `./scripts/build-app.sh` before `./scripts/make-dmg.sh` when testing new code.
2. **Two manifest/config files exist — keep them in sync:**
   - **SPM / CI / DMG path:** `Package.swift`, `Support/Info.plist`, `Support/Halo.entitlements`, `Support/AppIcon.png` (used by `scripts/build-app.sh` and GitHub Actions).
   - **XcodeGen path:** `project.yml` (generates `Halo.xcodeproj` and `Halo/Resources/*`, which `Package.swift` explicitly excludes via `exclude: ["Resources"]`).
   - Whenever you bump the version (`CFBundleShortVersionString` / `CFBundleVersion`) or add a linked macOS framework, update **both** `Support/Info.plist` + `Package.swift` **and** `project.yml`.
3. **GitHub Actions (`.github/workflows/build.yml`):**
   - Runs on `macos-15` (`macos-15-arm64`, macOS `15.8.2`, **Apple Swift `6.1.2`**) for all branch pushes, `v*` tags, pull requests, and `workflow_dispatch`.
   - Steps: `swift --version` → `swift test` → `./scripts/build-app.sh` → `./scripts/make-dmg.sh` → upload `build/Halo.dmg` artifact (`Halo-dmg`, 14-day retention).
   - On `refs/tags/v*`, automatically creates or updates (`--clobber`) the GitHub Release and attaches `build/Halo.dmg`.
   - All new code must compile cleanly on **Swift 6.1.2 / macOS 15 SDK** (targeting macOS 14.0+); explicitly `import Combine` in files referencing `Timer.publish` or Combine publishers.
   - Never break `swift test` or `./scripts/build-app.sh` on macOS Command Line Tools without Xcode installed.
4. **Local Command Line Tools (without Xcode.app):**
   - `XCTest.framework` ships with Xcode, not Command Line Tools, so running `swift test` locally requires Xcode (otherwise unit tests run on GitHub Actions `macos-15`).
   - On Command Line Tools with `MacOSX27.2.sdk` as the default `MacOSX.sdk`, compiling SwiftUI `@State` fails because `SwiftUIMacros` is not bundled in CLT. Building locally with `SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk` compiles `Halo` cleanly; do **not** hardcode `SDKROOT` into `scripts/build-app.sh` since CI runs on `macos-15`.

## Architecture Map

```text
Halo/
├── App/            HaloApp (@main), AppDelegate, AppEnvironment (composition root), MenuBarContent
├── Core/           Query, SearchMode, SearchKey, FuzzyMatcher, TextIndex, ResultItem,
│                   ResultProvider / AsyncResultProvider, KeywordRouter / KeywordFeature / KeywordSettings,
│                   QueryEngine, UsageStore, Storage (AppPaths, JSONFile, Debouncer), FeatureFlags
├── UI/             SearchPanel (non-activating NSPanel), PanelChrome, Layout, PanelController,
│                   SearchView, SearchViewModel, SearchField, ResultRow, PanelShortcut (⌘ key map), PanelNotice / NoticeRelay, IconCache
│   └── Theme/      PanelTheme (Spotlight / Mono), ThemeStyle (per-theme tokens via \.themeStyle), BundledFonts / MonoFont
├── Hotkeys/        Hotkey, HotkeyManager (Carbon RegisterEventHotKey), HotkeyStatus
├── Providers/
│   ├── Apps/       AppIndex (directory scan + SpotlightAppQuery live updates), AppsProvider, AppLauncher
│   ├── Audio/      AudioOutputProvider (CoreAudio output switcher, 2s cache, `out ` keyword + entry item)
│   ├── Clipboard/  ClipboardItem, ClipboardStore (TextIndex + PNG files), ClipboardMonitor (0.5s poll),
│   │               ClipboardPaster (lazy TIFF promise + CGEvent ⌘V), ClipboardProvider
│   ├── Currency/   CurrencyCatalog, CurrencyParser, ExchangeRates (model, decoders, format), ExchangeRateService
│   │               (open.er-api + Frankfurter fallback, 12h cache on disk), CurrencyProvider (`12usd to inr`, bare `12usd` → base)
│   ├── Context/    SelectedTextReader (AXUIElement selected text, behind `feature.contextSearch`)
│   ├── Files/      FileSearchProvider (AsyncResultProvider), SpotlightFileSearch (80ms debounce, 2-pass NSMetadataQuery)
│   ├── Snippets/   Snippet, SnippetStore, SnippetsProvider, ShortcutDetector (pure matching), SnippetExpander (global key monitor, only while Accessibility is granted and a usable shortcut exists), SnippetInserter (tagged ⌫ × n and ⌘V, clipboard restore once the snippet was read), SecureInput (secure input and secure text field checks)
│   ├── System/     SystemCommand, SystemCommandCatalog, SystemCommandsProvider (`bright`/`vol`, `default browser`)
│   └── Web/        WebSearchEngine, WebSearchTemplate (pasted link → `{query}` template), WebSearchDraft (add/edit validation),
│                   URLDetector, WebSearchProvider (keywords, URLs, fallbacks),
│                   SiteIconStore (icons kept in SiteIcons/, fetched once per site), SiteIconLoader (site first, then DuckDuckGo;
│                   private hosts are never contacted), SiteIconSource (link parsing), SiteIconRenderer (tiles)
├── SystemControl/  AudioDevices, Volume, Brightness, Power & KeepAwake, DesktopControls (Appearance, WiFi,
│                   FinderControl, RunningApps, DefaultBrowser, SettingsPane), InputEvents, Scripting,
│                   SystemStatus (command subtitles cached off-main on panel show / after a command)
├── Settings/       Preferences, SettingsBackup / SettingsBackupService, LegacyDefaultsMigration,
│                   LaunchAtLogin (SMAppService), SettingsWindowPresenter, SettingsView, SnippetsSettingsView,
│                   WebSearchSettingsView
└── Permissions/    Permissions (Accessibility checks/prompts, System Settings deep links)

Tests/HaloTests/    Pure-logic XCTest suites (@testable import Halo)
Support/            Info.plist, Halo.entitlements, AppIcon.png, Fonts/ (JetBrains Mono + OFL.txt) (used by build-app.sh)
scripts/            build-app.sh, make-dmg.sh, make-icon.sh
Design/icon/        Icon concepts (SVG/PNG)
```

## How Core Subsystems Work

### Query Pipeline (`QueryEngine` + `SearchViewModel`)
- `Query(_:mode:)` strips leading spaces, computes `text`, `folded` (`[UInt8]` case/diacritic-folded), `keyword`, `remainder`, and `hasKeywordSeparator` (whether a space followed the first token).
- `KeywordRouter.routes(_:to:)` only activates in `SearchMode.all` when either:
  - `hasKeywordSeparator` is true and `keyword ∈ routedKeywords`, or
  - `remainder` is empty and `keyword ∈ standaloneKeywords`.
- If any enabled provider matches via `KeywordRouter`, **only** routed providers run for that query; otherwise all enabled providers run.
- Synchronous `ResultProvider`s run immediately on the main thread; `AsyncResultProvider`s (currently `FileSearchProvider`) run asynchronously with a `CancellationFlag` and merge results into the ranked list when they finish.
- `QueryEngine.rank` deduplicates by `ResultItem.id` (keeping highest score), adds `UsageStore.boost` when `item.learnsFromUsage == true`, sorts by `(score desc, category.rawValue asc, title localizedStandardCompare asc)`, and caps at 40 results.
- `SearchViewModel.activate` handles double-↩ confirmation (`requiresConfirmation`), `completesQuery`, `tryPerform` (dismiss on `true`, refresh on `false`), and `dismissCheck` / `dismissesPanel`.

### Matching & Scoring Bands
Keep new providers consistent with the existing score ranges so results rank predictably:
- **Routed keyword items:** Clipboard (`3000 - index`, `+1000` if pinned), Audio outputs (`3000 - index`), Web keyword searches (`2000` with term, `1500` empty), File search (`fuzzy + 1000`), Snippets (`fuzzy + 1000`; an exact shortcut typed without `snip` scores `900`, below an exact app name).
- **Dynamic level commands (`bright 60`, `vol 30`):** `2000`.
- **Explicit URLs (`https://...`, `www....`):** `1200`.
- **Default browser commands:** `800 + match * 0.1`.
- **Apps:** `FuzzyMatcher.score + 20` (exact `1000`, prefix `850–900`, initials `≤850`, word-start `700–760`, substring `500–600`, subsequence `1–499`).
- **System commands:** `FuzzyMatcher.score` (keywords use `.keyword` policy which rejects scattered letters, `-10`; disruptive/confirmed commands halve scores `< 600`).
- **Bare domain URLs (`apple.com`):** `150` (common file extensions like `.js`, `.md`, `.swift` are excluded).
- **Web fallbacks:** `1 - order * 0.01`.
- **Usage boost:** up to `+150` frequency + `+40` recency + `+400` exact learned query-prefix pick.

### Adding a New Feature / Provider
1. Implement `ResultProvider` (fast, in-memory) or `AsyncResultProvider` (I/O, Spotlight, network, etc.) in `Halo/Providers/<Feature>/`.
2. Register the provider in `AppEnvironment.init()`.
3. If it has a trigger keyword (e.g. `clip`, `f`, `out`):
   - Add a case to `KeywordFeature` in `Halo/Core/KeywordRouter.swift` with `displayName`, `defaultRouted`, and `isAvailable`.
   - Pass `keywords: preferences` (`KeywordSource`) into the provider and return `Set(keywordSource.keywords(for: .yourFeature))` from `routedKeywords` (keep `usesCustomKeywords = false`).
   - Routing, **Settings › Keywords**, Web Search conflict warnings, and backup sanitization will work automatically.
4. If experimental or gated, add a case to `Feature` in `Halo/Core/FeatureFlags.swift` (defaults to `false` until ready, toggled via `defaults write com.sunbhattacharjee.halo feature.<name> -bool YES`).

## Engineering Guardrails (Do Not Break These)

### 1. Keep Keystrokes Instant
- Never perform disk I/O, `Process` execution, AppleScript, or synchronous Spotlight/network calls inside `ResultProvider.results(for:)`. System state shown in results (Wi-Fi, brightness, volume, default browser…) is read from `SystemStatusCache`, never live.
- `AsyncResultProvider.search` must always call `completion` (with `[]` when there's nothing to do); each call replaces that provider's previous results. When only async providers are active, `QueryEngine` holds the current rows until the first delivery.
- Pre-compute `SearchKey`s for indexed items and use `TextIndex` (prepared on a background queue) for large text bodies.
- Async providers must honor `CancellationFlag` and debounce appropriately.

### 2. Preserve Panel Focus, Motion & Layout Math
- `SearchPanel` must remain `.nonactivatingPanel` with `canBecomeKey = true`, `canBecomeMain = false`, and `animationBehavior = .none` (custom Core Animation is driven by `PanelAnimator`). Stealing app activation breaks pasting (`⌘V`) into the previously active app.
- **0 ms input delay & paste-safe dismiss:** `PanelController.show` must call `makeKeyAndOrderFront` and `fieldBridge.focus()` synchronously before `PanelAnimator.animateIn`. Running a result (`DismissReason.performedAction`) must call `hide(animated: false)` immediately so `ClipboardPaster`'s 60 ms `⌘V` never lands in Halo's search field; only `.cancelled` / toggle / resign-key animate out.
- **Placeholder snappiness & sourcing:** `PlaceholderOverlay` must disappear via `.transition(.identity)` on the first keystroke with no timers ticking while open. All entries in `PlaceholderLibrary` must be human-sourced (credited in `CREDITS.md`) and ≤ 12 words (enforced by `PlaceholderLibraryTests`). `WeatherService` must never block `show()`, only fetches in the morning (5 am–12 pm) at most once every 3 hours, and requires no location permissions.
- **Themes:** every visual token in the panel (radii, colors, fonts) comes from `ThemeStyle` via `@Environment(\.themeStyle)`; don't hardcode new ones in views. Both themes share `Layout` heights. Mono fonts are bundled in `Support/Fonts` (copied by `build-app.sh`, registered at runtime by `BundledFonts`) and fall back only to `NSFont.monospacedSystemFont`. Set `HALO_SNAPSHOT_DIR` when running `swift test` to render theme PNGs (CI uploads them as `Halo-theme-snapshots`).
- `Layout.panelHeight(rows:hasNotice:)` in `Halo/UI/Layout.swift` must match the exact heights, dividers (`1pt`), and paddings rendered in `Halo/UI/SearchView.swift`. If you add or resize chrome in `SearchView`, update `Layout.panelHeight` in the same change.
- `SettingsWindowPresenter` intentionally toggles `NSApp.setActivationPolicy(.regular)` while Settings is open and restores `.accessory` on close so the Settings window can come to the front cleanly without leaving a permanent Dock icon.

### 3. Protect User Safety & Privacy
- Destructive commands (Shut Down, Restart, Log Out, Empty Trash, Quit All Apps, Clear Clipboard History) must keep `confirm: true` (double-↩ confirmation).
- Disruptive commands (e.g., Turn Wi-Fi Off, Quit Halo) should set `disruptive: true` so weak fuzzy matches rank low.
- Never remove `ClipboardMonitor.blockedTypes` (`ConcealedType`, `TransientType`, `AutoGeneratedType`, `com.agilebits.onepassword`) or `Preferences.defaultIgnoredApps`.
- Never include clipboard history or clipboard images in `SettingsBackup`.
- `SnippetExpander` must never log, store or send typed characters, and must reset its buffer when `SecureInput.isActive` is true, and must not expand when the focused field is a secure text field or the app times out when asked. It must check `KeyboardEvents.pressCount` right before sending backspaces, so a key press or click meanwhile cancels the expansion.
- Always call `monitor.syncChangeCount()` whenever Halo itself writes to `NSPasteboard.general` so Halo doesn't re-capture its own paste.

### 4. Preserve Backwards Compatibility for Settings & Backups
- Any new property added to `PreferencesSnapshot` (`Halo/Settings/SettingsBackup.swift`) **must be Optional (`?`)** and handled gracefully in `Preferences.apply(_:)` so backups exported by older versions of Halo still decode cleanly.
- Bump `SettingsBackup.currentVersion` only for truly incompatible format changes.
- Keep `LegacyDefaultsMigration` intact for users upgrading from `0.1.0`.
- Keep `AppEnvironment.stop()` flushing `usage`, `clipboardStore`, `snippetStore` and calling `paster.resolvePromisedData()`.

### 5. Hotkeys & Permissions
- `HotkeyManager` uses Carbon `RegisterEventHotKey` with signature `0x48414C4F` (`HALO`) and checks `CopySymbolicHotKeys` before registering so system shortcuts (like Spotlight `⌘Space`) produce clear errors and revert/fallback cleanly. Don't drop the single-input-source carve-out for `⌃Space` / `⌃⌥Space`.
- Features requiring Accessibility or Folder access should degrade gracefully (e.g., copy instead of auto-paste) and surface actionable `PanelNotice` banners via `NoticeRelay`.

### 6. Code Style & Testing Expectations
- Keep files small, focused, and idiomatic Swift without over-abstraction.
- Separate pure matching, parsing, ranking, validation, and serialization logic into testable `static` functions or value types so they can be verified in `Tests/HaloTests` without launching UI or touching system state.
- Add or update unit tests in `Tests/HaloTests/` for any change to parsing, matching, routing, ranking, validation, or serialization.
- Before considering any task complete:
  1. Run `swift test` and ensure all tests pass.
  2. If build scripts, entitlements, plist, frameworks, or packaging were touched, also run `./scripts/build-app.sh && ./scripts/make-dmg.sh`.
