---
name: FiveTube
description: A YouTube client that looks as if Apple had shipped it with iOS 5.
colors:
  signal-red: "#FF4A3D"
  oxide-red: "#B3170D"
  key-red: "#C61E13"
  switch-red: "#D6291F"
  seam-red: "#FF7361"
  slate-fabric: "#4A5361"
  photo-print: "#FBFAF6"
  sheet-paper: "#F4F1E9"
  paper-line: "#CFC9BB"
  graphite-ink: "#23272D"
  pencil-grey: "#6C6F75"
  chalk: "#F1F4F7"
  key-steel: "#C8CDD4"
  steel-edge: "#5C636D"
  bar-silver: "#D0D3DA"
  tab-black: "#0C0E11"
  bezel-black: "#15171A"
  empty-picture: "#2B303B"
typography:
  code:
    fontFamily: "Helvetica, system"
    fontSize: "48px"
    fontWeight: 700
  title:
    fontFamily: "Helvetica, system"
    fontSize: "20px"
    fontWeight: 700
  section:
    fontFamily: "Helvetica, system"
    fontSize: "19px"
    fontWeight: 700
  message:
    fontFamily: "Helvetica, system"
    fontSize: "17px"
    fontWeight: 700
  list:
    fontFamily: "Helvetica, system"
    fontSize: "17px"
    fontWeight: 400
  label:
    fontFamily: "Helvetica, system"
    fontSize: "14px"
    fontWeight: 700
  body:
    fontFamily: "Helvetica, system"
    fontSize: "14px"
    fontWeight: 400
  bar-key:
    fontFamily: "Helvetica, system"
    fontSize: "12px"
    fontWeight: 700
  meta:
    fontFamily: "Helvetica, system"
    fontSize: "12px"
    fontWeight: 400
  subtitle:
    fontFamily: "Helvetica, system"
    fontSize: "19px"
    fontWeight: 700
  subtitle-fullscreen:
    fontFamily: "Helvetica, system"
    fontSize: "26px"
    fontWeight: 700
rounded:
  print: "2px"
  sheet: "3px"
  badge: "3px"
  bar-key: "5px"
  key: "6px"
  bezel: "9px"
spacing:
  icon-gap: "4px"
  grid-gap: "8px"
  key-gap: "8px"
  grid-side: "14px"
  sheet-inset: "16px"
  page-inset: "20px"
components:
  key-steel:
    backgroundColor: "{colors.key-steel}"
    textColor: "{colors.graphite-ink}"
    typography: "{typography.label}"
    rounded: "{rounded.key}"
    padding: "0 14px"
    height: "38px"
  key-red:
    backgroundColor: "{colors.key-red}"
    textColor: "{colors.chalk}"
    typography: "{typography.label}"
    rounded: "{rounded.key}"
    padding: "0 14px"
    height: "38px"
  bar-key:
    backgroundColor: "{colors.key-steel}"
    textColor: "{colors.graphite-ink}"
    typography: "{typography.bar-key}"
    rounded: "{rounded.bar-key}"
    height: "30px"
  navigation-bar:
    backgroundColor: "{colors.bar-silver}"
    textColor: "{colors.graphite-ink}"
    typography: "{typography.title}"
    height: "44px"
  tab-bar:
    backgroundColor: "{colors.tab-black}"
    height: "49px"
  tab-selected:
    textColor: "{colors.signal-red}"
  card:
    backgroundColor: "{colors.photo-print}"
    textColor: "{colors.graphite-ink}"
    typography: "{typography.label}"
    rounded: "{rounded.print}"
  badge-live:
    backgroundColor: "{colors.signal-red}"
    textColor: "#FFFFFF"
    typography: "{typography.bar-key}"
    rounded: "{rounded.badge}"
    padding: "0 4px"
    height: "19px"
  sheet:
    backgroundColor: "{colors.sheet-paper}"
    textColor: "{colors.graphite-ink}"
    typography: "{typography.body}"
    rounded: "{rounded.sheet}"
    padding: "14px 16px"
  section-heading:
    backgroundColor: "{colors.slate-fabric}"
    textColor: "{colors.chalk}"
    typography: "{typography.section}"
    height: "54px"
  suggestion-row:
    backgroundColor: "{colors.sheet-paper}"
    textColor: "{colors.graphite-ink}"
    typography: "{typography.list}"
    height: "48px"
