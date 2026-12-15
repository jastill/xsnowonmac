# XSnowOnMac

Let it snow on your Mac desktop. XSnowOnMac is a small native macOS app in
the spirit of the classic X11 program [xsnow](https://sourceforge.net/projects/xsnow/):
snowflakes drift down over your screen, the wind picks up now and then,
Santa flies past with his reindeer, and snow piles up on the bottom of the
screen and on top of your windows.

Everything is click-through, so you can keep working while it snows.

## Features

- Falling snow, from small soft flakes to big six-armed crystals
- Gentle breezes and sudden gusts of wind
- Santa's sleigh and reindeer flying across the screen, with a sparkle trail
- Snowy Christmas trees with twinkling lights along the bottom of the screen
- Snow that piles up on the ground and on the top edges of app windows.
  Move or close a window and its snow tumbles off.
- Desktop mode: snow falls behind your windows, on the desktop only
- Works across multiple displays and all Spaces
- Blow all the snow away with a storm-force gust, by hand or automatically
  when the ground fills up
- A settings window to tune the amount, fall speed, flake size, wind
  strength, pile depth, how often Santa visits and tree size
- Lives in the menu bar (❄︎), no Dock icon

## Requirements

- macOS 13 Ventura or later (Apple silicon or Intel)
- Xcode, or just the Command Line Tools: `xcode-select --install`

## Download

The easiest way to get it is the signed .dmg on the
[Releases page](https://github.com/jastill/xsnowonmac/releases): open it and
drag XSnowOnMac to Applications. How releases are made is in
[RELEASING.md](RELEASING.md).

## Build and run

```bash
git clone https://github.com/jastill/xsnowonmac.git
cd xsnowonmac
./build-app.sh
open build/XSnowOnMac.app
```

For a quick try without making an app bundle:

```bash
swift run -c release
```

Press Ctrl-C in the terminal to stop it, or use **Quit** in the ❄︎ menu.

To keep it, drag `build/XSnowOnMac.app` into `/Applications`. To start it
when you log in, add it under **System Settings > General > Login Items**.

## Settings and shortcuts

The settings window opens the first time you run the app. To get it back:

- press **⌃⌥⌘S** (Control-Option-Command-S) from anywhere,
- open the app again (double-click it in Finder, or `open build/XSnowOnMac.app`), or
- choose **Settings…** from the ❄︎ menu.

On a crowded menu bar the ❄︎ icon can end up hidden behind the camera
notch, so the shortcut and reopening always work. The settings window
also has **Quit**.

Press **⌃⌥⌘B** from anywhere to blow the snow away. Turn on **Blow away
automatically when the ground is full** to have it happen on its own
whenever the snow reaches the ground depth you set.

## Menu

Click ❄︎ in the menu bar to:

| Item | What it does |
| --- | --- |
| Snowing | Start or stop the snowfall (flakes already falling finish their fall) |
| Amount of Snow | Light, Medium, Heavy or Blizzard |
| Wind | Turn wind and gusts on or off |
| Santa | Let Santa fly past every minute or two |
| Trees | Show the trees along the bottom of each screen |
| Snow on the Ground | Let snow pile up at the bottom of the screen |
| Snow on Windows | Let snow settle on top of app windows |
| Behind Windows (Desktop Mode) | Draw the snow behind all windows, like xsnow on X11 |
| Blow Snow Away | A big gust lifts every pile and blows it off the screen |
| Send Santa Now | For the impatient |
| Clear Snow | Remove all the snow that has piled up, instantly |
| Settings… | Open the settings window |

Settings are remembered between launches.

## How it works

Each display gets a borderless, transparent, click-through window that is
redrawn 30 times a second. To let snow settle on windows, the app reads the
position of other apps' windows with `CGWindowListCopyWindowInfo`. Window
positions are available without any extra permission, so the app never asks
for Screen Recording access.

All the artwork (flakes, trees, Santa and reindeer) is original vector
drawing in `Sources/XSnowOnMac/Art.swift`; no images or code were copied
from xsnow. The app icon is original too: `Icon/AppIcon.svg` is the source,
and `python3 Icon/make-icns.py` (needs `pip install cairosvg`) turns it into
the `Icon/AppIcon.icns` that `build-app.sh` puts in the app.

## Credits

Inspired by xsnow, originally written by Rick Jansen and now maintained by
Willem Vermin. xsnow is GPL licensed; this is an independent reimplementation
for macOS.
