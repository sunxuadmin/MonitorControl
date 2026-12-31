<img src=".github/Icon-cropped.png" width="200" alt="App icon" align="left"/>

<div>
<h3>MonitorControl</h3>
<p>Controls your external display brightness and volume and shows native OSD.
Use menubar extra sliders or the keyboard, including native Apple keys!</p>
<a href="https://github.com/MonitorControl/MonitorControl/releases"><img src=".github/macos_badge_noborder.png" width="175" alt="Download for macOS"/></a>
</div>

<br/><br/>

<div align="center">
<a href="https://github.com/MonitorControl/MonitorControl/releases"><img src="https://img.shields.io/github/downloads/MonitorControl/MonitorControl/total.svg?style=flat" alt="downloads"/></a>
<a href="https://github.com/MonitorControl/MonitorControl/releases"><img src="https://img.shields.io/github/release-pre/MonitorControl/MonitorControl.svg?style=flat" alt="latest version"/></a>
<a href="https://github.com/MonitorControl/MonitorControl/blob/master/License.txt"><img src="https://img.shields.io/github/license/MonitorControl/MonitorControl.svg?style=flat" alt="license"/></a>
<a href="https://github.com/MonitorControl/MonitorControl"><img src="https://img.shields.io/badge/platform-macOS-blue.svg?style=flat" alt="platform"/></a>

<br/>
<br/>

<img src=".github/screenshot.png" width="824" alt="Screenshot"/><br/>

</div>

<hr>

## Download

