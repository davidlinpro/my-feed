# My Feed

**What's going on, at a glance.** My Feed is a native macOS and iOS app that shows the day's most important news in one place: markets, disasters near you, cyber and tech news, AI developments, and world events.

## Features

- **Markets:** S&P 500, Nasdaq, gold and silver, with the day's change and an intraday sparkline.
- **Alerts:** earthquakes and severe weather near your current location (via Location Services), plus major disasters worldwide. Serious events trigger a notification.
- **Tech & Cyber:** cyber attacks, vulnerabilities and product launches.
- **AI:** major AI news.
- **World:** top headlines from BBC, Reuters and more.
- **Deduplicated:** the same story from several outlets is shown once.
- **AI Briefing (optional):** if you add your own Claude API key, the app writes a short "what you need to know today" summary. Without a key, the app still works but shows no summary.

## Where it runs

| Platform | How you see it |
|---|---|
| macOS | Menu bar app, desktop widget, notifications |
| iPhone / iPad | App, Home Screen and Lock Screen widgets, notifications |

## Tech

SwiftUI, WidgetKit, Swift Concurrency, CoreLocation, UserNotifications. It needs no backend server: the app reads public feeds directly. Requires macOS 15+ / iOS 18+ and Xcode 16 or later.

## Build and run

1. Open `MyFeed.xcodeproj` in Xcode.
2. Pick a run destination at the top: **My Mac** or an **iPhone simulator**.
3. Press **⌘R**. On the Mac, the app appears as a newspaper icon in the menu bar.

The Xcode project is generated from `project.yml`. If you change `project.yml`, regenerate the project with:

```bash
xcodegen generate
```

Run the logic tests with `swift test` inside `Packages/FeedKit`.

## Status

In development. See [Plan.md](Plan.md) for the roadmap.

## License

TBD.
