# Working on FiveTube

The app is written in Objective‑C for iOS 5 (armv7), 256 MB of memory and a 1024×768 screen. It should look and behave like an app of that time: stock controls of iOS 5, dressed by `Sources/FTSkin.m`.

## Building

You need a Mac with Xcode.

    ./build.sh        # build/FiveTube.ipa and build/FiveTube.deb for the iPad
    ./build.sh sim    # build/sim/FiveTube.app for the simulator, where videos are muted

Current Xcode does not support iOS 5, so the script links and signs the app itself (the `toolchain` folder). Calling a function that iOS 5 lacks is a build error.

### Translations

Texts are written in English in the code, inside `FTStr(@"…")`. The Russian ones are in `Resources/ru.lproj/Localizable.strings`. The build stops if a translation is missing or no longer used.

### Releasing a version

Raise `CFBundleShortVersionString` in `Resources/Info.plist`, describe the version in `CHANGELOG.md`, commit, and push a tag with the same number. GitHub Actions builds the packages and publishes them in Releases:

    git tag v1.6
    git push origin main v1.6

Actions also builds pull requests. A push to `main` alone starts nothing; to try one, run the "Build" workflow by hand.

## How it works

- `FTAPI`, `FTAuth`, `FTModels`: requests to YouTube, sign-in, parsing of the answers.
- `FTProxy`: a local server that keeps only the streams the A4 can handle in the playlist and passes them to the system player.
- `FTSolver`, `solver.c`, `Resources/solver.js`: addresses of age-restricted videos. YouTube gives them only to signed-in clients, and they open after the code of its own web player has recalculated two values. The app downloads that code from YouTube, keeps the few functions it needs and runs them in QuickJS (`Vendor/quickjs`).
- `remux.c`: YouTube gives age-restricted videos as MP4 files with separate picture and sound, which iOS 5 cannot join. While they are downloaded they are repacked into HLS, without transcoding.
- `FTPlayerView`, `FTWatchVC`: the player and the watch page.
- `FTTimeSlider`: the slider of the player with the marks of the chapters and the ruler.
- `FTSaveTo`: the popover that saves a video to this iPad, Watch Later or a playlist.
- `FTQueue`, `FTQueueView`: the queue and its list.
- `FTPull`: pulling a page down to refresh it.
- `FTSkin`, `FTUI`, `FTFeedVC`, `main`: textures, cards, pages, tabs. Bars, tabs, search, popovers and settings are standard UIKit elements, textured with the appearance API of iOS 5. The layout follows the iPad Human Interface Guidelines of 2010 and the iOS HIG of 2011.

## What has been checked

Checked in the simulator of a modern iOS: feeds, search, channels, playback, live streams, subtitles, full screen, rotation. On an iPad 1 with iOS 5.1.1 the app launches and the home feed scrolls at about 60 frames per second, signing in works, and normal and age-restricted videos play and seek. Sound and background audio have not been checked on the iPad yet.
