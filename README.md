# 辰光时钟 · Chenguang Clock

一个用 Flutter 写的横屏桌面时钟 App：把旧手机横过来放在桌上，就是一盏会看天气、会报预警、能换表盘的电子钟。

> 纯本地 + 公开接口，无账号、无广告、无内购。个人开发，源码开源。

## 下载安装

不想自己编译？直接装现成的包（Android 7.0+，arm64）：

- 最新版安装包：[chenguang-clock-2.16.11-b184-arm64.apk](https://github.com/junioriasla283-glitch/chenguang-clock/releases/download/v2.16.11/chenguang-clock-2.16.11-b184-arm64.apk)（22.1 MB，debug 证书，可直接覆盖安装）
- 全部版本：[Releases](https://github.com/junioriasla283-glitch/chenguang-clock/releases)

## 功能

- **横屏桌面时钟**：大字时间、日期、星期、农历，手机横放即用，也支持竖屏。
- **天气与预警**：当前实况、今明预报、逐小时曲线，中国气象局灾害预警；数据来自 UAPI / Open-Meteo / 中国气象局公开数据。
- **天气动态壁纸**：按天气类型在线拉取短视频素材做背景（视频素材托管在云端，仓库里不带，省体积）。
- **多套表盘与流光配色**：模拟表盘、数字表盘、多种字体与配色，流光滑块调色。
- **手势**：左边缘上下滑调亮度、右边缘调音量、中间横滑切换表盘，右侧下滑拉通知栏不会被抢。
- **8 种语言**：简体中文、繁體中文、English、日本語、한국어、Español、Français、Deutsch。
- **应用内更新**：每天首次打开检查一次，有新版提醒；「以后再说」当天不再打扰，次日再提醒；重大版本措辞更醒目但仍可跳过，从不强制安装。安装包有腾讯云 CDN、Gitee、GitHub 三个下载源，点更新后先各试拉一小段实测速度，谁快用谁（国内走腾讯云，海外自动走 GitHub），再叠加 4 路并发分块；某个源失败自动换下一个。
- **诊断日志**：出问题时可一键把本地日志传给开发者（只在你点按时上传，上传前可看清内容）。
- **匿名安装计数**：应用内更新包下载校验通过后，只上报“哪个版本被下载了”和时间，不含设备号、机型、账号。

## 运行环境

| 项目 | 版本 |
| --- | --- |
| Flutter | 3.50.x（Dart 3.x） |
| Android | minSdk 24 / targetSdk 36 / compileSdk 36 |
| JDK | 17 |
| 构建 | Gradle 9.x（Android Gradle Plugin 见 `android/settings.gradle.kts`） |

## 编译

```bash
# 1. 依赖
flutter pub get

# 2. 调试
flutter run

# 3. 出包（只出 arm64，体积小一半）
flutter build apk --release --target-platform android-arm64

# 4. 测试
flutter test
```

日志上传功能需要腾讯云 COS 的只写密钥，通过 `--dart-define` 传入；不传则该按钮提示“未配置”，其它功能不受影响：

```bash
flutter build apk --release --target-platform android-arm64 \
  --dart-define=CLOCK_LOG_COS_ID=xxx \
  --dart-define=CLOCK_LOG_COS_KEY=xxx \
  --dart-define=CLOCK_LOG_COS_BUCKET=xxx \
  --dart-define=CLOCK_LOG_COS_REGION=ap-guangzhou
```

仓库里**不含** `android/key.properties`、签名文件和任何密钥。自己编译请用 debug 签名，或换成你自己的 keystore。

## 目录结构

```
lib/
  main.dart                  启动、屏幕方向、主题
  models/                    设置数据模型
  services/                  设置存储、天气、预警、壁纸、更新、日志、隐私同意
  screens/                   时钟主页、设置页、隐私同意页
  widgets/                   表盘、天气卡、预警条、更新弹窗
  l10n/app_strings.dart      8 语言文案
assets/
  legal/legal_content.json   隐私政策与用户协议（多语言）
  images/                    应用图标、作者头像
android/
  app/src/main/              Android 壳、FileProvider、安装通道
tool/                        图标生成、文案校验、法务文本校验脚本
test/                        单元测试（更新逻辑、字号默认值等）
```

## 权限说明

| 权限 | 用途 |
| --- | --- |
| INTERNET | 天气、预警、素材、更新检查、日志上传 |
| REQUEST_INSTALL_PACKAGES | 应用内更新安装新版本 |
| ACCESS_NETWORK_STATE | 判断网络是否可用，避免无网时反复重试 |
| WAKE_LOCK / 前台常亮相关 | 桌面常亮显示 |

不读取通讯录、相册、位置、通话记录；不收集设备唯一标识用于广告。

## 更新通道

应用内更新读取云端清单 `version.json`，APK 通过本仓库 Release 分发。每版附 arm64 安装包（debug 证书，可直接覆盖安装）。

## 许可

MIT，见 [LICENSE](LICENSE)。用、改、商用都行，保留版权声明即可。

## 联系

- 问题与建议：直接在本仓库提 [Issue](https://github.com/junioriasla283-glitch/chenguang-clock/issues)
- 邮箱：1531158512@qq.com

## 免责声明

天气数据与预报仅供参考，灾害预警请以气象台官方发布为准。本项目为个人作品，与任何机构无关。
