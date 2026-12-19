# My Feed: Project Plan

This file is the working roadmap. Check items off as they land.

## Goals

1. Show the day's most important information at a glance: markets, nearby disasters, cyber/tech, AI and world news.
2. Run natively on **macOS** (menu bar app + desktop widget) and **iOS** (app + widgets) from one codebase.
3. Be ready for the **App Store**, so anyone can use it with their own location and, optionally, their own Claude API key.

## Decisions so far

| Topic | Decision |
|---|---|
| Platform | Native SwiftUI multiplatform app (macOS + iOS), with WidgetKit widgets |
| Backend | None. The app fetches public feeds directly |
| Location | CoreLocation ("When In Use"), with a manual city/ZIP fallback if the user declines |
| Notifications | Local notifications. Defaults: M4.5+ within ~300 mi, M6.5+ anywhere, NWS Severe/Extreme warnings |
| AI briefing | Claude API using the user's own key, stored in the Keychain. No key means no briefing section |
| Deduplication | Required. The same event from several outlets shows once |
| Min OS | macOS 15 / iOS 18 |

## Architecture

```
MyFeed (Xcode project)
├── Shared/              ← SwiftUI views used on both platforms
├── macOS/               ← MenuBarExtra app, settings window
├── iOS/                 ← Tab-based app
├── Widgets/             ← WidgetKit extension (macOS + iOS)
└── Packages/FeedKit/    ← Local Swift package: models, fetchers, dedupe, AI, cache (unit-tested)
```

- **FeedKit** holds all non-UI logic so the app, widgets and tests share it.
- **Providers** sit behind protocols (`MarketProvider`, `NewsSource`, `AlertSource`), so a data source can be swapped without touching the UI. This matters for App Store licensing; see Risks.
- **Shared cache:** the app writes the latest snapshot to an App Group container, and widgets read from it.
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
| AI | TechCrunch AI, plus others TBD | RSS | No |
| Tech products | The Verge, Ars Technica | RSS | No |
| World | BBC World | RSS | No |
| World | Reuters (via Google News RSS search, since Reuters has no public RSS) | RSS | No |
| Briefing | Claude API (`claude-haiku-5-5` by default for cost) | HTTPS | User's key |

## Deduplication approach

1. Canonicalize URLs (strip tracking params, resolve Google News redirects where possible). An identical URL is a duplicate.
2. Normalize titles (lowercase, strip punctuation and the trailing "– Source" suffix, remove stop words).
3. Compare titles within a 36-hour window using word-set similarity (Jaccard ≥ ~0.5, tuned with tests).
4. Group matches into one **story**. Show the headline from the highest-priority source, with "also reported by BBC, Reuters…".
5. *(Optional, with an API key)* Let Claude merge clusters the heuristic missed, as part of generating the briefing.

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
- [ ] RSS/Atom parser (XMLParser, no third-party dependency)
- [ ] Source registry with categories: Tech & Cyber, AI, World
- [ ] Dedupe engine with unit tests that use real-world duplicate headlines
- [ ] News list UI; tap opens the article in the browser

### Stage 3: Location + alerts + notifications
- [ ] CoreLocation permission flow, with a manual city/ZIP fallback (geocoding)
- [ ] USGS earthquakes filtered by distance and magnitude
- [ ] NWS alerts for US locations; GDACS for global events
- [ ] Local notifications with thresholds; never notify twice for the same event
- [ ] Alerts UI section (nearby first, then global)

### Stage 4: Main app UI
- [ ] macOS: `MenuBarExtra` panel with Briefing, Markets, Alerts and News sections
- [ ] iOS: tabbed or scrolling dashboard with pull to refresh
- [ ] Loading, offline and error states; last-updated timestamp

### Stage 5: AI briefing
- [ ] Settings field for the Claude API key, stored in the Keychain
- [ ] Prompt that turns the deduped stories + market moves + alerts into a briefing of five bullets or fewer
- [ ] Cache the briefing (regenerate at most every ~2 h or on manual refresh) to keep costs low
- [ ] Hide the section entirely when there is no key

### Stage 6: Widgets
- [ ] App Group + signing with your Team ID
- [ ] Small: markets. Medium: markets + top alert. Large: + top headlines
- [ ] iOS Lock Screen widget (e.g. S&P % change or an alert badge)
- [ ] Widgets read the App Group cache; timeline reloads after app refresh

### Stage 7: Settings
- [ ] Location mode (auto / manual)
- [ ] Alert thresholds (magnitude, radius, weather severity)
- [ ] Toggle sections and individual sources on and off
- [ ] Refresh interval; launch at login (macOS)

### Stage 8: Polish
- [ ] App icon and accent color
- [ ] Dark mode, Dynamic Type, VoiceOver labels
- [ ] Offline: show the last cached snapshot
- [ ] Performance: parallel fetches, timeouts, polite User-Agent

### Stage 9: App Store release
- [ ] Apple Developer Program membership ($99/yr)
- [ ] Replace or license any data source whose terms don't allow commercial or app redistribution (see Risks)
- [ ] Privacy manifest (`PrivacyInfo.xcprivacy`), App Privacy labels, location usage strings
- [ ] Privacy policy page (GitHub Pages is fine)
- [ ] TestFlight beta → screenshots → submission

## Risks / open questions

- **Yahoo Finance** is an unofficial API. Its terms likely forbid use in a distributed app, and it can break without notice. Before release, switch `MarketProvider` to a licensed source (e.g. Finnhub, Twelve Data, Alpha Vantage, or Polygon). Some free tiers don't cover index values like `^GSPC`, so ETF proxies (SPY, QQQ, GLD, SLV) may be needed.
- **Google News RSS** (used for Reuters and Cybernews) is meant for personal use. Review its terms before release, or drop it in the App Store build.
- **BBC and other RSS feeds** generally allow headline and link display, but not full-text republishing. We show headlines plus links only.
- **Realtime alerts on iOS:** background refresh is opportunistic, and iOS decides when it runs. Truly instant earthquake pushes would need a small push server. That's out of scope for v1; we can revisit later.
- **NWS covers the US only.** International users get USGS + GDACS alerts only.
- **API key UX:** most App Store users won't have a Claude key. A later option is an in-app subscription that proxies the briefing through a server. Out of scope for v1.

## Working agreement

- Each stage lands on its own branch, then gets merged into `main`.
- Claude writes the code and explains how to build and run it in Xcode. You test it on your Mac and iPhone and give feedback.
