---
title: My Top Feed privacy policy
---

# Privacy policy

*Effective December 19, 2026*

My Top Feed is built so that the developer receives none of your data. There are no accounts, ads, analytics or tracking. Everything the app knows about you stays on your device, apart from the requests described below.

## Location

If you allow it, My Top Feed uses your location on your device to find earthquakes, severe weather and disasters near you. You can enter a city or ZIP code instead.

- **Weather alerts (US only):** your position, rounded to about 1 km, is sent to the US National Weather Service (api.weather.gov) to look up active alerts.
- **Place names:** your position or the city you type is sent to Apple's geocoding service to turn it into a place name.

Earthquake and disaster lists are downloaded in full and filtered on your device, so your location isn't sent for them.

## News, markets and alerts

The app downloads public feeds directly from the news outlets, Yahoo Finance (market prices), the US Geological Survey and GDACS (alerts). Like any web request, these services see your device's IP address. My Top Feed sends them no personal information.

## AI briefing (optional)

The AI briefing appears only if you add your own Claude API key. When it does, My Top Feed sends the following to Anthropic using your key:

- today's headlines, market moves and alerts
- the name of your city

Anthropic processes this under its own [privacy policy](https://www.anthropic.com/legal/privacy) and the terms of your Anthropic account. Your key is stored only in your device's Keychain and is sent only to Anthropic.

## Notifications

Alert notifications are created on your device. No push service is used.

## Data stored on your device

Your settings, location choice and the latest feed data are saved on your device, so the app opens instantly and works offline. Deleting the app removes them. On iPhone, the Keychain can keep your API key after the app is deleted, so remove the key in Settings → AI Briefing first if you want it gone.

## Children

My Top Feed is not directed at children under 13 and collects no information from anyone.

## Changes

If this policy changes, the new version will be posted on this page with a new effective date.

## Contact

Please open a [GitHub issue](https://github.com/davidlinpro/my-feed/issues).
