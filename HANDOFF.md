# Handoff: NASA APOD app

Written Dec 31, 2026 for a fresh Claude Code session. Master is at `6c7e91e6` (PR #9).

## Goal

Apoorva's Astronomy Picture of the Day app, rebuilt so it needs no server:

- **Feed:** a Rust scraper, run by GitHub Actions twice a day, writes per-day JSON plus an index and publishes it to GitHub Pages.
- **App:** the Flutter app reads that feed, on Android and iPhone.

## Decisions made

- Rust plus GitHub Actions plus GitHub Pages, no server or database (Apoorva's choice).
- Source is science.nasa.gov's public WordPress API, because apod.nasa.gov now redirects there and recent days only redirect to its landing page:
  `https://science.nasa.gov/wp-json/wp/v2/image-article?categories=22766&per_page=100&_fields=id,date,modified,link,title,content,featured_image_url`
  (about 11,500 posts over about 116 pages).
- Tonight and Archive are one page, the Sky page (Apoorva's call). Logbook is the second tab.
- Picture colours (the spectrum and the accent) are computed in the app, not stored in the feed.
- The old `apod_api` repo is to be archived, not deleted. GitHub refused the archive from the cloud session, so Apoorva does it in Settings.

## What's built and merged

| PR | What |
|----|------|
| #3 | Rust feed in `feed/`, `apod-feed.yml` workflow, Pages deploy, app upgraded to Dart 3 and reading the feed |
| #4 | New design: Sky page (pager, time dial, Archive chip to the spectrum), Logbook tab |
| #5 | Same night every year, Years and Search, magnifier, full-screen zoom viewer (photo_view), Android home widget |
| #6 to #8 | Refactors from another session: date helpers, archive and tiles, every gap, size, radius and duration from `lib/theme/tokens.dart` with a guard test |
| #9 | iPhone: `ios/` regenerated (iOS 15, bundle id `com.apoorvaditya.nasaApodApp`, home-screen name APOD, background-fetch keys), iOS job in `app.yml`, Wallpaper button Android-only |

### Feed

- Live at `https://apoorvaaditya.github.io/nasa-apod-app/v1/`: `index.json`, `latest.json`, `apod/YYYY-MM-DD.json`, `years/YYYY.json`. On Dec 30 it had 11,510 days and 10 dates APOD skipped.
- Data lives on the `apod-data` branch as one force-pushed commit (branch deletes are refused from the cloud session, so the job orphans and force-pushes).
- `.github/workflows/apod-feed.yml` runs at 05:25 and 14:25 UTC, on every push to master, and by hand (`full` input). A full sync runs on the 1st of the month, when `full` is ticked or when the store is empty. Runs stop starting requests after 40 minutes, save page by page and resume next run.
- Code: `feed/src/main.rs`, `model.rs`, `parse.rs`, `store.rs`; the Pages landing page is `feed/pages/index.html`, plus `privacy.html` at the root.

### App

- Flutter 3.50.4 / Dart 3.14. Android uses Kotlin DSL, compileSdk 37, core library desugaring.
- Main pieces: `lib/sky/` (sky_page, day_view, caption_sheet, time_dial, spectrum, archive_views, logbook_page, glass), `lib/services/` (archive provider with Hive colour cache, home widget service, day focus), `lib/theme/tokens.dart`, Java `ApodWidgetProvider` for the Android widget.
- `.github/workflows/app.yml`: analyze, test, debug APK (artifact) on Ubuntu, and an unsigned iOS release build (artifact `apod-app-ios-unsigned`) on macOS. Both passed on PR #9 and on master.

## Branches and PRs

- No open PRs. Remote branches: `master`, `apod-data` (feed data, don't touch), and `handoff` (this file).
- Merged branches are deleted automatically on GitHub.

## Conventions

- Squash merges only. Rebase the branch onto master first if it's behind. Use the PR title as the commit title, in conventional commit format (`feat:`, `fix:`, `refactor:`).
- Delete the branch after merging.
- Apoorva has said to merge their app PRs once checks pass and they review the app at the end. Confirm with them how they want that handled in Claude Code.
- Designs: Apoorva wants bold designs and to be checked with before a design goes into the build.

## Half done

- **Polish pass (Dec 30), on hold:** Apoorva asked to hold it pending a bolder redesign that they'll review first. A partial, unapplied patch is in `docs/polish-pass-dec30-unfinished.patch` (IBM Plex fonts and spring damping 41 in `tokens.dart`, glass solid by default with blur only where asked, a new `lib/sky/accent.dart` with an OKLCH accent clamp and 4.5:1 label contrast, plus tests). It was written against `27730184` and **no longer applies cleanly** after PRs #6 to #8; treat it as reference only. Don't apply it unless Apoorva asks.

## Known issues

- The app has had no test on a real phone, Android or iPhone.
- iPhone: there's no wallpaper API on iOS, so that button is hidden. The home widget is Android-only. `background_fetch` and notifications are configured but untested on iOS.
- If GitHub Pages is ever switched back to "deploy from a branch", GitHub's own Pages build replaces the site. Pages should stay on "GitHub Actions"; the feed workflow also republishes on every push to master as a guard.
- `flutter analyze` reports about 38 infos (mostly the `material.dart` deprecation in Flutter 3.47+); CI runs it with infos and warnings non-fatal.

## What's left

1. **Install on Apoorva's iPhone, path not chosen yet:**
   - Mac with Xcode, free: open `ios/Runner.xcworkspace`, pick their Apple ID under Signing, enable Developer Mode on the phone and run. Free provisioning has to be redone every 7 days.
   - TestFlight: needs the paid Apple Developer Program ($99 a year), then signing secrets in GitHub and a signed build that uploads to TestFlight. Apoorva's decision.
2. iPhone home widget (needs Xcode, a widget extension and an App Group for `home_widget`).
3. On-device testing, Android and iPhone.
4. Optional: per-day colour in the feed, so the app doesn't have to compute it (waits on Apoorva's yes).
5. Store prep (listings, screenshots, signing, privacy page is already at `privacy.html`).
6. The bolder redesign, once Apoorva has reviewed it.

## Next step

Ask Apoorva which install path they want (Xcode or TestFlight), then get the app onto their phone and test it there.