Go to [Releases](https://github.com/MonitorControl/MonitorControl/releases) and download the latest `.dmg`, or you can install via Homebrew:
```shell
brew install --cask monitorcontrol
```

## Major features

- Control your display's brightness, volume and contrast!
- Shows native OSD for brightness and volume.
- Supports multiple protocols to adjust brightness: DDC for external displays (brightness, contrast, volume), native Apple protocol for Apple and built-in displays, Gamma table control for software dimming, shade control for AirPlay, Sidecar and Display Link devices and other virtual screens.
- Supports smooth brightness transitions.
- Seamlessly combined hardware and software dimming extends dimming beyond the minimum brightness available on your display.
- Synchronize brightness from built-in and Apple screens - replicate Ambient light sensor and touch bar induced changes to a non-Apple external display!
- Sync up all your displays using a single slider or keyboard shortcuts.
- Allows dimming to full black.
- Support for custom keyboard shortcuts as well as standard brightness and media keys on Apple keyboards.
- Dozens of customization options to tweak the inner workings of the app to suit your hardware and needs (don't forget to enable `Show advanced settings` in app Settings).
- Simple, unobtrusive UI to blend in to the general aesthetics of macOS.
- Completely FREE.

For additional features, more advanced brightness control with XDR/HDR brightness upscaling and support for more Mac models and displays, check out [BetterDisplay](https://github.com/waydabber/BetterDisplay#readme)!

### Screenshots (Settings)

<div align="center">
<img src=".github/pref_1.png" width="392" alt="Screenshot"/>
<img src=".github/pref_2.png" width="392" alt="Screenshot"/>
<img src=".github/pref_3.png" width="392" alt="Screenshot"/>
<img src=".github/pref_4.png" width="392" alt="Screenshot"/>
</div>

## How to install and use the app

1. [Download the app](https://github.com/MonitorControl/MonitorControl/releases)
2. Copy the MonitorControl app file from the .dmg file to your Applications folder
3. Click on the `MonitorControl` app
4. Add the app to `Accessibility` under `System Settings` » `Privacy & Security` as prompted (this is required only if you wish to use the native Apple keyboard brightness and media keys - if this is not the case, you can safely skip this step).
5. Use your keyboard or the sliders in the app menu (a brightness symbol in the macOS menubar as shown on the screenshot above) to control your displays.
6. Open `Settings…` for customization options (enable `Show advanced settings` for even more options).
7. You can set up custom keyboard shortcuts under the `Keyboard` in Settings (the app uses Apple media keys by default).
8. If you have any questions, go to [Discussions](https://github.com/MonitorControl/MonitorControl/discussions)!

### Follow the MacBook's ambient light sensor

1. In macOS `System Settings` » `Displays`, select the built-in display and turn on `Automatically adjust brightness`.
2. With the MacBook lid open, set a comfortable starting brightness for each display using its own slider.
3. In MonitorControl `Settings…` » `General`, enable `Sync brightness changes from Built-in and Apple displays`.

To check the setup, move the built-in display's brightness slider in macOS slightly. The external display should brighten or dim with it. The two sliders can start at different percentages because MonitorControl applies the change to the external display's current level. Keep MonitorControl running so it can follow automatic adjustments as the room lighting changes.

### macOS compatibility

| MonitorControl version | macOS version     |
| ---------------------- | ----------------- |
| v4.x                   | Catalina 10.15*   |
| v3.1.1                 | Mojave 10.14      |
| v2.1.0                 | Sierra 10.12      |

_\* Some features are limited on Catalina. Full functionality requires macOS 11 Big Sur or newer. macOS 10.14 Mojave is unofficially supported starting with v4.0.1._

For macOS 27 Golden Gate compatibility [v4.4.0 or newer](https://github.com/MonitorControl/MonitorControl/releases) is required!

Please note that current versions have limited native macOS OSD support on macOS Tahoe - although the Control Center brightness or volume OSD appears, the OSD percentage value will not show or update.

### Supported displays

- Most modern LCD displays from all major manufacturers supported implemented DDC/CI protocol via USB-C, DisplayPort, HDMI, DVI or VGA to allow for hardware backlight and volume control.
- Apple displays and built-in displays are supported using native protocols.
- LCD and LED Televisions usually do not implement DDC, these are supported using software alternatives to dim the image.
- DisplayLink, Airplay, Sidecar and other virtual screens are supported via shade (overlay) control.

Notable exceptions for hardware control compatibility:

- DDC control using the built-in HDMI port of the 2018 Intel Mac mini, the built-in HDMI port of all M1 Macs (MacBook Pro 14" and 16", Mac Mini, Mac Studio) and the built-in HDMI port of the entry level M2 Mac mini are not supported. Use USB-C instead or get [BetterDisplay](https://betterdisplay.pro) for full DDC control over HDMI with these Macs as well for free. Software-only dimming is still available for these connections.
- Some displays (notably EIZO) use MCCS over USB or an entirely custom protocol for control. These displays are supported with software dimming only.
- DisplayLink docks and dongles do not allow for DDC control on Macs, only software dimming is available for these connections.

## Software volume (fork)

This fork adds software volume for HDMI / DisplayPort display audio when macOS cannot change the device volume and DDC volume is unavailable or ineffective. Brightness control is unchanged.

### How it works

On macOS 14.2 or newer, MonitorControl can create a Core Audio process tap, mute the original system output, and replay the same audio to the current HDMI/DisplayPort device after applying gain. At 100% and unmuted, the tap is torn down so playback stays as close as possible to the original bit-transparent path. Volume keys, the mute key, the menu-bar slider, and the macOS volume OSD all use this path while that device is the default output. Level and mute are stored per display and restored after restart, sleep/wake, and reconnect.

Software volume is enabled per display in **Settings… » Displays**. The default is on when hardware/DDC volume is unavailable. If a display still reports DDC volume but the speakers do not change, turn **Software volume** on for that display. Turn it off to keep the original DDC volume path.

### 软件音量（本 Fork）

当 HDMI / DisplayPort 显示器音频无法用系统音量或 DDC 调节时，本 Fork 会在软件里衰减输出音量。亮度控制保持不变。

工作方式：在 macOS 14.2 及以上，MonitorControl 使用 Core Audio process tap 截获系统输出，在源头静音后按当前增益重新播放到当前 HDMI/DisplayPort 设备。音量为 100% 且未静音时会拆除 tap，尽量保持原始音质。该设备作为默认输出时，音量键、静音键、菜单栏滑杆和系统音量 OSD 都会走这条路径。音量和静音会按显示器保存，重启、睡眠唤醒、重新连接后仍会恢复。

请在 **设置… » 显示器** 中为对应显示器打开或关闭 **软件音量 / Software volume**。当硬件/DDC 音量不可用时默认开启。如果显示器仍报告 DDC 音量但扬声器没有变化，请手动打开该开关。关闭后会回到原来的 DDC 音量路径。

安装未公证构建：把 `MonitorControl.app` 放到应用程序文件夹后，右键选择打开；如仍被 Gatekeeper 拦截，可执行 `xattr -dr com.apple.quarantine /Applications/MonitorControl.app`。首次调节低于 100% 的音量时，请允许“系统音频录制 / System Audio Recording”。如果 BetterDisplay 的 software audio 也在运行，请只保留其中一个，否则可能出现重复衰减或无声。

已知限制：需要 macOS 14.2+；运行 tap 时菜单栏可能出现系统录音指示；从 100% 第一次下调时可能有极短的原始音量；本功能会改变系统输出音频路径，不适合同时叠加其他软件音量工具。

## Contributing to the project

- If you want, you can fork the code, make improvements and submit a pull request to improve the app. Accepting a PR is solely in the hands of the maintainer - before making fundamental changes expecting it to be accepted, please consult the maintainer of the project!

## How to build

### Required

- Xcode
- [Swiftlint](https://github.com/realm/SwiftLint)
- [SwiftFormat](https://github.com/nicklockwood/SwiftFormat)
- [BartyCrouch](https://github.com/Flinesoft/BartyCrouch) (for updating localizations)

### Build steps

- Clone the project via this Terminal command:

```sh
git clone https://github.com/MonitorControl/MonitorControl.git
```

- If you want to clone one of the branches, add `--single-branch --branch [branchname]` after the `clone` option.
- You're all set! Now open the `MonitorControl.xcodeproj` with Xcode! The dependencies will automatically get downloaded once you open the project. If they don't: `File > Packages > Resolve Package Versions`

### Third party dependencies

- [MediaKeyTap](https://github.com/MonitorControl/MediaKeyTap)
- [Settings](https://github.com/sindresorhus/Settings)
- [SimplyCoreAudio](https://github.com/rnine/SimplyCoreAudio)
- [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts)
- [Sparkle](https://github.com/sparkle-project/Sparkle)

## Credits

- This repository is a fork of [MonitorControl/MonitorControl](https://github.com/MonitorControl/MonitorControl). Original MIT copyright is retained.
- [@waydabber](https://github.com/waydabber), maintainer, developer of [BetterDisplay](https://github.com/waydabber/BetterDisplay#readme).
- [@the0neyouseek](https://github.com/the0neyouseek) - honorary maintainer
- [@JoniVR](https://github.com/JoniVR) - honorary maintainer
- [@alin23](https://github.com/alin23) - spearheaded M1 DDC support, developer of [Lunar](https://lunar.fyi)
- [@mathew-kurian](https://github.com/mathew-kurian/) (original developer)
- [@Tyilo](https://github.com/Tyilo/) (fork)
- [@Bensge](https://github.com/Bensge/) - (used some code from his project [NativeDisplayBrightness](https://github.com/Bensge/NativeDisplayBrightness))
- [@nhurden](https://github.com/nhurden/) (for the original MediaKeyTap)
- [@kfix](https://github.com/kfix/ddcctl) (for ddcctl)
- [@reitermarkus](https://github.com/reitermarkus) (for Intel DDC support)
- [javierocasio](https://www.deviantart.com/javierocasio) (app icon background)
