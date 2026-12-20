# My Top Feed: Project Plan

This file is the working roadmap. Check items off as they land.

## Goals

1. Show the day's most important information at a glance: markets, nearby disasters, cyber/tech, AI and world news.
2. Run natively on **macOS** (menu bar app + desktop widget) and **iOS** (app only, no widgets) from one codebase.
3. Be ready for the **App Store**, so anyone can use it with their own location and, optionally, their own Claude API key.

## Decisions so far

| Topic | Decision |
|---|---|
| Platform | Native SwiftUI multiplatform app (macOS + iOS), with a WidgetKit desktop widget on macOS only |
| Backend | None. The app fetches public feeds directly |
| Location | CoreLocation ("When In Use"), with a manual city/ZIP fallback if the user declines |
| Notifications | Local notifications. Defaults: M4.5+ within ~300 mi, M6.5+ anywhere, NWS Severe/Extreme warnings |
| AI briefing | Claude API using the user's own key, stored in the Keychain. No key means no briefing section. Default model Claude Opus 5.5 (user can pick Sonnet 5.5 or Haiku 5.5) |
| Deduplication | Required. The same event from several outlets shows once |
| Min OS | macOS 15 / iOS 18 |

## Architecture

```
MyFeed (Xcode project)
├── Shared/              ← SwiftUI views used on both platforms
├── macOS/               ← MenuBarExtra app, settings window
├── iOS/                 ← Tab-based app
├── Widgets/             ← WidgetKit desktop widget (macOS only)
├── Design/              ← app icon source (make-icon.swift) and exported PNGs
└── Packages/FeedKit/    ← Local Swift package: models, fetchers, dedupe, AI, cache (unit-tested)
```

- **FeedKit** holds all non-UI logic so the app, widgets and tests share it.
- **Providers** sit behind protocols (`MarketProvider`, `NewsSource`, `AlertSource`), so a data source can be swapped without touching the UI. This matters for App Store licensing; see Risks.
- **Shared cache:** the app writes the latest snapshot to disk (on the Mac, an App Group container the widget reads from).
- **Refresh:** the app refreshes every 5–15 minutes while open. In the background it uses `BGAppRefreshTask` on iOS and a timer on macOS, since the menu bar app keeps running.

## Data sources (verified reachable 2026-12-18)

| Section | Source | Endpoint type | Key? |
|---|---|---|---|
| Markets | Yahoo Finance chart API (`^GSPC`, `^IXIC`, `GC=F`, `SI=F`) | JSON (unofficial) | No |
| Earthquakes | USGS GeoJSON feeds | JSON | No |
| Severe weather (US) | National Weather Service `api.weather.gov/alerts/active?point=` | GeoJSON | No (needs User-Agent) |
| Global disasters | GDACS | RSS | No |
| Cyber | BleepingComputer, The Hacker News, CISA KEV | RSS / JSON | No |
| Cyber | Cybernews (via Google News RSS search, since its own feed blocks bots) | RSS | No |
| AI | TechCrunch AI, The Verge AI, MIT Technology Review AI | RSS / Atom | No |
| Tech products | The Verge, Ars Technica | RSS | No |
| World | BBC World | RSS | No |
| World | Reuters, AP (via Google News RSS search; neither has a public RSS) — your own builds only. App Store builds use The Guardian and Al Jazeera | RSS | No |
| World | NPR | RSS | No |
| Briefing | Claude Messages API, `claude-opus-5-5` by default; structured JSON output, effort `medium`, server-side refusal fallback | HTTPS | User's key |

## Deduplication approach

1. Drop exact URL duplicates (tracking params, `www.` and fragments ignored).
2. Normalize headlines: strip " - Publisher" suffixes, fold case and accents, remove stop words, light stemming, and split "SMA1000" into "sma" + "1000".
3. Weight each word by how rare it is in the current batch, so names like "SonicWall" or "Mangione" count far more than "breach" or "Trump".
4. Same story = at least 3 shared words and weighted similarity ≥ 0.30, published within 36 h, from **different** outlets.
5. Group matches into one **story**. Show the headline from the highest-priority source (Reuters > AP > BBC…), with "+N" for the other outlets.
6. Rank by coverage × freshness (more outlets = more important; decays over ~6 h). Show the top 15 per section.
7. *(Stage 5, optional with an API key)* Let Claude catch the near misses the heuristic leaves apart.

Tuning tool: `DEDUPE_DEBUG=1 swift test --filter Debug` prints every merge and near miss.

## Stages