---

# Design System: FiveTube

Values come from `Sources/FTCore.m` (`FTTheme`), `Sources/FTSkin.m`, `Sources/FTUI.m` and the page controllers. One px here is one point, which is one pixel on the iPad 1.

## Overview

**Creative North Star: "The Lost Apple App"**

FiveTube should pass for an app Apple shipped with iOS 5 and later forgot. The first test of any screen is whether it would look out of place beside the system's own apps on the same iPad. Structure, controls and behavior are stock UIKit: a tab bar, navigation bars, grouped settings, popovers, action sheets. The app's own character goes only into the surfaces that iOS 5 lets an app dress.

Those surfaces are physical but restrained. Videos are photo prints lying on woven slate fabric, texts lie on a warm paper sheet, the player sits in a dark bezel, and buttons are glossy steel keys. Light always comes from above: highlights sit on top edges, shadows fall straight down. One red, lit like a lamp, says what is selected, switched on or live.

The materials also have to be cheap. Each is drawn once in code, cached, and copied as a finished opaque picture while scrolling, because the iPad 1 has one core and 256 MB of memory.

The system rejects flat iOS 7+ style (thin type, borderless text buttons, flat fills, translucent blur), the modern YouTube look (rounded thumbnails, pill chips, a flat dark feed, Shorts-style layouts) and brushed aluminium.

**Key Characteristics:**

- Stock iOS 5 structure and controls, textured through the appearance API.
- Five materials: fabric, print, paper, glossy metal, dark bezel.
- Light from above on every surface; text is pressed into what it lies on.
- One red accent, used for state rather than decoration.
- Surfaces are drawn once and cached, never composed during scrolling.

## Colors

Cool slate and silver carry warm white paper, with a single red as the only saturated color.

### Primary

