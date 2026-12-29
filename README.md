# 辰光时钟 · Chenguang Clock

一个用 Flutter 写的横屏桌面时钟 App：把旧手机横过来放在桌上，就是一盏会看天气、会报预警、能换表盘的电子钟。

> 纯本地 + 公开接口，无账号、无广告、无内购。个人开发，源码开源。

*A landscape desk clock built with Flutter: put an old phone on its side and it becomes a clock that shows weather, warns about severe weather, and lets you swap clock faces.*

> *Local-first with public APIs only. No accounts, no ads, no in-app purchases. Built by one developer, source open.*

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Latest release](https://img.shields.io/github/v/release/junioriasla283-glitch/chenguang-clock?label=release)](https://github.com/junioriasla283-glitch/chenguang-clock/releases)
[![Flutter](https://img.shields.io/badge/Flutter-3.50.x-02569B?logo=flutter)](https://flutter.dev)

## 下载安装 / Download

不想自己编译？直接装现成的包（Android 7.0+，arm64）：

- 最新版安装包：[chenguang-clock-2.16.12-b185-arm64.apk](https://github.com/junioriasla283-glitch/chenguang-clock/releases/download/v2.16.12/chenguang-clock-2.16.12-b185-arm64.apk)（22 MB，debug 证书，可直接覆盖安装）
- 全部版本：[Releases](https://github.com/junioriasla283-glitch/chenguang-clock/releases)

*Don't want to build it yourself? Grab the prebuilt APK (Android 7.0+, arm64):*

- *Latest APK: [chenguang-clock-2.16.12-b185-arm64.apk](https://github.com/junioriasla283-glitch/chenguang-clock/releases/download/v2.16.12/chenguang-clock-2.16.12-b185-arm64.apk) (22 MB, debug-signed, installs over older versions)*
- *All versions: [Releases](https://github.com/junioriasla283-glitch/chenguang-clock/releases)*

## 截图 / Screenshots

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/settings-appearance.jpg" alt="外观模式设置"><br><sub>设置 · 外观模式：跟随系统 / 纯黑 OLED / 日间高对比<br>Settings · appearance: follow system, pure-black OLED, high-contrast daytime</sub></td>
    <td width="50%"><img src="docs/screenshots/settings-color-flow.jpg" alt="色彩流光设置"><br><sub>设置 · 色彩流光：RGB 彩虹流光与呼吸/幻彩/烟雾三种动效<br>Settings · color flow: RGB gradient with breathing, flowing and smoky modes</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/settings-weather.jpg" alt="天气与预警设置"><br><sub>设置 · 天气与预警：自动定位、每 3 小时刷新、图标动效<br>Settings · weather &amp; alerts: auto location, refresh every 3 h, animated icons</sub></td>
    <td width="50%"><img src="docs/screenshots/settings-general-update.jpg" alt="通用与检查更新"><br><sub>设置 · 通用与更新：语言切换、关于、检查更新<br>Settings · general &amp; update: language, about, check for updates</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/settings-language.jpg" alt="界面语言选择"><br><sub>界面语言：简体中文 / 繁中 / English / 日本語 / 한국어等 8 种<br>Languages: 8 options including Simplified/Traditional Chinese, English, Japanese, Korean</sub></td>
    <td width="50%"></td>
  </tr>
</table>

## 界面预览 / Screenshots

真机横屏截图（辰光时钟 2.16 系列）。主页顶部天气行里的城市名已裁掉，避免暴露截图者的所在地：

*Real screenshots on a phone held sideways (Chenguang Clock 2.16 series). The city name in the weather row was cropped to avoid revealing where the screenshot was taken:*

<img src="docs/screenshots/home-landscape.jpg" width="900">

横屏主页：彩虹流光大字时间、星期、农历与日期，背景是天气动态壁纸<br>
*Landscape home screen: rainbow-flow digits, weekday, lunar and solar dates, with a weather video wallpaper*

| 倒计时 | 秒表 | 世界时钟 |
| --- | --- | --- |
| <img src="docs/screenshots/timer-countdown.jpg" width="340"> | <img src="docs/screenshots/timer-stopwatch.jpg" width="340"> | <img src="docs/screenshots/world-clock.jpg" width="340"> |
| 5 / 15 / 25 / 45 分钟预设 + 自定义，主界面左右滑动切换<br>*5/15/25/45-minute presets plus custom; swipe sideways to switch* | 正计时秒表，向右滑动返回<br>*Stopwatch, swipe right to go back* | 主时区 + 副时区双卡，带 UTC 偏移和昼夜图标<br>*Dual-zone world clock with UTC offsets and day/night icons* |

设置页各分区 / *Settings sections:*

| 外观与核心保护 | 全局色彩与流光 |
| --- | --- |
| <img src="docs/screenshots/settings-appearance.jpg" width="520"> | <img src="docs/screenshots/settings-colorflow.jpg" width="520"> |
| 跟随系统 / 纯红夜视 / 极致省电<br>*Appearance, red night mode, extreme power saving* | 彩虹流光、呼吸节奏、字体黑色外阴影<br>*Rainbow flow, breathing rhythm, text shadow* |

| 天气与预警 | 通用、语言与检查更新 |
| --- | --- |
| <img src="docs/screenshots/settings-weather.jpg" width="520"> | <img src="docs/screenshots/settings-general.jpg" width="520"> |
| 自动定位、每 3 小时刷新、无后台轮询<br>*Auto location, refresh every 3h, no background polling* | 8 种语言、应用内更新入口<br>*8 languages, in-app update entry* |

<img src="docs/screenshots/dialog-language.jpg" width="900">

切换界面语言（简体中文 / 繁體中文 / English / 日本語 / 한국어 / Español / Français / Deutsch）<br>
*Switching UI language (8 languages available)*

## 功能 / Features

| 中文 | English |
| --- | --- |
| **横屏桌面时钟**：大字时间、日期、星期、农历，手机横放即用，也支持竖屏。 | **Landscape desk clock**: big time, date, weekday and lunar date. Lies flat on its side, portrait also works. |
| **天气与预警**：当前实况、今明预报、逐小时曲线，中国气象局灾害预警；数据来自 UAPI / Open-Meteo / 中国气象局公开数据。 | **Weather & alerts**: current conditions, today/tomorrow forecast, hourly curve, CMA severe-weather alerts. Data from UAPI / Open-Meteo / CMA public endpoints. |
| **天气动态壁纸**：按天气类型在线拉取短视频素材做背景（素材托管在云端，仓库里不带，省体积）。 | **Weather video wallpaper**: downloads short clips per weather type as the background (hosted remotely, not shipped in the repo, keeps it small). |
| **多套表盘与流光配色**：模拟表盘、数字表盘、多种字体与配色，流光滑块调色。 | **Clock faces & color themes**: analog and digital faces, several fonts and palettes, adjustable color sliders. |
| **手势**：左边缘上下滑调亮度、右边缘调音量、中间横滑切换表盘，右侧下滑拉通知栏不会被抢。 | **Gestures**: swipe the left edge for brightness, right edge for volume, middle to switch faces. Pulling down the notification shade still works. |
| **倒计时 / 秒表 / 世界时钟**：主界面左右滑动切换；倒计时有 5/15/25/45 分钟预设与自定义，秒表正计时，世界时钟可同屏看主副两个时区（带 UTC 偏移与昼夜图标）。 | **Timer, stopwatch, world clock**: swipe sideways on the home screen to switch. Countdown with 5/15/25/45-minute presets and custom input, a stopwatch, and a dual-zone world clock with UTC offsets and day/night icons. |
| **8 种语言**：简体中文、繁體中文、English、日本語、한국어、Español、Français、Deutsch。 | **8 languages**: Simplified Chinese, Traditional Chinese, English, Japanese, Korean, Spanish, French, German. |
| **应用内更新**：每天首次打开检查一次，有新版提醒；「以后再说」当天不再打扰，次日再提醒；重大版本措辞更醒目但仍可跳过，从不强制安装。三个下载源（自建 CDN / Gitee / GitHub）会先实测速度再选最快的。 | **In-app updates**: checks once a day, reminds you, "later" silences it for that day only; important releases are worded more strongly but never forced. Three mirrors (own CDN / Gitee / GitHub) are speed-tested and the fastest one is used. |
| **诊断日志**：出问题时可一键把本地日志传给开发者（只在你点按时上传，上传前可看清内容）。 | **Diagnostic logs**: one-tap upload of local logs when something goes wrong (only when you tap, and you can read them first). |
| **匿名安装计数**：应用内更新包下载校验通过后，只上报“哪个版本被下载了”和时间，不含设备号、机型、账号。 | **Anonymous install count**: after an in-app update package is downloaded and verified, only the version code and a timestamp are reported - no device ID, model or account. |

## 运行环境 / Requirements

| | 要求 / Requirement |
| --- | --- |
| Flutter | 3.50.x (Dart 3.x) |
| Android | minSdk 24 / targetSdk 36 / compileSdk 36 |
| JDK | 17 |
| 构建 / Build | Gradle 9.x (Android Gradle Plugin, see `android/settings.gradle.kts`) |

## 编译 / Build

```bash
# 1. 依赖 / dependencies
flutter pub get

# 2. 调试运行 / run in debug
flutter run

# 3. 出包（只出 arm64，体积小一半）/ build (arm64 only, half the size)
flutter build apk --release --target-platform android-arm64

# 4. 测试 / tests
flutter test
```

日志上传功能需要腾讯云 COS 的只写密钥，通过 `--dart-define` 传入；不传则该按钮提示“未配置”，其它功能不受影响：

*The log upload feature needs a write-only Tencent COS key passed via `--dart-define`. Without it the button says "not configured" and everything else still works:*

```bash
flutter build apk --release --target-platform android-arm64 \
  --dart-define=CLOCK_LOG_COS_ID=xxx \
  --dart-define=CLOCK_LOG_COS_KEY=xxx \
  --dart-define=CLOCK_LOG_COS_BUCKET=xxx \
  --dart-define=CLOCK_LOG_COS_REGION=ap-guangzhou
```

仓库里**不含** `android/key.properties`、签名文件和任何密钥。自己编译请用 debug 签名，或换成你自己的 keystore。

*No `android/key.properties`, signing files or secrets are in this repo. Build with your own keystore or debug signing.*

## 目录结构 / Project layout

```
lib/
  main.dart                  启动、屏幕方向、主题 / bootstrap, orientation, theme
  models/                    设置数据模型 / settings models
  services/                  设置、天气、预警、壁纸、更新、日志、隐私同意
                             settings, weather, alerts, wallpaper, update, logs, consent
  screens/                   时钟主页、设置页、隐私同意页 / clock, settings, consent screens
  widgets/                   表盘、天气卡、预警条、更新弹窗 / clock faces, weather, alerts, update dialog
  l10n/app_strings.dart      8 语言文案 / strings for 8 languages
assets/
  legal/legal_content.json   隐私政策与用户协议（多语言）/ privacy policy & terms (multi-language)
  images/                    应用图标、作者头像 / app icon, author avatar
android/
  app/src/main/              Android 壳、FileProvider、安装通道 / Android shell, FileProvider, installer
tool/                        图标生成、文案校验、法务文本校验 / icon gen, string & legal checks
test/                        单元测试 / unit tests (update logic, font size defaults, ...)
```

## 权限说明 / Permissions

| 权限 / Permission | 用途 / Why |
| --- | --- |
| INTERNET | 天气、预警、素材、更新检查、日志上传 / weather, alerts, media, update checks, log upload |
| REQUEST_INSTALL_PACKAGES | 应用内更新安装新版本 / install the new version from in-app update |
| ACCESS_NETWORK_STATE | 判断网络是否可用，避免无网时反复重试 / skip retries when offline |
| WAKE_LOCK / 前台常亮相关 / keep-screen-on | 桌面常亮显示 / keep the clock visible on the desk |

不读取通讯录、相册、位置、通话记录；不收集设备唯一标识用于广告。

*No access to contacts, photos, location or call logs; no device identifiers collected for ads.*

## 更新通道 / Update channel

应用内更新读取云端清单 `version.json`，APK 同时挂在三个位置（自建 CDN、Gitee、GitHub Release）；App 更新时会先各试拉一小段、按实测速度选最快的那个。每版附 arm64 安装包（debug 证书，可直接覆盖安装）。

天气动态壁纸的视频素材也走同一套思路：主源是腾讯云，另挂一份海外镜像（GitHub raw + Fastly CDN），启动时对各线路测速选最快的一条，某条失败自动换另一条，国内用户基本感知不到变化。

*In-app update reads a remote `version.json` manifest. The APK is published in three places (own CDN, Gitee, GitHub Releases); before downloading, the app measures a small sample from each and uses the fastest. Every release ships an arm64 APK (debug-signed, installs over older versions).*

*The weather wallpaper videos follow the same idea: Tencent COS stays the primary source, with an overseas mirror (GitHub raw via Fastly CDN) alongside. At startup the app probes each route and uses the fastest, with automatic failover.*

## 许可 / License

MIT，见 [LICENSE](LICENSE)。用、改、商用都行，保留版权声明即可。

*MIT, see [LICENSE](LICENSE). Use it, change it, ship it commercially - just keep the copyright notice.*

## 联系 / Contact

- 问题与建议：直接在本仓库提 [Issue](https://github.com/junioriasla283-glitch/chenguang-clock/issues)
- 邮箱 / Email：1531158512@qq.com

*Bugs and ideas: open an [Issue](https://github.com/junioriasla283-glitch/chenguang-clock/issues). Email: 1531158512@qq.com.*

## 免责声明 / Disclaimer

天气数据与预报仅供参考，灾害预警请以气象台官方发布为准。本项目为个人作品，与任何机构无关。

*Weather data and forecasts are for reference only; for severe-weather warnings always follow the official meteorological service. This is a personal project, not affiliated with any organisation.*
