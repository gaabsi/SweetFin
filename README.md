<div align="center">
  <h1>SweetFin</h1>
  <img src="https://img.shields.io/badge/iOS-18.6+-red"/>
  <img src="https://img.shields.io/badge/tvOS-26.1+-red"/>
  <img src="https://img.shields.io/badge/Jellyfin-10.11%20%7C%2012-9962be"/>
  <img src="https://img.shields.io/badge/license-MPL--2.0-blue"/>
  <a href="https://buymeacoffee.com/gaabsi"><img src="https://img.shields.io/badge/Buy%20me%20a%20coffee-FFDD00?logo=buymeacoffee&logoColor=black"/></a>
</div>

<p align="center">
  <b>SweetFin</b> is an unofficial video client for the <a href="https://github.com/jellyfin/jellyfin">Jellyfin</a> media server, for iPhone, iPad and Apple TV. It is built on top of <a href="https://github.com/jellyfin/Swiftfin">Swiftfin</a> and plays everything through <b>VLC</b>, with a redesigned interface, watch-together, offline downloads and, paired with its companion server plugin <b>EnhancedFin</b>, a way to keep track of everything you watch.
</p>

<p align="center">
  SweetFin does not provide, host or sell any media. It only plays what your own Jellyfin server provides.
</p>

## ⚡️ Download

Coming soon to the App Store.

## 📸 Screenshots

<p align="center">
  <img src="docs/screenshots/HomePage.jpg" width="28%"/>
  <img src="docs/screenshots/ExplorerPage.jpg" width="28%"/>
  <img src="docs/screenshots/DownloadPage.jpg" width="28%"/>
</p>

## ✨ Features

### 🎞️ The Jellyfin client you know

Everything below comes from the Swiftfin foundation SweetFin is built on.

- **Your libraries**: movies, shows, seasons and episodes, collections, cast and crew, with fast A–Z navigation.
- **VLC playback**: plays almost any format, with audio and subtitle track selection, chapters, scrubbing previews (trickplay), adjustable speed and skip intervals.
- **Lock screen and Control Center** playback controls.
- **Several servers and users**, profile pictures and **Quick Connect** sign-in.
- **Server administration** from your phone: activity, users and permissions, active sessions, scheduled tasks.
- **Metadata editing**: edit details and images, identify an item, search and upload subtitles.
- **iPhone, iPad and Apple TV**.

### 🍬 What SweetFin adds

All of this works on any Jellyfin server, no plugin needed.

- **Watch together (SyncPlay)**: create or join a group and play in sync with friends and family, with drift correction down to a few tens of milliseconds.
- **Play on Apple TV**: pair your Apple TV once, then start a title on it from your iPhone or iPad. It wakes up, opens SweetFin and resumes where you left off.
- **Offline downloads**: save movies, episodes or whole seasons, and watch them without a connection from a dedicated tab.
- **Skip intro, recap and credits**, then jump straight to the next episode, using the media segments of your server.
- **Smarter audio and subtitle lists**: grouped by language, duplicates removed, SDH and audio description shown only if you want them.
- **A redesigned home screen**: a featured carousel, your libraries at a glance, and a "Continue watching" row that resumes playback in one tap.
- **Item pages** with a blurred backdrop, and a season sheet to mark a whole batch of episodes as watched.
- **Themes**: Default, Default Purple and Dark.
- **Direct play only**: the server never has to transcode, ideal for small home servers such as a Raspberry Pi.

### 🧩 Even more with EnhancedFin

[EnhancedFin](https://github.com/gaabsi/EnhancedFin) is a companion **server plugin** for Jellyfin. SweetFin detects it automatically and brings all your viewing in one place:

- **Explore** movies and shows: synopsis, cast, ratings and release dates.
- **Calendar**: upcoming episodes and releases of the movies and shows you follow.
- **Ratings, watchlist and follows**, kept on your server.
- **SyncPlay invitations** sent straight to another user's device.
- **Seerr support**, for servers that use it.

These features display information about titles from TMDB. Titles that are not on your server can be tracked, never played.

Without the plugin, SweetFin simply hides these features and brings back Jellyfin's native search.

## 🌍 Languages

SweetFin inherits the Jellyfin community translations of Swiftfin. The screens added by SweetFin are available in **English** and **French**.

## 🔒 Privacy

SweetFin collects no data: no account, no analytics, no tracking. See the [privacy policy](PRIVACY.md).

## 🙏 Acknowledgements

SweetFin is built on [Swiftfin](https://github.com/jellyfin/Swiftfin), [Jellyfin](https://jellyfin.org) and [VLC](https://www.videolan.org). Thanks to their contributors.

SweetFin is an independent project, not affiliated with or endorsed by Jellyfin.

Metadata and images come from [TMDB](https://www.themoviedb.org). This product uses TMDB and the TMDB APIs but is not endorsed, certified, or otherwise approved by TMDB.

## ☕ Support

Keeping SweetFin on the App Store costs a yearly Apple developer fee. If you'd like to help, you can [buy me a coffee](https://buymeacoffee.com/gaabsi).

## 📄 License

SweetFin is distributed under the **Mozilla Public License 2.0**, see [LICENSE.md](LICENSE.md). Code inherited from Swiftfin keeps its original copyright notices (Jellyfin & Jellyfin Contributors).
