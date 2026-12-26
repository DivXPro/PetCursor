<p align="center"><img src="Artwork/Cat.svg" width="88" alt="PetCursor"></p>
<h1 align="center">PetCursor</h1>
<p align="center"><a href="README.md">English</a> · <strong>简体中文</strong></p>
<p align="center">移动鼠标，桌面上的猫会追着光标跑。点击时，它伸爪拍一下圆点。停下来一会儿，它就蜷起身睡觉。</p>
<p align="center">
  <a href="https://github.com/DivXPro/PetCursor/releases/latest/download/PetCursor-macOS.zip">下载 macOS 版</a> ·
  <a href="https://github.com/DivXPro/PetCursor/releases/latest/download/PetCursor-Windows-x64.zip">下载 Windows 版</a> ·
  <a href="https://github.com/DivXPro/PetCursor/releases">全部版本</a>
</p>

![黑猫追赶光标、转身并伸爪拍住圆点](Artwork/Preview/chase.gif)

## 安装与启动

| 平台 | 安装方法 | 图标位置 |
| --- | --- | --- |
| macOS 13 及以上 · Intel 或 Apple 芯片 · 支持 Metal | 解压后将 `PetCursor.app` 拖入「应用程序」，然后打开。 | 屏幕顶部菜单栏 |
| Windows · x64 | 完整解压文件夹，保留同一目录下的 `PetCursor.exe` 和 `PetCursor.dat`，双击运行 `PetCursor.exe`。 | 任务栏系统托盘，图标可能收在隐藏区域 |

**启动后默认不弹窗。** 双击猫头图标可直接打开预览。单击打开菜单，选择「选择宠物」切换桌面宠物，或选择「打开预览」查看动作。关闭预览后，宠物继续跟随光标。系统显示语言为中文时，菜单使用简体中文，其他语言使用英文。

## 试试这些动作

- **快速移动再反向。** 猫咪会随鼠标速度调整步伐和间距，转身追上光标。停留几秒，就能看到它坐下、趴卧和入睡。
- **调整圆点。** 打开预览，点击顶部色块选色，拖动滑杆调整大小。旁边的圆点显示实际尺寸，设置自动保存。点击“重置”可恢复默认黑色和大小。
- **从文字移到链接或窗口边缘。** 圆点会拉伸成文本光标、手形或调整大小箭头。不同形状围绕实际点击位置直接变形。
- **单击鼠标。** 猫爪会盖住光标，点击仍会传递给下方的应用。

## 宠物与动作

可选黑猫、橘猫、奶牛猫、三花猫、暹罗猫、灰虎斑、赤狐、白兔、棕熊、小狗、圣诞猫和青蛙。菜单和预览中的选择同步生效，下次启动时自动恢复。

![12 种宠物的行走动作](Artwork/Preview/pets.png)

两个平台都支持 16 种动作、8 个方向和逐帧播放。macOS 版还可以在「互动区」拖动毛线球，或在「精灵图」中打开「显示骨骼」。

<details>
<summary>查看 macOS 精灵图播放器</summary>

![橘猫伸展时的骨骼、方向控制和逐帧缩略图](Artwork/Preview/sheet.png)

</details>

## 猫头菜单

| 菜单项 | 功能 |
| --- | --- |
| 还原系统光标 / 开启宠物效果 | 暂时恢复系统鼠标，或重新开启宠物跟随。 |
| 选择宠物 | 切换桌面和预览中的宠物。 |
| 打开预览 | 查看动作和逐帧预览。 |
| 宠物音效 | 开关点击和动作音效，下次启动时沿用上次设置。 |
| 开机自启动 | 登录系统后自动运行 PetCursor。 |
| 检查更新… | 查询 GitHub Releases，发现新版后由你决定是否安装。 |
| 自动更新 | 默认关闭。开启后，发现新版会自动安装并重启应用。 |
| 退出 PetCursor | 恢复系统光标并退出程序。 |

动画和音效都随应用打包，可离线使用。检查更新时会连接 GitHub，安装前会核对下载包的 SHA-256 摘要。手动下载时可以对照 [SHA256SUMS](https://github.com/DivXPro/PetCursor/releases/latest/download/SHA256SUMS) 校验文件。

## 从源码构建

在仓库根目录运行以下命令。

**macOS** · 需要 Swift 5.9 及以上版本和 Xcode 命令行工具

```sh
swift test
bash scripts/package-mac.sh
```

macOS 安装包内的通用应用可在 Intel 和 Apple 芯片上原生运行，包含 x86_64 和 arm64 两种架构。

**Windows x64** · 在 Linux 上使用 Python 3、FFmpeg 和 Zig 0.13.0 交叉编译

```sh
python3 -m pip install --target .build/win ziglang==0.13.0
bash Windows/build.sh
```

推送与 [VERSION](VERSION) 一致的版本标签（如 `v1.0.0`）后，[GitHub Actions](.github/workflows/release.yml) 会自动构建并发布两个平台的安装包。

macOS 使用 Metal 实时绘制宠物。Windows 使用 Direct3D 11，硬件加速不可用时使用 WARP 软件渲染。修改骨骼或动作后，在 macOS 运行 `bash scripts/rig-data.sh` 重新生成 Windows 动画数据。

## 素材来源

宠物造型、动作和渲染代码改编自 [brocketdesign/cat-cursor](https://github.com/brocketdesign/cat-cursor/tree/6c4a85cf945ceb73bed632f1c0c596e6c654696a)。原仓库未声明再分发许可。

猫咪动画与音效来自 [@bitan_builds](https://x.com/bitan_builds) 的 [Cat cursor](https://cat-cursor-xi.vercel.app/)，相关素材权利归原作者所有。

[反馈问题](https://github.com/DivXPro/PetCursor/issues) · [查看构建记录](https://github.com/DivXPro/PetCursor/actions)
