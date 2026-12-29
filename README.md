# NASA Astronomy Picture of the Day App

See beautiful and amazing space pictures and read about them with a sleek and smooth UI. This app is based on NASA's Astronomy Picture of the Day.

## Features:

• Swipe through pictures without going back to main page every time  
• Save/Bookmark pictures you like  
• Download pictures to your phone  
• Submit your own pictures  
• Set picture as wallpapers  
• Notifications of new pictures  
• Look up picture of a specific date (try out your birthday!)  
• Automatically set new picture as wallpaper everyday  

## Screenshots
<img alt="All Pictures Screen" src="https://i.imgur.com/foCeyBf.png" width="250"> <img alt="Details Screen" src="https://i.imgur.com/3Qe8b11.png" width="250"> <img alt="Past Pictures" src="https://i.imgur.com/KEB8eDV.png" width="250"> <img alt="App Drawer" src="https://i.imgur.com/ljg0aW2.png" width="250"> <img alt="Submit Screen" src="https://i.imgur.com/mJLubEe.png" width="250">

App screenshots created with <a href="https://previewed.app/">Previewed</a>

## Data feed

The app reads a static JSON copy of APOD served by GitHub Pages, so it needs no server or database:

```
https://apoorvaaditya.github.io/nasa-apod-app/v1/index.json            counts, latest date, years, days APOD skipped
https://apoorvaaditya.github.io/nasa-apod-app/v1/latest.json           today's picture
https://apoorvaaditya.github.io/nasa-apod-app/v1/apod/YYYY-MM-DD.json  one day
https://apoorvaaditya.github.io/nasa-apod-app/v1/years/YYYY.json       every day of one year (date, title, type, thumbnail), newest first
```

Each day has `date`, `title`, `media_type` (`image`, `video` or `other`), `url`, `hdurl`, `thumbnail_url`,
`explanation`, `explanation_html`, `credits`, `credits_html`, `copyright`, `page_url` and `apod_url`.

The feed is built by [`feed/`](feed), a small Rust program, and the [APOD feed](.github/workflows/apod-feed.yml)
GitHub Action. APOD moved to science.nasa.gov, so the scraper reads every APOD post from that site's public
WordPress API (about 116 requests for the whole archive since 1995, 1.5 seconds apart). The Action runs twice
a day, fetches new and changed days, commits the result to the `apod-data` branch and publishes it to Pages.
The whole archive is fetched again on the 1st of each month.

```sh
cd feed
cargo test
cargo run -- show 2026-12-25          # print one day, without saving
cargo run -- update --data ../site    # build the feed into ../site/v1
```

## Contributions
Feel free to contribute to this project.

If you find a bug or want a feature, but don't know how to fix/implement it, please fill an [issue](https://github.com/ApoorvaAditya/nasa-apod-app/issues).  
If you fixed a bug or implemented a feature, please send a [pull request](https://github.com/ApoorvaAditya/nasa-apod-app/pulls).
