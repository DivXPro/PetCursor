<p align="center"><img src="Artwork/Cat.svg" width="88" alt="PetCursor"></p>
<h1 align="center">PetCursor</h1>
<p align="center"><strong>English</strong> · <a href="README.zh-CN.md">简体中文</a></p>
<p align="center">A desktop cat that chases your mouse, taps the pointer when you click, and curls up when you stop.</p>
<p align="center">
  <a href="https://github.com/DivXPro/PetCursor/releases/latest/download/PetCursor-macOS.zip">Download for macOS</a> ·
  <a href="https://github.com/DivXPro/PetCursor/releases/latest/download/PetCursor-Windows-x64.zip">Download for Windows</a> ·
  <a href="https://github.com/DivXPro/PetCursor/releases">All releases</a>
</p>

![A black cat chases the pointer, turns around, and taps it with a paw](Artwork/Preview/chase.gif)

## Get started

| Platform | Installation | Where to find PetCursor |
| --- | --- | --- |
| macOS 13+ · Apple silicon | Unzip the download, move `PetCursor.app` to Applications, and open it. | Menu bar |
| Windows · x64 | Extract the entire folder. Keep `PetCursor.exe` and `PetCursor.dat` together, then run the executable. | System tray, possibly under hidden icons |

**PetCursor starts without opening a window.** Click the cat icon and choose **打开预览** (Open Preview). Closing the preview keeps the cat on your desktop. The app’s menus are currently in Simplified Chinese.

## Try it

- **Move, then reverse direction.** The cat changes speed and turns to catch up. Pause for a few seconds to see it settle down.
- **Move from text to a link or window edge.** The dot stretches into an I-beam, hand, or resize arrow. Supported shapes morph directly into each other around the click point.
- **Click once.** The paw reaches over the pointer. The overlay lets the click pass through to the app underneath.

Both versions include a black cat and an orange tabby, 16 animations, eight directions, and frame-by-frame playback. On macOS, try dragging the yarn in **互动区** (Playground) or turn on **显示骨骼** (Show Bones) in **精灵图** (Sprite Sheet). The macOS coat selector changes the preview only. On Windows it also changes the desktop cat.

<details>
<summary>See the macOS sprite player</summary>

![An orange tabby stretching with the skeleton overlay, direction controls, and frame strip visible](Artwork/Preview/sheet.png)

</details>

## Cat menu

| Menu item | What it does |
| --- | --- |
| 还原系统光标 / 开启猫咪效果 | Restore the system pointer or bring the cat back. |
| 猫咪音效 | Toggle click and animation sounds. The setting is saved between launches. |
| 开机自启动 | Start PetCursor when you sign in. |
| 检查更新… | Check GitHub Releases and ask before installing a newer version. |
| 自动更新 | Opt in to automatic installation and restart. Off by default. |
| 退出 PetCursor | Restore the system pointer and quit. |

Animations and sounds are bundled for offline use. Update checks contact GitHub. The updater verifies the downloaded archive against the SHA-256 digest from the release. For manual downloads, see [SHA256SUMS](https://github.com/DivXPro/PetCursor/releases/latest/download/SHA256SUMS).

## Build from source

Run these commands from the repository root.

**macOS** · Swift 5.9+ and Xcode command line tools

```sh
swift test
swift build -c release
bash scripts/package-mac.sh
```

**Windows x64** · Cross-compile on Linux with Python 3, FFmpeg, and Zig 0.13.0

```sh
python3 -m pip install --target .build/win ziglang==0.13.0
bash Windows/build.sh
```

The [release workflow](.github/workflows/release.yml) builds both packages when a tag such as `v1.0.0` matches the version in [VERSION](VERSION).

## Credits

Cat animations and sound effects come from [Cat cursor](https://cat-cursor-xi.vercel.app/) by [@bitan_builds](https://x.com/bitan_builds). Rights to those assets remain with their creator.

[Report an issue](https://github.com/DivXPro/PetCursor/issues) · [Build history](https://github.com/DivXPro/PetCursor/actions)
