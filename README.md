# FiveTube

A YouTube client for the first iPad (iOS 5, armv7). Written in Objective‑C for 256 MB of memory and a 1024×768 screen.

## Features

- Home, topics to explore (music, gaming, news, sports), search with suggestions, channels.
- Playback: choice of quality (H.264, up to 720p at 30 frames per second), subtitles, seeking, full screen, resuming where you stopped, related videos, optional audio with the screen off.
- Sign-in with a code, as in SmartTube: you never type your password on the iPad. With an account the app loads your own home feed, subscriptions and history, and ratings work.
- Without an account, history, subscriptions and saved videos are kept on the iPad.
- English and Russian, chosen by the language of the iPad.

## Status

Checked in the simulator of a modern iOS: feeds, search, channels, playback, live streams, subtitles, full screen, rotation. On an iPad 1 with iOS 5.1.1 the app launches and the home feed scrolls at about 60 frames per second. Signing in to a real account has not been tested yet.

## Installation

`FiveTube.ipa` and `FiveTube.deb` are in [Releases](https://github.com/MintCarasique/FiveTube/releases/latest). The app is signed without an Apple certificate, so the iPad must be jailbroken.

**With the .deb.** Copy `FiveTube.deb` to the iPad, then run as root in a terminal on the iPad or over SSH:

    dpkg -i FiveTube.deb

If the icon does not appear, restart SpringBoard:

    killall SpringBoard

You can also open the file in iFile, which offers to install it.

**With the .ipa.** Install AppSync for iOS 5 from Cydia, then add `FiveTube.ipa` with any installer that works with your system.

Check the date and time on the iPad: secure connections fail when the clock is wrong.

## IPA Installer: installing an .ipa over USB from a Mac

A small utility in the `installer` folder. It needs no third-party libraries and works through the system's MobileDevice framework. Its interface is in Russian.

    installer/build.sh        # installer/build/IPA Installer.app
    installer/build.sh test   # checks the protocol against a fake device

Open the app, connect the iPad with a cable, drop the .ipa on the window and click «Установить» (Install). The same from a terminal:

    "installer/build/IPA Installer.app/Contents/MacOS/ipa-install" build/FiveTube.ipa

The utility does not change the signature: unsigned .ipa files need a jailbreak and AppSync. It has not been tested with a real device yet. Archives over 4 GB are not supported.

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
- `FTPlayerView`, `FTWatchVC`: the player and the watch page.
- `FTSkin`, `FTUI`, `FTFeedVC`, `main`: textures, cards, pages, tabs. Bars, tabs, search, popovers and settings are standard UIKit elements, textured with the appearance API of iOS 5. The layout follows the iPad Human Interface Guidelines of 2010 and the iOS HIG of 2011.

## What is missing

- SponsorBlock: its server does not accept the ciphers available in iOS 5.
- VP9, AV1, 1080p: the A4 processor cannot decode them.

## Credits

The requests and the sign-in were studied from [SmartTube](https://github.com/yuliskov/SmartTube) (MIT license, text in `LICENSE-SmartTube.txt`). FiveTube is not affiliated with YouTube or Google.
