# FiveTube

A YouTube client for the first iPad (iOS 5, armv7). Written in Objective‑C for 256 MB of memory and a 1024×768 screen.

## Features

- Home, topics to explore (music, gaming, news, sports), search with suggestions, channels.
- Playback: choice of quality (H.264, up to 720p at 30 frames per second), subtitles, seeking, full screen, resuming where you stopped, related videos, optional audio with the screen off.
- Sign-in with a code, as in SmartTube: you never type your password on the iPad. With an account the app loads your own home feed, subscriptions and history, and ratings work.
- Age-restricted videos play when you are signed in, also up to 720p. The first one takes about half a minute to open, and so does the first one after YouTube updates its player; the others open in a few seconds.
- Without an account, history, subscriptions and saved videos are kept on the iPad.
- English and Russian, chosen by the language of the iPad.

## Status

Checked in the simulator of a modern iOS: feeds, search, channels, playback, live streams, subtitles, full screen, rotation. On an iPad 1 with iOS 5.1.1 the app launches and the home feed scrolls at about 60 frames per second, signing in works, and normal and age-restricted videos play and seek. Sound and background audio have not been checked on the iPad yet.

## Installation

`FiveTube.ipa` and `FiveTube.deb` are in [Releases](https://github.com/MintCarasique/FiveTube/releases/latest). The app is signed without an Apple certificate, so the iPad must be jailbroken.

**With the .deb.** Copy `FiveTube.deb` to the iPad, then run as root in a terminal on the iPad or over SSH:

    dpkg -i FiveTube.deb

If the icon does not appear, restart SpringBoard:

    killall SpringBoard

You can also open the file in iFile, which offers to install it.

**With the .ipa.** Install AppSync for iOS 5 from Cydia, then add `FiveTube.ipa` with any installer that works with your system. On a Mac you can try [Sideport](https://github.com/MintCarasique/Sideport), a small app that installs .ipa files over USB; it has not been tested with a real device yet.

Check the date and time on the iPad: secure connections fail when the clock is wrong.

## Building

You need a Mac with Xcode.

    ./build.sh        # build/FiveTube.ipa and build/FiveTube.deb for the iPad
    ./build.sh sim    # build/sim/FiveTube.app for the simulator, where videos are muted

Current Xcode does not support iOS 5, so the script links and signs the app itself (the `toolchain` folder). Calling a function that iOS 5 lacks is a build error.

### Translations

Texts are written in English in the code, inside `FTStr(@"…")`. The Russian ones are in `Resources/ru.lproj/Localizable.strings`. The build stops if a translation is missing or no longer used.

### Releasing a version

GitHub Actions builds every push to `main`. To publish the packages in Releases, raise `CFBundleShortVersionString` in `Resources/Info.plist`, commit, and push a tag with the same number:

    git tag v1.1
    git push origin main v1.1

## How it works

- `FTAPI`, `FTAuth`, `FTModels`: requests to YouTube, sign-in, parsing of the answers.
- `FTProxy`: a local server that keeps only the streams the A4 can handle in the playlist and passes them to the system player.
- `FTSolver`, `solver.c`, `Resources/solver.js`: addresses of age-restricted videos. YouTube gives them only to signed-in clients, and they open after the code of its own web player has recalculated two values. The app downloads that code from YouTube, keeps the few functions it needs and runs them in QuickJS (`Vendor/quickjs`).
- `remux.c`: YouTube gives age-restricted videos as MP4 files with separate picture and sound, which iOS 5 cannot join. While they are downloaded they are repacked into HLS, without transcoding.
- `FTPlayerView`, `FTWatchVC`: the player and the watch page.
- `FTSkin`, `FTUI`, `FTFeedVC`, `main`: textures, cards, pages, tabs. Bars, tabs, search, popovers and settings are standard UIKit elements, textured with the appearance API of iOS 5. The layout follows the iPad Human Interface Guidelines of 2010 and the iOS HIG of 2011.

## What is missing

- SponsorBlock: its server does not accept the ciphers available in iOS 5.
- VP9, AV1, 1080p: the A4 processor cannot decode them.

## Credits

The requests and the sign-in were studied from [SmartTube](https://github.com/yuliskov/SmartTube) (MIT license, text in `LICENSE-SmartTube.txt`). The code that solves the addresses of age-restricted videos is based on [yt-dlp EJS](https://github.com/yt-dlp/ejs) (Unlicense) with the parsers [meriyah](https://github.com/meriyah/meriyah) (ISC) and [astring](https://github.com/davidbonnet/astring) (MIT), whose licenses are at the top of `Resources/parser.js`, and runs in [QuickJS-NG](https://github.com/quickjs-ng/quickjs) (MIT, text in `Vendor/quickjs/LICENSE`). FiveTube is not affiliated with YouTube or Google.
