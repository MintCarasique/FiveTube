# FiveTube

A YouTube client made for the first iPad with iOS 5.

## Features

- Home, topics to explore (music, gaming, news, sports), search with suggestions, channels.
- Playback: choice of quality up to 720p, dubbed sound where YouTube has it, subtitles, seeking, full screen, resuming where you stopped (also on another device, with an account), related videos, comments with replies, optional audio with the screen off.
- Shorts as a television, off by default: a knob or a swipe changes the channel, with comments and full screen. A setting puts the controls on the left.
- Updates itself from the Releases of this repository, after asking. The .deb brings a small setuid program for that ([Updater/update.m](Updater/update.m)): it takes no input and installs nothing but a newer release of FiveTube. The .ipa leaves the installation to iOS.
- Sign-in with a code: you never type your password on the iPad. With an account the app loads your own home feed, subscriptions and history, and ratings work.
- Age-restricted videos play when you are signed in, also up to 720p. The first one takes about half a minute to open, and so does the first one after YouTube updates its player; the others open in a few seconds.
- Without an account, history, subscriptions and saved videos are kept on the iPad.
- English and Russian, chosen by the language of the iPad.

## Installation

`FiveTube.ipa` and `FiveTube.deb` are in [Releases](https://github.com/MintCarasique/FiveTube/releases/latest). The iPad must be jailbroken. The app has been tried on an iPad 1 with iOS 5.1.1.

**With the .deb.** Copy `FiveTube.deb` to the iPad, then run as root in a terminal on the iPad or over SSH:

    dpkg -i FiveTube.deb

If the icon does not appear, restart SpringBoard:

    killall SpringBoard

You can also open the file in iFile, which offers to install it.

**With the .ipa.** Install AppSync for iOS 5 from Cydia, then add `FiveTube.ipa` with any installer that works with your system. On a Mac you can try [Sideport](https://github.com/MintCarasique/Sideport), a small app that installs .ipa files over USB; it has not been tested with a real device yet.

Check the date and time on the iPad: secure connections fail when the clock is wrong.

## What is missing

- SponsorBlock: its server does not accept connections from iOS 5.
- 1080p and higher: the first iPad cannot play them.

Want to build the app or change it? See [CONTRIBUTING.md](CONTRIBUTING.md).

## Credits

The requests and the sign-in were studied from [SmartTube](https://github.com/yuliskov/SmartTube) (MIT license, text in `LICENSE-SmartTube.txt`). The code that solves the addresses of age-restricted videos is based on [yt-dlp EJS](https://github.com/yt-dlp/ejs) (Unlicense) with the parsers [meriyah](https://github.com/meriyah/meriyah) (ISC) and [astring](https://github.com/davidbonnet/astring) (MIT), whose licenses are at the top of `Resources/parser.js`, and runs in [QuickJS-NG](https://github.com/quickjs-ng/quickjs) (MIT, text in `Vendor/quickjs/LICENSE`). FiveTube is not affiliated with YouTube or Google.
