# PixelOS 16

A **PixelOS / LineageOS** inspired Quick Settings Control Center & Taptic Engine haptics tweak for jailbroken iOS (**iOS 14 – 16+**, `arm64`, **Rootful & Rootless**). Icons are decoupled into a separate theme package with no SnowBoard dependency required.

## Features
- **Inverted Monochrome QS Tiles**: All Quick Settings tiles cleanly invert from gray background + white icon (off) to white background + black icon (on), matching the Torch tile.
- **Circular QS & Volume HUD Sliders**: Pill rounding applied across both QS Brightness & Volume sliders and the hardware Volume HUD sidebar with `kCACornerCurveCircular` (no squircle double-drawing).
- **QS Header**: Clean date/day header with Settings shortcut that fades out as closing begins.
- **Taptic Engine Haptics**: Pull detent, tile toggle feedback, 5% slider step ticks, SpringBoard taps, page dots, and lock/unlock pulse.
- **Lightweight**: Bundled wallpapers and SnowBoard icons are excluded to keep package size tiny.

## Installation (Sileo / Zebra / Filza)
Add the unified repo in **Sileo**, **Zebra**, or **Cydia**:
```
https://zero-ahmed.github.io/repo/
```
Or download the `.deb` matching your jailbreak from [Releases](https://github.com/zero-ahmed/PixelOS16/releases):
- **Rootless** (Dopamine, palera1n rootless, nathanlr): `com.zeroahmed.pixelos16_1.0.0_iphoneos-arm64.deb`
- **Rootful** (palera1n rootful, checkra1n, unc0ver): `com.zeroahmed.pixelos16_1.0.0_iphoneos-arm.deb`

## Building from Source (Theos)
```sh
./build_releases.sh
```

## Support / Donations
I'm not taking any donations for open-source stuff — I'm only available for hire. If you still want to donate, please donate to Gaza 🇵🇸
