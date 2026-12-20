# Reply to App Review: Guideline 2.1, Information Needed (December 2026)

Paste the reply below into App Store Connect (App Review → the message → Reply) and attach the screen recording. Paste the same text into **App Review Information → Notes** too, so future reviews have it.

---

Hello, and thank you for reviewing My Top Feed. Here is the information you asked for.

**1. Screen recording**
Attached: a recording made on an iPhone running the latest iOS. It starts by launching the app from the Home Screen and shows the typical flow: the location prompt, the dashboard (alerts near me, markets, news), opening a story, and the Settings screen. The app has no accounts, no sign-in, no user-generated content and nothing to buy, so there are no registration, deletion, reporting or paid-content flows to show.

**2. Purpose and audience**
My Top Feed is a free morning dashboard for adults who want the day's essentials on one screen instead of checking several apps. It shows:
- earthquakes, severe weather warnings and disasters near the user, plus major events worldwide;
- the S&P 500, Nasdaq, gold and silver, with the day's change;
- tech and cybersecurity, AI and world headlines from established outlets, with the same story from several outlets shown once.
The value is a quick, calm overview with alerts that matter locally. There are no accounts, ads or tracking, and the developer receives no user data.

**3. Setup and main features**
No login or sample files are needed. Everything works on first launch.
- Launch the app. Allow location, or decline and type a city or ZIP code under Settings → Location.
- The dashboard shows Alerts, Markets and News. Pull down to refresh. Tap a headline to read it on the publisher's site in Safari.
- Settings (gear icon, top right) has sections for AI Briefing, Location, Alerts (how far "near me" reaches and which events notify), News (turn outlets on or off, hide sports and entertainment) and General. On the Mac, the same options are in tabs.
- The AI Briefing is optional. It needs the user's own Anthropic (Claude) API key, entered under Settings → AI Briefing and stored in the Keychain. Without a key the briefing section is hidden and every other feature works. Usage is billed by Anthropic to the user's own account; the app sells nothing. To keep the review simple, no key is provided; the rest of the app needs none.

**4. External services**
- U.S. Geological Survey (USGS) earthquake feed: earthquakes
- U.S. National Weather Service API (api.weather.gov): severe weather alerts
- GDACS (Global Disaster Alert and Coordination System, UN/EU): worldwide disasters
- Yahoo Finance chart data: S&P 500, Nasdaq, gold and silver prices
- Publishers' public RSS feeds: BBC, NPR, The Guardian, Al Jazeera, BleepingComputer, The Hacker News, The Verge, Ars Technica, TechCrunch, MIT Technology Review
- Apple Core Location and geocoding: the user's location and city/ZIP lookup
- Anthropic Claude API: the optional AI Briefing, only with the user's own key
No authentication service, payment processor, analytics or advertising SDK is used.

**5. Regional differences**
The app works the same in all regions, with one exception: severe weather alerts come from the U.S. National Weather Service, so they appear only for U.S. locations. Earthquakes, disasters, markets and news work everywhere. Content is in English.

**6. Regulated industries and third-party material**
The app is not in a regulated industry. It does not give financial advice or let users trade; market prices are shown for information only and the app says they may be delayed and are not financial advice. News items show the headline and the short summary that each publisher offers in its public RSS feed, credited to the publisher, and open the full article on the publisher's own site. Alert data comes from public government and intergovernmental feeds.

**7. In-App Purchase**
None. The app is free with no purchases or subscriptions.

Thank you,
David Lin
