# TV Manager for Android TV

A Windows desktop toolkit for managing Android-based smart TVs over ADB. No root, no USB stick, no reaching behind a wall-mounted TV.

Built while turning a Hisense VIDAA (Android 11, 32-bit) into something usable: install APKs, read device info, set wallpapers, disable bloatware, use the TV as a remote target, and clean up installed apps — all from one window.

![install](docs/screenshots/01-install.png)

## Features

| Tab | What it does |
| --- | --- |
| Install | Drag & drop APKs for batch install; translates failures (wrong ABI, signature mismatch, no space) |
| Device info | Brand, model, device, board, OS, CPU ABI, serial, resolution, DPI, RAM, storage, package count, current launcher, LAN IP |
| Wallpaper | Pick an image, auto-crop to the TV's real resolution, apply instantly; supports rotation with interval; can disable wallpaper |
| Desktop & bloat | Switch between custom launcher and stock launcher; disable / restore 8 common ad & telemetry packages with real checkbox state |
| Remote & capture | D-pad, OK, back, home, menu, recents, volume, mute, play/pause, restart launcher, screenshot to PC |
| Uninstall | Name / package / size / install time / source columns; marks apps installed by this tool; uninstall or disable |

Headless mode is available for scripting: `-Info`, `-Wallpaper`, `-SetHome`, `-StartTab`.

## Requirements

- Windows 10 / 11 (Windows PowerShell 5.1 is enough)
- `adb.exe` — put it next to the script, or install Android SDK platform-tools
- `aapt.exe` (optional) — used to read real app labels from APKs
- TV and PC on the same LAN, ADB / network debugging enabled on the TV

## Quick start

1. Enable ADB debugging on the TV, note its IP.
2. Create `tvip.txt` in this folder containing e.g. `192.168.1.50:5555`.
3. Double-click `打开装机助手.cmd` (opens a GUI, no console window).
4. Accept the "Allow USB debugging" prompt on the TV (check "always allow").
5. The status turns green — you're connected.

Drag an `.apk` onto `拖进来就装.cmd` for the fastest one-shot install.

## How it works

Everything is plain `adb`:

```bash
adb connect <ip>:5555
adb install -r app.apk
adb shell pm list packages -3 -f
adb shell du -sk <install-dir>
adb shell "dumpsys package | grep -E '^  Package \[|firstInstallTime'"
aapt dump badging app.apk | grep application-label
```

Wallpaper writing goes through the launcher's own content provider, because pushing directly into
`/sdcard/Android/data/<pkg>/files/` changes the owner to `shell` and the app can no longer read it:

```bash
adb shell content write --uri content://com.gathin.tvhome.theme/wallpaper.jpg < /data/local/tmp/wp.jpg
adb shell am force-stop com.gathin.tvhome
adb shell am start -n com.gathin.tvhome/.MainActivity
```

## Compatibility

| Device | Result |
| --- | --- |
| Hisense VIDAA (T963D4, Android 11, armeabi-v7a) | All features verified |
| Other Android TV (7+) | Install / info / remote / uninstall generally work; wallpaper and bloat list depend on the launcher and package names |
| Tizen / webOS / native VIDAA | Not supported — no ADB |

The bloatware list is specific to Hisense VIDAA. Edit `$script:BloatList` to adapt it.

## Privacy

All traffic is local `adb` to your own TV. The tool never phones home. Local files: `tvip.txt`, `安装记录.tsv` (install history), `应用名称缓存.tsv` (app label cache). Screenshots in this repo have the real LAN IP masked.

## Disclaimer

For devices you own or are authorized to manage only. This project ships no media sources, no piracy helpers and no DRM circumvention. Use at your own risk.

## License

MIT
