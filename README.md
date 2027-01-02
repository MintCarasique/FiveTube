<p align="center"><img src="docs/images/icon.png" width="148" alt="FiveTube icon"></p>

<h1 align="center">FiveTube</h1>

<p align="center">
A native YouTube client for the <b>first iPad</b> and <b>iOS 5</b>.<br>
Written in Objective-C and UIKit, by the iOS 5 interface guidelines.
</p>

<p align="center">
<a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue" alt="License: GPL-3.0"></a>
<img src="https://img.shields.io/badge/iOS-5-lightgrey" alt="iOS 5">
<img src="https://img.shields.io/badge/iPad-1st%20generation-lightgrey" alt="iPad, 1st generation">
<img src="https://img.shields.io/badge/Objective--C-ARC-orange" alt="Objective-C with ARC">
<a href="https://github.com/MintCarasique/FiveTube/releases/latest"><img src="https://img.shields.io/github/v/release/MintCarasique/FiveTube?color=red" alt="Latest release"></a>
<a href="https://github.com/MintCarasique/FiveTube/releases"><img src="https://img.shields.io/github/downloads/MintCarasique/FiveTube/total" alt="Downloads"></a>
</p>

<p align="center">
<a href="https://github.com/MintCarasique/FiveTube/releases/latest"><b>Download</b></a> ·
<a href="#installation">Installation</a> ·
<a href="#features">Features</a> ·
<a href="CHANGELOG.md">Changelog</a> ·
<a href="CONTRIBUTING.md">Building</a>
</p>

<p align="center"><img src="docs/images/hero.webp" alt="FiveTube on two iPads: a video with the queue beside it, and the home page"></p>

## Shorts, on a television

Turn the knob or swipe to change the channel. There is noise until the picture comes, and the comments run out of a slot on a paper tape. The tab is off by default: turn on **Show Shorts** in the settings. Another setting puts the controls on the left.

<p align="center"><img src="docs/images/shorts.webp" alt="Shorts as a television with a channel knob, comments on a paper tape beside it"></p>

## Features

**Watching**

- Video up to 720p, with a choice of quality, subtitles, full screen and dubbed sound where YouTube has it.
- Goes on where you stopped, also on another device when you use an account.
- A queue: touch and hold a video to add it. The list shows when each video will begin, and can be edited, shuffled and repeated.
- Marks beside the slider show the chapters. Rest your finger while you drag, and a glass ruler appears for seeking to the second.
- Playlists play through to the end. The next video is announced ten seconds ahead.
- Related videos, and comments with replies.
- Sound with the screen off, if you want it.

**Finding**

- Home, topics to explore (music, gaming, news, sports), channels, and search for videos, channels and playlists with suggestions.
- Pull a page down to refresh it: a seam is stitched while you pull.
- History, saved videos, the queue and your playlists in one library.

**Account**

- Optional. Without one, history, subscriptions and saved videos are kept on the iPad.
- You sign in with a code and never type your password on the iPad.
- With an account you get your own home feed, subscriptions, history, ratings, playlists and Watch Later.
- Videos can be saved to Watch Later and to your own playlists, from the video page or by a touch and hold in any list.
- Age-restricted videos play when you are signed in, also up to 720p. The first one takes about half a minute to open, and so does the first one after YouTube updates its player; the others open in a few seconds.

**The app itself**

- Updates itself from the Releases of this repository, after asking.
- English and Russian, chosen by the language of the iPad.

<table>
<tr>
<td width="50%"><img src="docs/images/countdown.webp" alt="The next video of the queue is announced under the player"><p align="center">The next video in the queue</p></td>
<td width="50%"><img src="docs/images/fullscreen.webp" alt="A video in full screen with the controls"><p align="center">Full screen</p></td>
</tr>
<tr>
<td width="50%"><img src="docs/images/search.webp" alt="Search suggestions in a popover"><p align="center">Search with suggestions</p></td>
<td width="50%"><img src="docs/images/library.webp" alt="The history in the library"><p align="center">Library</p></td>
</tr>
</table>

## Installation

You need a jailbroken iPad. The app has been tried on an iPad 1 with iOS 5.1.1. `FiveTube.deb` and `FiveTube.ipa` are in [Releases](https://github.com/MintCarasique/FiveTube/releases/latest).

> [!IMPORTANT]
> Check the date and time on the iPad: secure connections fail when the clock is wrong.

### With the .deb

Copy `FiveTube.deb` to the iPad, then run as root in a terminal on the iPad or over SSH:

```sh
dpkg -i FiveTube.deb
```

If the icon does not appear, restart SpringBoard:

```sh
killall SpringBoard
```

You can also open the file in iFile, which offers to install it.

### With the .ipa

Install AppSync for iOS 5 from Cydia, then add `FiveTube.ipa` with any installer that works with your system. On a Mac you can try [Sideport](https://github.com/MintCarasique/Sideport), a small app that installs .ipa files over USB; it has not been tested with a real device yet.

### Updates

The app looks for a new version once a day and asks before it installs one. The .deb brings a small setuid program for that ([Updater/update.m](Updater/update.m)): it takes no input and installs nothing but a newer release of FiveTube. The .ipa leaves the installation to iOS.

## What is missing

- **SponsorBlock:** its server does not accept connections from iOS 5.
- **1080p and higher:** the first iPad cannot play them.

## Building

See [CONTRIBUTING.md](CONTRIBUTING.md).

## Credits

- [SmartTube](https://github.com/yuliskov/SmartTube): the requests and the sign-in were studied from it (MIT, text in [LICENSE-SmartTube.txt](LICENSE-SmartTube.txt)).
- [yt-dlp EJS](https://github.com/yt-dlp/ejs) (Unlicense): the base of the code that solves the addresses of age-restricted videos, with the parsers [meriyah](https://github.com/meriyah/meriyah) (ISC) and [astring](https://github.com/davidbonnet/astring) (MIT), whose licenses are at the top of `Resources/parser.js`.
- [QuickJS-NG](https://github.com/quickjs-ng/quickjs): runs that code (MIT, text in [Vendor/quickjs/LICENSE](Vendor/quickjs/LICENSE)).
- The pictures show [*Spring*](https://studio.blender.org/films/spring/) by Blender Studio (CC BY 4.0) and other public videos, which belong to their authors.

## License

FiveTube is free software under the [GNU General Public License v3.0](LICENSE). If you publish a changed version, keep the copyright notice, publish its source code under the same license and say what you changed. The parts listed under Credits keep their own licenses.

Copyright © 2026 MintCarasique

FiveTube is not affiliated with YouTube or Google.