- **Signal Red** (#FF4A3D): the lit accent on dark surfaces. Selected tab icon, the live badge and a pressed bare icon in the player.
- **Oxide Red** (#B3170D): the accent as text on light surfaces. Used for the sign-in code.
- **Key Red** (#C61E13): the darkest stop of the red glossy key, which marks an active state such as "Subscribed" or the chosen segment. The full gradient is under Components.
- **Switch Red** (#D6291F): the on tint of system switches.
- **Seam Red** (#FF7361 at 80% opacity): the stitched line under section headings, and nothing else.

### Neutral

- **Slate Fabric** (#4A5361): base of the woven 64×64 pattern behind every page. Alternating light and dark threads at 3–9% opacity are drawn over it.
- **Photo Print** (#FBFAF6): the paper of video and channel cards.
- **Sheet Paper** (#F4F1E9): the warmer paper for text: video details.
- **Paper Line** (#CFC9BB): separators on Sheet Paper.
- **Graphite Ink** (#23272D): main text on paper, print, silver and steel.
- **Pencil Grey** (#6C6F75): secondary text on paper and print.
- **Chalk** (#F1F4F7): text and icons on fabric, black and red keys.
- **Key Steel** (#C8CDD4) and **Steel Edge** (#5C636D): the lower half of a steel key at its darkest, and its outline.
- **Bar Silver** (#D0D3DA): the middle of the navigation bar gradient, from #F1F2F5 to #A9AEB9.
- **Tab Black** (#0C0E11) and **Bezel Black** (#15171A): the lower half of the tab bar and player bar, and the base of the video frame.
- **Empty Picture** (#2B303B): the ground of a thumbnail that is loading, missing or square.

### Named Rules

**The Lamp Rule.** Red means selected, switched on, live or watched. The seam under section headings is the only decorative red.

**The Two Reds Rule.** Signal Red belongs on dark surfaces. Red text on paper is always Oxide Red.

## Typography

**All text:** the iOS 5 system font (Helvetica), through `systemFontOfSize:` and `boldSystemFontOfSize:`. The splash screen sets the name in Helvetica Neue Bold at 46.

Only regular and bold are used. Hierarchy comes from weight, size and ink color. Sizes are fixed, since iOS 5 has no Dynamic Type.

### Hierarchy

- **Code** (bold, 48): the sign-in code, meant to be read from a phone at arm's length.
- **Title** (bold, 20): navigation bar titles and the video title on the sheet, there up to three lines.
- **Section** (bold, 19): shelf headings on fabric, one line.
- **Message** (bold, 17): empty and error messages on fabric, and the options in a popover.
- **List** (regular, 17): search suggestions.
- **Label** (bold, 14): keys, and card titles of up to two lines (36 high).
- **Body** (regular, 14): video description and the line of views and date.
- **Bar Key** (bold, 12): buttons in the navigation bar, and the length on a card. Segments use bold 13.
- **Meta** (regular, 12): channel and views on a card, one line each.
- **Subtitle** (bold, 19, or 26 in full screen): white on black at 70% opacity, at most 80% of the player's width.

The player shows its times at 13, the current one bold and the total regular, and its error text in regular 16.

### Named Rules

**The Pressed Text Rule.** Text on fabric, silver or a key has a hard 1-point shadow with no blur. Dark text gets white at 70% below it. Light text gets black above it, at 75% on fabric and 50% on red keys. Text on print and paper has none, because it is ink.

## Layout

The app is built for one screen, 1024×768 points, in both orientations. Four tabs hold the top level: Home, Explore, Subscriptions and Library, which joins history and saved videos. Each tab has its own navigation stack. Search and the account are not places but tools, so they sit in the navigation bar: the field in the right corner of every feed, the account key on the left of a tab's first page.

- **Feed grid:** 3 columns in portrait and 4 in landscape (over 600 and over 900 points wide; 2 below that). Sides are 14 and the gap is 8. The card picture includes 4 points of shadow on each side, so the visible gap between prints is 16, and it is 16 between rows too.
- **Rows:** a section heading is 54 high. Card height follows from the 16:9 picture and is always even, so the fabric's threads line up from row to row. The home page ends each shelf with a full row, and a shelf that goes on keeps the last place of it for the pocket.
- **Watch page, landscape:** video and details take 64% of the width, related videos the rest, scrolling separately.
- **Watch page, portrait:** video across the full width, 220 points for the deck and the sheet of details below it, then related videos.
- **Video:** 20 points from the edges, 16:9, inside the bezel.
- **Details sheet:** text is inset 16 and scrolls under the deck, which stays in place.
- **Settings:** a system grouped table with 44-point rows.

**The 44-Point Rule.** A key is drawn 38 high but takes touches over 44. Bare icons in the player are 44×44 or larger: play is 72, the ten-second skips are 60.

## Elevation & Depth

Depth is physical and shallow. Prints, sheets and the bezel lie on the fabric and cast short shadows straight down. Keys and bars use gloss and edge lines instead. Every shadow is baked into a cached picture.

### Shadow Vocabulary

- **Print** (`0 2px 4px rgba(0,0,0,0.65)`): cards.
- **Sheet** (`0 2px 5px rgba(0,0,0,0.6)`): the details sheet.
- **Bezel** (`0 3px 5px rgba(0,0,0,0.7)`): the video frame.
- **Knob** (`0 2px 3px rgba(0,0,0,0.8)`): the slider's knob.
- **Key lip** (`0 1px 0 rgba(255,255,255,0.6)`): the lit lower edge of a key, as if set into the surface.

### Named Rules

**The Baked Shadow Rule.** Shadows, rounded corners and gradients are drawn once into an opaque picture and reused. No live `CALayer` shadow, corner mask or transparent layer in the feed grid or the related list.

**The Fabric Underneath Rule.** The page's view carries the fabric and the table over it is clear. A table with a pattern color is repainted in full on every frame of scrolling in iOS 5.

## Shapes

Corners are tight and follow the material. Prints are barely softened (2), sheets and badges slightly (3), bar keys 5, large keys 6, and the bezel is the roundest surface at 9. Thumbnails and the video itself have square corners, like a printed photo and a screen.

Circles appear only in the slider's knob and inside icons. The back button is the classic iOS 5 arrow, pointed on the left. Sections are divided by a stitched seam: a 1.5-point dashed line, 7 on and 4 off, inset 20.

Icons are drawn in code on a 24×24 grid with 2-unit round strokes, or filled where a stroke would be unclear (play, skips, compass). They appear at 28 alone and in the tab bar, and at 20 beside a label.

The app icon is a red glass key with five shrinking bars that form a play triangle, dark and pressed in.

## Components

Tactile but restrained: every control looks pressable, and none asks for attention. Where UIKit has a control, it is used and at most textured.

### Buttons

- **Steel key:** the default for an action. A four-stop gradient (#FFFFFF, #E3E6EA, then #C8CDD4, #DFE3E8) breaks sharply at half height, which makes the gloss. Outline Steel Edge, text Graphite Ink, 14 of padding on each side, icon at 20 before the label.
- **Red key:** the same key switched on, such as "Subscribed" or "Saved". Gradient #F7A59E, #E04A3F, then #C61E13, #E0453A; outline #6E0F08; text Chalk. The label changes together with the color.
- **Pressed:** black at 28% over the key.
- **Bar key:** 30 high in the navigation bar, steel, bold 12. Refresh has an arrow at 20 instead of text, in a key 40 wide.
- **Bare icon:** Chalk, without a key, only on the player. It turns Signal Red while pressed. A soft black shadow (`0 1px 3px` at 90%) is drawn into the icon, so it stays visible on a bright picture.
- `FTSkin` can also draw a graphite key. No screen uses it.

Keys have no disabled style. An action that is not available is hidden, such as the ratings without an account.

### Deck

The controls of a video belong to the player, not to the paper: a dark panel 66 high along the top edge of the details sheet, with the gloss of the tab bar.

- **Channel:** on the left its picture, the name in bold 15 and the subscribers in 12. The whole area opens the channel; the name turns Signal Red while pressed.
- **Keys:** on the right "Subscribe", like, dislike and save, like the keys of a tape deck. They are steel, 44 high and 2 apart, in one black well with corners of 7. An unavailable key is left out and the well gets shorter.
- **Lamp:** 18×4 at the top of every key, dark red when off.
- **On:** the key stays down (darker, with a shadow from the top edge) and its lamp is lit in Signal Red. The key itself never turns red.
- **Width:** the text key fits both of its labels, so pressing it moves nothing.

### Segmented Control

A system control on the Explore (340×30) and Library (260×30) pages, in the navigation bar in place of the title. On the page of a video the same control (340×30) lies on the fabric over a stitched seam and switches the list between related videos and comments. Segments are steel; the chosen one is red with white text.

### Cards

A photo print with its caption, used for videos, channels and playlists.

- **Vertical:** picture above, text below, in the feed grid.
- **Horizontal:** picture on the left, text on the right, 96 high, for related videos.
- **Border:** 6 of print around the picture, with a white highlight along the top edge.
- **Picture:** nothing covers it. A faint gloss lies on its upper half. An old video with black bars baked into its sides is printed in its own format, 4:3, with paper in place of the bars.
- **Text:** the title hangs from the top. The channel and the line of views stand on the lower edge, so they are level in all cards of a row.
- **Length:** bold 12 in Graphite Ink at the right end of the channel's line, where it leaves room for the date. When channel and date come in one long line, it moves to the free line below. Live is white on a Signal Red badge, 17 high.
- **Progress:** a groove 5 high in the print, red as far as the video was watched. It lies under the picture in the grid and under the title in the horizontal card.
- **Playlist:** a pile: two more prints show under the lower edge, 4 apart (2 in the horizontal card).
- **Pressed:** the print is pushed into the fabric. Its shadow goes, 14% black lies over it and a shade falls from its top edge.
- **Loading:** the print is there at once, with Empty Picture in place of the thumbnail.

### Pocket

The last place in a shelf that goes on: a place for a print, sewn into the fabric and slightly sunken, with the red stitched seam 7 inside its edge.

- **Rest:** the steel key "More", 120 wide, in the middle. The whole pocket takes the touch.
- **Loading:** the system's large white spinner in place of the key.
- **Failed:** "Could not load" over the key "Try Again".
- **After:** new cards begin where the pocket was, and it moves to the end. It goes when the shelf is complete.

### Avatars

The square picture of a person or a channel is a small photo print: 3 of white border, a hairline around it and a soft shadow, always straight.

- **Comment:** 36, in a reply 28.
- **Video page:** 42 in a thin dark window of the deck, not a print. Without a picture the window shows the outline of a person.
- **Channel page:** 56 at the top, with the name in bold 19 and the line about the channel in regular 14.
- **Channel card:** the print lies on fabric in place of the thumbnail.

### Comments

A paper tape that comes out of a dark slot under the segmented control, in the list of the video page, so the video goes on playing. The tape leaves 22 of fabric on either side, its edges are slightly shaded, and its end is torn. The slot takes the place of the stitched seam.

- **Comment:** a square avatar of 36, the name in bold 13 with the date in regular 12, the text in regular 14, and below it the likes and "Replies: 21" in 12.
- **Long text:** folded after 8 lines, with "Read more".
- **Replies:** a touch opens them under the comment, on the same piece of the tape, slightly darker, level with the text of the comment, with an avatar of 28. Another touch folds them.
- **Borders:** a tear-off line of dots with punched holes at the edges between comments, a thin line between a comment and its replies.
- **Upright:** while comments are shown only the deck stays under the video, as the title is in the navigation bar.

### Section Heading

Chalk text on fabric over a red stitched seam, both inset 20. The line about a channel at the top of its page is not a heading: regular 14, without the seam, beside the avatar in a row 80 high (32 when there is no avatar).

### Sheets and Lists

The details sheet is Sheet Paper. Settings use the system's grouped table unchanged except for red switches.

### Navigation

- **Navigation bar:** 44 high, smooth silver, with a white line on top and a dark one (#5B616C) below. The title is Graphite Ink.
- **Tab bar:** 49 high, black, with gloss over the upper half (#565C66 to #272B31). The selected icon is Signal Red with a soft red glow behind it.
- **Search:** a system search bar set into the right corner of the silver bar, 220 wide. Recent searches and suggestions open in a popover below it, results on a new page of the same tab.
- **Account and settings:** a system form sheet with a "Done" key, over the page.

### Popovers and Action Sheets

Choices open in a system popover 320 wide with at most 8 rows visible and a checkmark on the current one, scrolled into view. The list of sounds begins with the original and the language of the iPad. Destructive actions are confirmed in a system action sheet. Both point at the control that opened them. Their bars keep the system's look; the silver belongs to the app's own bars.

### Player

The signature surface: black, inside a dark bezel with a thin light edge.

- **Bottom bar:** 49 high, the tab bar's gloss at 90% opacity, holding the current time, slider, total time, sound, subtitles, quality and full screen. A key appears only when there is something to choose: sound needs a video with several languages.
- **Slider:** a 10-point groove, red where played, with a 22-point metal knob.
- **Controls:** lie over black at 35%. They disappear 4 seconds after the last use while playing and stay while paused. A tap brings them back.
- **Waiting and failing:** the system's large white spinner. On failure, a plain sentence and a "Try Again" steel key.

### Television

Shorts have a set of their own: every video is a channel, numbered from 01 at each launch. The page has no navigation bar, because the tab already says "Shorts".

- **Cabinet:** black gloss (#5B616C to #15171A) with corners of 20 and a thin chrome line. It is 932 high upright, 676 on its side and 632 above the comments. The tube is 9 to 16 in a black frame of 11.
- **Panel:** 186 wide, from the top: the red number, the speaker, "Full screen", the keys, the knob. What is used most lies lowest, where the thumb of the hand that holds the iPad reaches it. On its side the television stands at that edge and the comments take the other one. The setting "Controls on the Left" mirrors all of it.
- **Knob:** twelve clicks in a turn, without an end. A touch is one channel forward. While it turns the number runs along, and only letting go loads a channel. Between two clicks the pointer follows the finger at 40%.
- **Noise:** five grey pictures of 240×427 at 20 a second, silent, with greys from 34 to 148. It is shown only while a channel is loading, then the picture comes through in 0.3 s.
- **Green number:** Courier Bold 46 at the top right of the tube while switching, and for 2 s after the picture has come.
- **Full screen:** the picture above a deck with the same keys. Only the key opens it. A touch on the picture pauses, here as on the television, and another one goes on.
- **Failure:** the noise ends, the tube shows the reason and "Try Again", the plate says "No signal". The knob and the swipe go on working. A channel without a picture is tuned again after 12 seconds, and fails after 12 more.

### Updates

The system's own alert asks, with the version as its title, up to eight headings of the changelog as a list, and "Later" and "Update". A second alert shows the progress in the system's bar. The last group of the settings holds the version, "Check for Updates" and the switch for the daily check.

### Motion

Between screens only the system's transitions: push, popover, status bar fade. Three things move by themselves:

- **Splash:** starts to fade as soon as the first screen is ready and takes 0.4 seconds.
- **Television:** the noise while a channel is loading, and the picture that comes through it in 0.3 seconds.
- **Knob:** the pointer settles on its click in 0.12 seconds.

## Do's and Don'ts

### Do:

- **Do** reach for the stock UIKit control first, and texture it through the appearance API if it needs the app's look.
- **Do** take colors from `FTTheme` and surfaces from `FTSkin`.
- **Do** put video cards on Photo Print (#FBFAF6) and longer text on Sheet Paper (#F4F1E9).
- **Do** light everything from above: highlight on the top edge, shadow straight down.
- **Do** draw a new surface once, cache it, and keep it opaque if it scrolls.
- **Do** change the label as well as the color when a key switches on. An icon key changes its VoiceOver label.
- **Do** keep touch areas at 44×44 or more, even when the key drawn is smaller.
- **Do** give every icon-only control a VoiceOver label that follows its state ("Play" or "Pause"), and mark a key that is on as selected.
- **Do** keep the player's controls on the screen while VoiceOver is running.
- **Do** put a changed key back and say so when YouTube refuses the change.
- **Do** say in one plain sentence what is empty or went wrong, with "Try Again" where trying again can help.

### Don't:

- **Don't** use flat iOS 7+ style: thin type, borderless text buttons, flat fills or translucent blur.
- **Don't** borrow the modern YouTube look: rounded thumbnails, pill chips, a flat dark feed or YouTube's own full-page layout of Shorts. Here they are a television.
- **Don't** use brushed aluminium. The bars are smooth silver.
- **Don't** set red text on paper in Signal Red (#FF4A3D); use Oxide Red (#B3170D).
- **Don't** use red for an ordinary action. A key is red only when it is on.
- **Don't** add live shadows, corner masks or transparent layers to the feed grid or the related list.
- **Don't** set the fabric as a table's own background.
- **Don't** restyle the inside of popovers, action sheets or the settings table.
- **Don't** add custom transitions or decorative motion.