### Stage 0: Project setup
- [x] README.md and Plan.md
- [x] `.gitignore` for Xcode/Swift
- [x] Xcode multiplatform project generated from `project.yml` (XcodeGen), one target for macOS + iOS, bundle ID `com.davidlinpro.MyFeed`
- [ ] App Group: moved to Stage 6 (needs your Apple Developer Team ID)
- [x] `FeedKit` local package with a test target (Swift Testing)
- [x] First build runs on Mac (menu bar) and the iOS Simulator

### Stage 1: Markets
- [x] `MarketProvider` protocol + Yahoo implementation (parallel fetch; one failing symbol doesn't blank the section)
- [x] Quote model: price, change, % change, intraday points
- [x] Market cards with a sparkline (Swift Charts); green/red coloring; dashed previous-close line
- [x] Handle market-closed and weekend states, loading/error/retry, auto-refresh every 5 min, pull to refresh (iOS), ⌘R (Mac)

### Stage 2: News + dedupe
- [x] RSS/Atom parser (XMLParser, no third-party dependency), tested against 13 real feeds
- [x] Source registry with categories: Tech & Cyber, AI, World (VentureBeat dropped: rate-limits)
- [x] Dedupe engine with unit tests that use real-world duplicate headlines (14/14 correct merges, 0 false merges on the 2026-12-18 fixtures)
- [x] Filter shopping/deal posts and headline-less aggregator items
- [x] News list UI; tap opens the article in the browser; "Source +N" for merged stories; show more/less

### Stage 3: Location + alerts + notifications
- [x] CoreLocation permission flow, with a manual city/ZIP fallback (geocoding); place saved between launches
- [x] USGS earthquakes filtered by distance and magnitude (nearby M3.0+ within 300 mi shown; M6.0+ worldwide)
- [x] NWS alerts for US locations; GDACS for global events (Orange/Red worldwide, any level nearby, no distant droughts)
- [x] Local notifications with thresholds; never notify twice for the same event; only events < 6 h old
- [x] App-wide refresh loops (Mac keeps checking with the panel closed); menu bar icon turns into ⚠️ for severe nearby alerts
- [x] iOS background refresh (`BGAppRefreshTask`, ~15 min, iOS decides timing)
- [x] Alerts UI section (nearby first, then global)

### Stage 4: Main app UI
- [x] macOS: `MenuBarExtra` panel with toolbar (date, status, refresh ⌘R, open in window, quit) + resizable "My Top Feed" window
- [x] iOS: scrolling dashboard with date/status header and pull to refresh; checked in light and dark mode
- [x] Loading, offline (NWPathMonitor banner) and error states; last-updated timestamp
- [x] Section order: Alerts → Markets → Tech & Cyber → AI → World (Briefing hidden until Stage 5)
- [x] Notifications show while the app is open; tapping one opens the USGS/NWS/GDACS page
- [ ] Mac panel and window not yet visually checked (needs Screen Recording permission for Claude, or your eyes)

### Stage 5: AI briefing
- [x] Settings field for the Claude API key, stored in the Keychain (iOS: gear → sheet; Mac: ••• → Settings…, ⌘,)
- [x] Model picker: Opus 5.5 (default), Sonnet 5.5, Haiku 5.5
- [x] Prompt that turns the deduped stories + market moves + alerts into a headline + 3–6 bullets (JSON schema output)
- [x] Cache the briefing (regenerate at most every ~2 h, only when the news digest changed, or on Regenerate); persisted across launches; stops retrying after a bad key / no credits until settings change
- [x] Hide the section entirely when there is no key
- [x] Verified end to end with a fake key (API returns 401 → "key was rejected" message)
- [ ] First real briefing with your key (request body verified by unit tests only)

### Stage 6: Widgets
- [x] Save the latest snapshot to disk (`FeedSnapshot`, App Group `snapshot.json`) and show it instantly at launch
- [x] Signing with Team ID 6D4Z65GR98 (stops macOS re-asking for location/Keychain after every rebuild)
- [x] Register this Mac in the developer account; provisioning profiles created automatically
- [x] App Group: `group.com.davidlinpro.MyFeed` on iOS, team-prefixed `6D4Z65GR98.com.davidlinpro.MyFeed` on macOS (the Mac team profile doesn't authorize `group.` IDs)
- [x] Modern data-protection Keychain (old key moves over automatically on first read)
- [x] Small: markets + top alert. Medium: markets + alert + headlines. Large: AI headline + alert + markets with prices + top 5 headlines
- [x] Widgets are Mac-only by decision (no iPhone Home/Lock Screen widgets)
- [x] Widgets read the App Group snapshot; app reloads them after saving (markets at most every 5 min, alerts immediately); widget fetches its own quotes if the app's are >20 min old
- [x] Widget taps: headline → article in the browser; elsewhere → dashboard window
- [x] Checked: all sizes rendered light/dark; Mac widget on your desktop confirmed good

### Stage 7: Settings
- [x] Location mode (use my location / a place I choose) and manual city or ZIP
- [x] Alert thresholds: "near me" radius, list/notify magnitudes nearby and worldwide, weather notification level (with Reset to Defaults)
- [x] Show/hide each dashboard section; turn individual outlets on and off (disabled feeds aren't fetched)
- [x] Hide sports & entertainment in World (on by default; BBC `/sport/` links plus conservative keywords); BBC iPlayer ads always dropped
- [x] Refresh interval (5/15/30/60 min for news; markets ≥ every 5–20 min; alerts never slower than 10 min); launch at login (macOS)
- [x] "Send test notification" button; verified a real notification appears (iPhone simulator)
- [x] Alerts speed: GDACS uses ETag/Last-Modified, so unchanged data isn't downloaded or parsed again (first load ~2 s; launch shows saved data instantly anyway)
- [x] Settings saved as JSON with per-field defaults, so future settings never reset existing ones
- [ ] Not yet checked by hand: the Mac Settings window (tabs) and launch at login

### Stage 8: Polish
- [x] App icon (drawn by `Design/make-icon.swift`: iPhone 1024 full-bleed, Mac sizes 16–1024 on the macOS grid)
- [x] Accent color (icon blue; a lighter blue in dark mode for contrast), app and widget
- [x] Dark mode checked (iPhone simulator); no hard-coded colors
- [x] Dynamic Type: markets switch to one column and headlines/alert details wrap at very large sizes
- [x] VoiceOver: market cards, headlines and alerts read as one sentence each (with alert severity, which is otherwise shown only by color); section titles are headings; icon buttons have names
- [x] Offline: launch shows the last saved snapshot; the header says "Offline · showing 8:40 AM update"
- [x] Performance: all sources fetch in parallel with 15–20 s timeouts; one polite User-Agent with a project link

### Stage 9: App Store release
Decisions (Dec 19, 2026): free app; keep Yahoo for markets and accept the risk; App Store builds swap the Google News sources (Reuters, AP, Cybernews) for The Guardian and Al Jazeera; privacy page on GitHub Pages.

- [x] Apple Developer Program membership (team 6D4Z65GR98)
- [x] App Store builds use only outlets with their own feeds; Debug builds (`PERSONAL_FEEDS`) keep Reuters, AP and Cybernews
- [x] Privacy manifests (app + widget), no tracking, no collected data; US weather lookups send a position rounded to ~1 km
- [x] Privacy policy and support pages in `docs/`; Settings → About links to them
- [x] Version 1.0 (build 1), export-compliance key, market "may be delayed, not financial advice" note
- [x] Listing text, review notes, privacy label and age rating answers: `Release/AppStore.md`
- [x] Screenshots: iPhone 6.9" ×3 and iPad 13" ×1 in `Design/AppStore/`
- [ ] Turn on GitHub Pages (`main` → `/docs`) — you
- [ ] Mac screenshots — you (steps in `Release/AppStore.md`)
- [ ] Create the App Store Connect record, archive and upload, TestFlight, submit — you (steps in `Release/AppStore.md`)

## Risks / open questions

- **Yahoo Finance** (kept for 1.0 by decision) is an unofficial API. Its terms likely forbid use in a distributed app, and it can break without notice. If Yahoo or Apple objects, switch `MarketProvider` to a licensed source (e.g. Finnhub, Twelve Data, Alpha Vantage, or Polygon). Some free tiers don't cover index values like `^GSPC`, so ETF proxies (SPY, QQQ, GLD, SLV) may be needed.
- **Google News RSS** (Reuters, AP, Cybernews) is meant for personal use, so App Store builds don't use it (resolved).
- **BBC and other RSS feeds** generally allow headline and link display, but not full-text republishing. We show headlines plus links only.
- **Realtime alerts on iOS:** background refresh is opportunistic, and iOS decides when it runs. Truly instant earthquake pushes would need a small push server. That's out of scope for v1; we can revisit later.
- **NWS covers the US only.** International users get USGS + GDACS alerts only.
- **API key UX:** most App Store users won't have a Claude key. A later option is an in-app subscription that proxies the briefing through a server. Out of scope for v1.

## Working agreement

- Each stage lands on its own branch, then gets merged into `main`.
- Claude writes the code and explains how to build and run it in Xcode. You test it on your Mac and iPhone and give feedback.
