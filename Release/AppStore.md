# App Store submission kit

Everything to paste into App Store Connect for **My Top Feed 1.0**. One app record covers both iPhone/iPad and Mac (universal purchase).

## App information

| Field | Value |
|---|---|
| Name (30 max) | My Top Feed (registered in App Store Connect) |
| Subtitle (30 max) | News, markets & alerts daily |
| Bundle ID | com.davidlinpro.MyFeed |
| SKU | myfeed-1 |
| Primary category | News |
| Secondary category | Weather |
| Price | Free |
| Privacy Policy URL | https://davidlinpro.github.io/my-feed/privacy.html |
| Support URL | https://davidlinpro.github.io/my-feed/ |
| Copyright | 2026 David Lin |

## Promotional text (170 max)

Your morning in one glance: nearby earthquakes and severe weather, the S&P 500, Nasdaq, gold and silver, and the day's tech, AI and world headlines.

## Description

My Top Feed puts the news that matters each morning on one screen, on your iPhone, iPad and Mac.

ALERTS NEAR YOU
• Earthquakes, severe weather warnings and disasters near you, plus major events worldwide
• Choose how far "near me" reaches and which sizes notify you
• Use your location, or just type a city or ZIP code

MARKETS
• S&P 500, Nasdaq, gold and silver, with today's change and a mini chart

NEWS, WITHOUT THE REPEATS
• Tech & cybersecurity, AI, and world news from trusted outlets
• The same story from several outlets appears once, with the others noted
• Hide sports and entertainment, or turn off any outlet

OPTIONAL AI BRIEFING
• Add your own Claude API key for a short daily summary written by Claude
• Without a key, everything else works and no briefing appears

ON THE MAC
• Lives in the menu bar, one click away
• Desktop widget in three sizes

PRIVATE BY DESIGN
• No account, no ads, no tracking. The developer receives none of your data.

Market prices may be delayed and are not financial advice.

## Keywords (100 max, comma separated, no spaces)

news,briefing,earthquake,weather,alerts,stocks,markets,gold,cybersecurity,AI,tech,headlines,widget

## What's New (1.0)

First release.

## App Review information

**Notes for the reviewer:**

> No sign-in is needed. Every feature except the AI Briefing works immediately.
>
> The AI Briefing is optional and uses the user's own Anthropic (Claude) API key, entered in Settings → AI Briefing. With no key, the section stays hidden. Usage is billed to the user's own Anthropic account; the app sells nothing.
>
> Location is optional: if declined, the user can type a city or ZIP code in Settings → Location. Weather alerts come from the US National Weather Service, so they appear only for US locations.
>
> On the Mac, My Top Feed is a menu bar app (no Dock icon). Click its icon in the menu bar to open the dashboard.

**Contact:** your name, phone and email (entered in App Store Connect, not stored here).

## App Privacy ("nutrition label")

Answer **"No, we do not collect data from this app."**

Why that is accurate under Apple's definitions: nothing is sent to the developer, and data is only sent to third parties to answer a request in real time:
- the rounded location for US weather alerts
- city name lookups through Apple
- the optional briefing, sent to Anthropic through the user's own account

The privacy policy discloses all of this.

## Age rating

News content can mention violence and disasters. Suggested answers:
- **Realistic violence:** Infrequent/Mild
- **Everything else:** None
- **Unrestricted web access:** No (links open in Safari)

Apple calculates the rating from these answers.

## Export compliance

The app uses only standard HTTPS. `ITSAppUsesNonExemptEncryption = NO` is already in the Info.plist, so App Store Connect won't ask.

## Screenshots

In `Design/AppStore/`, one folder per App Store Connect slot:

| Folder | Size | Slot in App Store Connect |
|---|---|---|
| iphone-6.3in/ | 1206×2622 | iPhone with Dynamic Island (medium display), **required** |
| iphone-6.9in/ | 1320×2868 | iPhone with Dynamic Island (large display), optional |
| ipad-13in/ | 2064×2752 | iPad 13" display, required because the app runs on iPad |
| mac-2880x1800/ | 2880×1800 | macOS App → 1.0 screenshots (made from the window captures in mac/) |

Each iPhone folder holds the same three screens: dashboard, news, settings. Drop each folder only into its own slot; a different size is refused as "File dimensions are invalid".

Mac screenshots must be 16:10: 2880×1800, 2560×1600, 1440×900 or 1280×800. Window captures go in `mac/`; to make upload-ready copies, center each one on a 2880×1800 background (as in `mac-2880x1800/`) rather than stretching it.

## Release steps (yours, in order)

1. **Turn on the privacy page.** On GitHub, go to the repo's Settings → Pages. Set Source: Deploy from a branch, Branch: `main`, folder `/docs`, and Save. Check that https://davidlinpro.github.io/my-feed/privacy.html loads (a minute or two).
2. **Create the app record.** In App Store Connect, go to Apps → + → New App:
   - Platforms: iOS and macOS
   - Name: My Top Feed
   - Bundle ID: com.davidlinpro.MyFeed
   - SKU: myfeed-1
3. **Upload the iPhone/iPad build.** In Xcode, set the scheme destination to "Any iOS Device", then choose Product → Archive. In the Organizer, click Distribute App → App Store Connect → Upload.
4. **Upload the Mac build.** Set the destination to "My Mac", then do the same Archive → Distribute App → App Store Connect.
5. **TestFlight.** After processing (about 15–30 min), add yourself as an internal tester, install TestFlight on your iPhone and try the build.
6. **Fill in the listing** from this file, add the screenshots, choose the builds, then Submit for Review.

Before each new upload, raise `CURRENT_PROJECT_VERSION` in `project.yml` (1 → 2 → 3…) and run `xcodegen generate`.
