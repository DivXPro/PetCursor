<p align="center"><img src="Artwork/Cat.svg" width="88" alt="PetCursor"></p>
<h1 align="center">PetCursor</h1>
<p align="center"><strong>English</strong> · <a href="README.zh-CN.md">简体中文</a></p>
<p align="center">A desktop pet that chases your mouse, taps the pointer when you click, and curls up when you stop.</p>
<p align="center">
  <a href="https://github.com/DivXPro/PetCursor/releases/latest/download/PetCursor-macOS.zip">Download for macOS</a> ·
  <a href="https://github.com/DivXPro/PetCursor/releases/latest/download/PetCursor-Windows-x64.zip">Download for Windows</a> ·
  <a href="https://github.com/DivXPro/PetCursor/releases">All releases</a>
</p>

![A black cat chases the pointer, turns around, and taps it with a paw](Artwork/Preview/chase.gif)

## Get started

| Platform | Installation | Where to find PetCursor |
| --- | --- | --- |
| macOS 13+ · Intel or Apple silicon · Metal | Unzip the download, move `PetCursor.app` to Applications, and open it. | Menu bar |
| Windows · x64 | Extract the entire folder. Keep `PetCursor.exe` and `PetCursor.dat` together, then run the executable. | System tray, possibly under hidden icons |

**PetCursor starts without opening a window.** Double-click the cat icon to open the preview. Single-click for the menu and select **Choose Pet** to switch pets or **Open Preview** to explore the animations. Closing the preview keeps your pet on the desktop. Menus use Simplified Chinese when your system display language is Chinese and English otherwise.

## Try it

- **Move, then reverse direction.** The cat changes speed and turns to catch up. Pause for a few seconds to see it settle down.
- **Customize the dot.** Open Preview, click the color swatch, and drag the size slider. The sample shows the actual size. Changes are saved automatically. Reset restores the original black dot and size.
- **Move from text to a link or window edge.** The dot stretches into an I-beam, hand, or resize arrow. Supported shapes morph directly into each other around the click point.
- **Click once.** The paw reaches over the pointer. The overlay lets the click pass through to the app underneath.

## Pets and animations

Choose from Black Cat, Tabby, Tuxedo, Calico, Siamese, Smoke, Fox, Bunny, Bear, Puppy, Santa Cat, and Frog. Your choice applies to both the desktop and preview and is saved between launches.

![All 12 pets in the same walking pose](Artwork/Preview/pets.png)

Explore 16 animations in eight directions, one frame at a time. On macOS, drag the yarn in **Play** or turn on **Bones** in **Sheet**.

<details>
<summary>See the macOS sprite player</summary>

![An orange tabby stretching with the skeleton overlay, direction controls, and frame strip visible](Artwork/Preview/sheet.png)

</details>

## Cat menu

| Menu item | What it does |
| --- | --- |
| Restore System Cursor / Enable Pet Effects | Restore the system pointer or bring your pet back. |
| Choose Pet | Switch pets on the desktop and in the preview. |
| Open Preview | Browse animations and inspect individual frames. |
| Pet Sounds | Toggle click and animation sounds. The setting is saved between launches. |
| Launch at Login | Start PetCursor when you sign in. |
| Check for Updates… | Check GitHub Releases and ask before installing a newer version. |
| Automatic Updates | Opt in to automatic installation and restart. Off by default. |
| Quit PetCursor | Restore the system pointer and quit. |

Animations and sounds are bundled for offline use. Update checks contact GitHub. The updater verifies the downloaded archive against the SHA-256 digest from the release. For manual downloads, see [SHA256SUMS](https://github.com/DivXPro/PetCursor/releases/latest/download/SHA256SUMS).

## Build from source

Run these commands from the repository root.

**macOS** · Swift 5.9+ and Xcode command line tools

```sh
swift test
bash scripts/package-mac.sh
```

The macOS archive contains one universal app with native x86_64 and arm64 binaries.

**Windows x64** · Cross-compile on Linux with Python 3, FFmpeg, and Zig 0.13.0

```sh
python3 -m pip install --target .build/win ziglang==0.13.0
bash Windows/build.sh
```

The [release workflow](.github/workflows/release.yml) builds both packages when a tag such as `v1.0.0` matches the version in [VERSION](VERSION).

macOS renders pets with Metal. Windows uses Direct3D 11 with a WARP software fallback. After changing the rig or poses, run `bash scripts/rig-data.sh` on macOS to regenerate the Windows animation data.

## Credits

The pet designs, poses, and rendering code are adapted from [brocketdesign/cat-cursor](https://github.com/brocketdesign/cat-cursor/tree/6c4a85cf945ceb73bed632f1c0c596e6c654696a). The upstream repository does not specify a redistribution license.

Cat animations and sound effects come from [Cat cursor](https://cat-cursor-xi.vercel.app/) by [@bitan_builds](https://x.com/bitan_builds). Rights to those assets remain with their creator.

[Report an issue](https://github.com/DivXPro/PetCursor/issues) · [Build history](https://github.com/DivXPro/PetCursor/actions)
