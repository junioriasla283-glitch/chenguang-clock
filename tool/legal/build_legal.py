#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
辰光时钟法律文本生成器。

一份简体中文 + 英文内容源，自动生成：
1. App 内置 assets/legal/legal_content.json（繁体由 OpenCC 转换）；
2. 可直接上传 COS 的 privacy.html / terms.html（含简/繁/英切换）。

这样 App 内文本和商店网页不会出现两个版本各改各的。
"""

from __future__ import annotations

import html
import json
from pathlib import Path

try:
    from opencc import OpenCC
except ImportError:  # 生成繁体失败时不应静默产出简体冒充繁体。
    raise SystemExit("缺少 opencc-python-reimplemented，请先安装后再运行。")

ROOT = Path(__file__).resolve().parents[2]
CHAT_ROOT = ROOT.parents[1]
STORE_DIR = CHAT_ROOT / "release_archive" / "store"
ASSET_JSON = ROOT / "assets" / "legal" / "legal_content.json"
UPDATED = "2026-12-29"
EMAIL = "1531158512@qq.com"
APP_NAME = "辰光时钟"
PACKAGE_NAME = "com.chenguang.clock"

cc = OpenCC("s2t")


def sec(h: str, paragraphs=None, items=None):
    return {
        "h": h,
        "p": paragraphs or [],
        "items": items or [],
    }


PRIVACY_ZH = {
    "title": "隐私政策",
    "intro": (
        "辰光时钟（以下简称“本应用”，包名 "
        + PACKAGE_NAME
        + "）是一款提供时钟、闹钟、倒计时、天气展示和灾害预警转播的个人开发工具。"
        "本应用不提供注册登录，不设置自有服务器账号体系，也不含广告 SDK。"
        "我们尽量只收集实现功能所必需的信息。请在使用联网功能前完整阅读本政策。"
    ),
    "sections": [
        sec("一、我们处理的信息", [
            "1. 城市与位置信息：当你主动使用“定位当前城市”、自动定位天气或附近预警功能时，本应用会申请系统“大致位置”权限，并获取城市级经纬度。坐标通常只精确到城市或区县，不用于追踪你的精确行动轨迹。拒绝定位权限后，你仍可手动搜索并选择城市。",
            "2. IP 粗略归属地：当系统定位不可用、被拒绝，或自动定位需要兜底时，本应用可能通过 IP 地理服务获得城市级位置。该过程会向对应服务提供商暴露你的网络 IP，用于判断所在城市。",
            "3. 你选择的城市和设置：包括手动选择的城市、温度/天气单位、提醒时间、壁纸、语音和时钟偏好等。这些数据通过系统本地存储保存在你的设备上，不会上传到本应用自有服务器，因为本应用没有这类业务服务器。",
            "4. 诊断日志：应用运行日志、错误堆栈和版本信息只保存在本机。你主动点击“导出诊断”或复制日志并发送给开发者时，相关内容才会离开设备。",
            "5. 语音播报内容：语音播报优先使用设备自带语音引擎。若设备缺少可用语音引擎且你开启了在线语音兜底，播报所需的时间、日期、城市或天气短句可能被发送至第三方语音服务。本应用不使用麦克风录音，也不收集你的声纹。",
        ]),
        sec("二、信息使用目的", [
            "位置、城市和天气请求仅用于：查询实况天气、7 日预报、气象灾害预警、按地区展示预警，以及在网络对时时选择较近的服务节点。",
            "本地设置仅用于记住你的偏好；诊断日志仅用于排查闪退、接口失败和显示异常。我们不会将上述信息用于广告画像、精准营销或向无关第三方出售。",
        ]),
        sec("三、系统权限", [
            "网络权限：用于天气、预警、城市搜索、网络对时、天气素材下载和可选在线语音。",
            "大致位置权限：仅在你主动使用定位功能（例如打开“自动定位”开关，并在应用内用途说明中选择允许）时由系统弹窗申请；启动和后台自动刷新不会主动弹出系统定位授权。你可以随时在系统设置中撤销。",
            "网络状态与唤醒锁：用于判断网络可用性，以及在时钟常亮时保持屏幕显示，不用于后台定位或读取其他应用。",
            "本应用不申请通讯录、短信、相机、麦克风、日历、存储全盘读取等与核心时钟功能无关的权限。自定义壁纸通过系统文件选择器由你主动选择。",
        ]),
        sec("四、第三方服务与共享清单", [
            "本应用的天气、定位兜底、对时和素材能力由以下第三方服务提供。调用时，对方可能获得你的 IP、请求时间、城市或经纬度等必要信息：",
        ], [
            "中国气象局 weather.cma.cn：城市搜索、公众预报、气象灾害预警信息；预警正文和发布时间以气象主管机构官方内容为准。",
            "UAPI uapis.cn：天气数据及可能的 IP 归属地查询。",
            "Open-Meteo（api.open-meteo.com、geocoding-api.open-meteo.com）：天气预报、城市地理编码。",
            "挪威气象研究所 MET Norway（api.met.no）：备用天气数据源。",
            "ipwho.is 与 get.geojs.io：IP 城市级粗略定位兜底。",
            "腾讯云对象存储 COS（oled-clock-media-1567795587.cos.ap-guangzhou.myqcloud.com）：下载随天气变化展示的视频/图片素材和素材清单，以及拉取应用更新所需的版本清单。",
            "Gitee（gitee.com 及其文件下载域名）：仅在你选择安装新版本时，提供安装包文件的下载。",
            "NTP 时间服务（如 ntp.aliyun.com、ntp.tencent.com、cn.pool.ntp.org 等）：网络时间校准；该过程不携带你的姓名或账号。",
            "可选在线语音服务（百度翻译语音、有道词典语音、Google TTS）：仅在系统语音不可用且在线兜底开启时，用于合成播报语音。",
            "客户端开源组件：应用使用 Geolocator（系统定位）、Flutter TTS（系统语音）、video_player 与 audioplayers（音视频播放）、wakelock_plus（屏幕常亮）、battery_plus（电量显示）、screen_brightness（亮度）、file_picker（壁纸选择）、url_launcher（拉起系统邮件反馈）、share_plus（调起系统分享面板，把你自己选择发送的诊断文件交给接收方）、shared_preferences 与 path_provider（本地存储）等开源组件。这些组件主要在本机调用系统能力，本身不用于广告、统计或用户画像；涉及联网的行为以上述服务清单为准。",
            "数据出境：Open-Meteo、MET Norway、Google 语音及部分境外 NTP 节点的服务器位于中国大陆境外。调用这些服务时，你的网络 IP、城市级位置或语音文本可能被传输至境外服务方，仅用于天气查询、时间校准或语音合成，不用于其他目的。",
        ]),
        sec("五、信息存储、保留与删除", [
            "城市、坐标、设置、壁纸索引和本地缓存保存在应用私有存储或系统本地偏好中。卸载应用或在系统设置中清除应用数据，通常会删除这些本地信息。",
            "天气和素材缓存会按存储策略自动覆盖或清理；诊断日志保留在本机，直到你导出、清除应用数据或卸载。",
            "第三方服务对其收到的 IP 和请求信息按其自身隐私政策和法律法规保留，本应用无法代替其作出删除承诺。",
        ]),
        sec("六、你的选择与权利", [
            "你可以拒绝位置权限并手动选择城市；可以关闭天气、预警、自动定位、网络对时、在线语音兜底和天气素材下载。",
            "首次启动选择“不同意，仅用基础时钟”后，天气、预警、定位城市、网络对时和在线素材请求不会启动；时钟、闹钟、倒计时、秒表等本地功能仍可使用。",
            "你可以在“设置—通用—应用信息与合规”中查看本政策、用户协议，或撤回隐私同意。撤回后联网功能停止，已保存在本机的设置不会立即删除。",
            "如需查询、更正、删除由本应用保存在本机的信息，可直接在应用内修改，或通过清除应用数据/卸载完成。若你曾主动发送诊断日志给开发者，可通过反馈邮箱联系删除邮件中的相关内容。",
        ]),
        sec("七、未成年人保护", [
            "本应用是通用时钟工具，不要求注册，也不提供社交、内容发布、直播或消费功能。若你是未满 14 周岁的未成年人，请在监护人的指导和同意下使用定位、联网天气、预警与在线语音功能。",
            "监护人可随时关闭定位、天气、预警、在线语音等权限或开关，也可以通过清除应用数据或卸载本应用停止相关信息处理；如对未成年人信息有疑问，可通过本政策末尾邮箱联系我们。",
        ]),
        sec("八、安全措施", [
            "本应用尽量采用最小权限、城市级位置和本地存储。但互联网传输不存在绝对安全，请勿在反馈邮件中发送身份证号、银行卡号、精确住址等与故障无关的敏感信息。",
        ]),
        sec("九、政策更新与版本", [
            "当前版本：v4，更新日期：" + UPDATED + "。当功能、第三方服务、权限或法律法规发生变化时，本政策会更新，并在应用内或商店说明中提示。",
            "涉及信息类型、使用目的、第三方共享或同意方式等重大变更时，我们会通过应用内隐私提示重新征得你的同意；你也可以随时在“设置—通用—应用信息与合规”中撤回同意。",
            "本政策与用户协议以简体中文版本为准；繁体中文、英文等译文仅供理解参考，如不同语言版本存在歧义，以简体中文版本为准。",
        ]),
        sec("十、联系开发者", [
            "如对本政策或个人信息处理有疑问，可发送邮件至 "
            + EMAIL
            + "。邮件中请注明应用名称“"
            + APP_NAME
            + "”和问题类型。",
        ]),
        sec("十一、应用更新", [
            "本应用提供应用内更新。检查更新时，会向腾讯云对象存储请求一份版本清单；发现新版本时，安装包由 Gitee（gitee.com）提供下载。这两个过程会向对应服务方暴露你的网络 IP、请求时间和应用版本号，不涉及你的位置、账号或其他个人信息。",
            "更新检查在应用启动后自动进行一次，你也可以在“设置—通用”中关闭自动检查，改用手动检查。安装包会校验文件大小与 SHA-256 摘要后才提示安装；是否安装由你自己决定。",
            "更新只在你本人操作下发生，本应用不会在后台静默安装任何程序。",
        ]),
    ],
}

TERMS_ZH = {
    "title": "用户协议",
    "intro": (
        "欢迎使用辰光时钟。本协议是你与本应用个人开发者之间就下载、安装和使用本应用所订立的约定。"
        "你点击同意、安装或使用本应用，即表示已阅读并接受本协议；如不同意，可停止安装或使用。"
    ),
    "sections": [
        sec("一、服务内容", [
            "本应用提供本地时钟、日期农历、闹钟、倒计时、秒表、世界时钟、语音播报、天气展示、气象灾害预警转播、动态壁纸和相关个性化设置。",
            "本应用不提供账号注册、云同步、社交、交易或内容发布服务。部分功能依赖网络、系统定位、系统语音引擎或第三方服务，可能因网络、接口调整、系统版本或设备限制而不可用。",
            "闹钟、整点报时和语音提醒依赖本应用在前台或后台保活运行；本版本暂不提供关机闹钟、应用被强制停止后的系统级闹钟和通知栏闹钟。请将设备保持开机并允许本应用运行，重要事项请同时使用系统闹钟，避免因省电策略或清理后台导致未提醒。",
        ]),
        sec("二、天气与预警特别提示", [
            "本应用仅展示、转载气象主管机构所属气象台站及合法天气数据源提供的信息，不自行制作、生成或改写公众预报和灾害预警结论。",
            "天气数据、预报、预警、语音播报和界面提醒可能存在延迟、缓存、接口故障或设备静音等情况，不能替代气象台官方发布、应急广播、政府通知或你的独立判断。遇到暴雨、台风、雷电、高温、寒潮等灾害天气，请以当地气象台、应急管理部门和官方渠道发布的最新预警为准，并及时采取避险措施。",
            "不得利用本应用从事违反气象信息发布管理规定的行为，不得将官方预警篡改后作为自己的预报或预警对外发布。",
            "本应用是个人开发者的独立作品，与中国气象局及各级气象部门、应急管理部门不存在隶属、合作、授权或背书关系。应用内出现的机构名称仅用于标注数据来源。",
        ]),
        sec("三、使用规范", [
            "你可以在自己的手机、平板等设备上为个人使用目的安装和运行本应用。未经书面许可，不得对本应用进行反向工程、破解签名、批量抓取接口、恶意攻击，或将本应用用于违法违规用途。",
            "你选择的自定义壁纸、音频或其他文件应来自合法来源，且不侵犯他人肖像权、著作权、隐私权等权利。相关文件仅保存在你的设备本地，由你自行负责。",
            "严禁利用本应用从事任何违反法律法规的活动，包括但不限于：危害国家安全、泄露国家秘密、煽动民族仇恨或地域歧视、传播暴力色情或其他违法信息、侵犯他人合法权益、非法跟踪或监控他人、规避监管措施。你不得在自定义壁纸、语音播报文本或其他自定义内容中放入上述违法信息。",
            "如你违反上述规定，相关法律责任由你自行承担；开发者有权停止提供更新或相关服务，并在法律要求时依法配合有权机关调查。",
        ]),
        sec("四、知识产权", [
            "本应用的界面设计、程序代码、内置素材和文案，除法律另有规定或第三方权利保留外，归开发者或相应权利人所有。未经许可，不得复制、售卖、冒充官方版本或用于商业分发。",
        ]),
        sec("五、第三方服务", [
            "本应用可能调用中国气象局、Open-Meteo、MET Norway、IP 地理服务、腾讯云 COS、NTP 服务及语音合成服务等第三方接口。第三方服务的可用性、准确性、收费和隐私处理由对应服务方负责。",
        ]),
        sec("六、免责声明", [
            "本应用按“现状”提供，在法律允许的最大范围内，不对不间断运行、数据绝对准确、预警及时送达或特定设备兼容性作出明示或默示担保。",
            "因不可抗力、网络故障、系统限制、第三方接口变更、用户未授权权限、设备省电策略或用户误操作导致的时间偏差、闹钟未响、天气未更新、素材无法下载或数据丢失，开发者不承担间接损失或预期利益损失，但不排除法律不允许排除的责任。",
            "时间精度提示：网络对时（NTP）结果受网络延迟、服务器状态和设备晶振影响，误差通常在数十毫秒至数秒之间。本应用的时间仅用于日常看时与生活提醒，不得用于航空、航海、铁路调度、医疗设备、金融交易、工业控制、考勤计时、法律时效计算等对时间精度有严格要求的场景。",
            "天气与预警提示：天气数据、预报、空气质量、日出日落、潮汐等展示内容均来自第三方数据源，可能存在延迟、缺报或错误。本应用不是气象服务产品，不能替代官方气象预警、应急广播或现场判断；不得将本应用输出作为防灾减灾、生产作业、交通出行或人身安全的唯一依据。",
            "定位与世界时钟提示：定位结果、时区换算和夏令时规则可能因设备、系统版本或地区政策调整而不准确，不得作为导航、跨境合规或法律文书依据。",
            "安装与更新提示：应用内更新包由开发者自行托管，下载过程可能因网络或存储原因失败；安装前系统会校验签名与哈希。请勿从非官方渠道安装被修改的版本，此类版本可能被植入恶意代码，由此产生的后果与开发者无关。",
            "责任限制：在法律允许的范围内，开发者对你承担的责任总额不超过你为使用本应用实际支付的金额（本应用免费，即零元）。本条不排除依法不得排除或限制的责任，包括因故意或重大过失造成的人身损害责任。",
        ]),
        sec("七、协议变更与终止", [
            "功能更新可能导致部分旧功能调整或停止。你可以随时停止使用并卸载本应用；卸载后本地数据通常会被清除。",
            "若你违反本协议或法律法规，开发者有权停止提供相关版本或服务。",
        ]),
        sec("八、未成年人使用", [
            "本应用为通用工具类软件，不含账号、社交、直播、充值或内容发布功能。未满 14 周岁的未成年人应在监护人指导下使用，涉及定位、联网天气、语音播报等功能时由监护人决定是否开启。",
            "监护人如发现未成年人使用不当，可关闭相关功能、清除应用数据或卸载本应用。",
        ]),
        sec("九、开源许可与第三方版本", [
            "本应用的源代码以 MIT 许可证公开。源码按“现状”提供，不附带任何明示或默示担保；任何人基于源码自行编译、修改、分发所产生的版本，由其自行承担责任，与开发者无关。",
            "任何第三方不得冒充官方版本发布，不得使用本应用名称、图标或界面进行误导性宣传。因使用非官方渠道版本造成的损失，开发者不承担责任。",
        ]),
        sec("十、法律适用与联系", [
            "本协议的订立、解释和争议解决适用中华人民共和国大陆地区法律。如发生争议，双方应先友好协商；协商不成的，可依法向有管辖权的人民法院提起诉讼。",
            "联系邮箱：" + EMAIL + "。",
            "本协议以简体中文版本为准；其他语言译文仅供参考，如有歧义以简体中文为准。",
        ]),
    ],
}

PRIVACY_EN = {
    "title": "Privacy Policy",
    "intro": (
        "Chenguang Clock (package: " + PACKAGE_NAME + ") is a personal clock, alarm, "
        "countdown, weather display, and official weather-alert relay app. It has no "
        "account system, no login, and no advertising SDK. We process only information "
        "needed for the features you choose. Please read this policy before using network features."
    ),
    "sections": [
        sec("1. Information we process", [
            "City and location: coarse location is requested only when you actively use location-based weather or nearby alerts. You may always choose a city manually.",
            "IP-based approximate location: if device location is unavailable or denied, an IP geolocation provider may estimate a city-level location. Your network IP is exposed to that provider.",
            "Selected city and preferences: city, coordinates, alarms, wallpaper, voice, clock and weather settings are stored locally on your device.",
            "Diagnostic logs: logs, errors and version information remain on the device unless you explicitly export or copy them to the developer.",
            "Speech content: announcements use the device speech engine. If online fallback is enabled and no local engine is available, short time/date/city/weather text may be sent to a third-party TTS provider. The app does not record microphone audio or voiceprints.",
        ]),
        sec("2. Purposes", [
            "Location and city data are used only for current weather, forecasts, alerts, regional alert display, and selecting nearby time-sync endpoints. Local settings remember your choices; logs help diagnose crashes and interface/network failures. We do not use them for advertising profiles or sell them to unrelated parties.",
        ]),
        sec("3. Permissions", [
            "Internet: weather, alerts, city search, time sync, weather media and optional online speech.",
            "Coarse location: requested by the system only when you actively use a location feature (for example enabling auto-locate and confirming the in-app explanation). Automatic startup and background refreshes do not proactively show the system permission dialog. Revocable in system settings.",
            "Network state and wake lock: connectivity checks and keeping the clock screen awake. No background location, contacts, SMS, camera, microphone, or full storage access is requested. Custom wallpapers are selected through the system file picker.",
        ]),
        sec("4. Third-party services and SDKs", [
            "Depending on enabled features, requests may be sent to: China Meteorological Administration (weather.cma.cn); UAPI (uapis.cn); Open-Meteo and its geocoding API; MET Norway; ipwho.is and get.geojs.io for IP geolocation; Tencent Cloud COS for weather media and for the in-app update manifest; Gitee (gitee.com) for update package downloads when you choose to install a new version; public NTP services; and optional Baidu/Youdao/Google speech endpoints. These providers may process IP address, request time, city or coordinates under their own policies.",
            "Open-source client components: Geolocator (system location), Flutter TTS (system speech), video_player and audioplayers (media playback), wakelock_plus (keep screen on), battery_plus (battery level), screen_brightness (brightness), file_picker (wallpaper picking), url_launcher (opening the system mail composer for feedback), share_plus (opening the system share sheet for diagnostic files you choose to send), shared_preferences and path_provider (local storage). These components mainly call system capabilities on-device and are not used for advertising, tracking or profiling; network behavior is covered by the service list above.",
            "Cross-border transfer: servers of Open-Meteo, MET Norway, Google Speech and some NTP nodes are located outside the Chinese mainland. When called, your IP address, city-level location or speech text may be transmitted to overseas providers solely for weather lookup, time synchronization or speech synthesis.",
        ]),
        sec("5. Storage and deletion", [
            "Preferences, selected city, cached weather and media are stored in app-private local storage. Uninstalling the app or clearing app data removes them. Third-party providers retain request data according to their own legal obligations and policies.",
        ]),
        sec("6. Your choices", [
            "You may deny location and choose a city manually, or disable weather, alerts, auto-location, time sync, online speech fallback and media downloads. In basic mode after declining consent, network weather, alert, location, time-sync and media requests are not started while local clock and alarm features remain available. Consent can be viewed or withdrawn in Settings. Clearing app data or uninstalling removes local data.",
        ]),
        sec("7. Children", [
            "This is a general clock utility without accounts, social publishing, live streaming or purchases. If you are under 14, please use location, online weather, alerts and online speech under a guardian's guidance and consent.",
            "Guardians may disable location, weather, alerts or online speech, or clear app data / uninstall the app to stop related processing. Questions about minors' information can be sent to the contact email below.",
        ]),
        sec("8. Security", [
            "We use coarse location, local storage and least-privilege permissions where practical. No internet transmission is perfectly secure; please do not send unrelated sensitive identity or financial information in support emails.",
        ]),
        sec("9. Changes and version", [
            "Current version: v4, updated " + UPDATED + ". This policy may be updated when features, providers, permissions or legal requirements change; updates will be shown in the app or release notes.",
            "For material changes to data types, purposes, third-party sharing or consent methods, we will ask for your consent again through an in-app prompt. Consent can also be withdrawn at any time in Settings.",
            "The Simplified Chinese version is the authoritative version. Traditional Chinese and English translations are for convenience only; in case of ambiguity, the Simplified Chinese text prevails.",
        ]),
        sec("10. Contact", [
            "For privacy questions, contact " + EMAIL + " and include the app name Chenguang Clock.",
        ]),
        sec("11. App updates", [
            "The app can check for updates. When it does, a version manifest is requested from Tencent Cloud COS, and the installer package is downloaded from Gitee (gitee.com) if a newer version exists. These requests expose your network IP, request time and app version to those providers, but not your location, account or other personal information.",
            "The check runs once after startup and can be turned off in Settings, where a manual check remains available. The package is verified against its expected size and SHA-256 digest before installation is offered; installing is always your decision. The app never silently installs anything in the background.",
        ]),
    ],
}

TERMS_EN = {
    "title": "Terms of Use",
    "intro": (
        "These Terms govern your installation and use of Chenguang Clock. By installing "
        "or using the app, you agree to these Terms. If you do not agree, do not use the app."
    ),
    "sections": [
        sec("1. Service", [
            "The app provides a local clock, calendar, alarms, countdown, stopwatch, world clock, speech announcements, weather display, official alert relay, wallpapers and related settings. It does not provide accounts, cloud sync, social publishing or transactions.",
            "Alarms, hourly chimes and voice reminders rely on the app running in the foreground or being kept alive in the background. This version does not provide powered-off alarms, system-level alarms after the app is force-stopped, or notification alarms. Keep the device powered on and allow the app to run; for important schedules, also use the system alarm, as battery optimization or background cleanup may prevent reminders.",
        ]),
        sec("2. Weather and alerts", [
            "Weather forecasts and alerts are reproduced from official meteorological stations and lawful data providers. The app does not create or rewrite official warnings. Data may be delayed, cached or unavailable. Do not rely on the app as the sole source for safety decisions; follow official meteorological and emergency-management instructions.",
            "This is an independent personal project. It is not affiliated with, endorsed by, or partnered with the China Meteorological Administration or any emergency-management authority; organisation names appear only to credit data sources.",
        ]),
        sec("3. Acceptable use and local content", [
            "You may run the app on your own devices for personal use. Do not reverse engineer, bypass signatures, abuse APIs, attack the service, or use the app for unlawful purposes. You are responsible for wallpapers and files you select and must ensure they do not infringe third-party rights.",
            "You must not use the app for anything unlawful, including endangering national security, disclosing state secrets, inciting hatred or discrimination, distributing violence or illegal content, infringing others' rights, covertly tracking or surveilling people, or evading regulatory measures. Do not place such content in custom wallpapers, announcement text or other user content.",
            "You bear the legal consequences of your own misuse. The developer may stop providing updates or services and will cooperate with competent authorities where legally required.",
        ]),
        sec("4. Intellectual property", [
            "The app code, interface, built-in copy and media belong to the developer or respective rights holders except where otherwise stated. Do not copy, sell, impersonate or commercially redistribute them without permission.",
        ]),
        sec("5. Third-party services", [
            "Weather, geolocation, object storage, NTP and speech services are provided by third parties; their availability, accuracy and data handling are governed by their own terms and policies.",
        ]),
        sec("6. Disclaimer", [
            "The app is provided “as is” to the maximum extent permitted by law. We do not guarantee uninterrupted operation, absolute data accuracy, timely alert delivery or compatibility with every device. Alarm timing, weather updates and downloads may fail because of network, system battery restrictions, permissions, third-party changes or device behavior.",
            "Time accuracy: network time synchronisation (NTP) depends on network latency, server state and the device oscillator, with errors typically from tens of milliseconds to a few seconds. The clock is intended for everyday reading and reminders only. Do not use it for aviation, maritime, railway dispatch, medical devices, financial trading, industrial control, attendance timing, statutory deadlines or any use requiring precise time.",
            "Weather and alerts: weather, forecasts, air quality, sunrise/sunset and similar data come from third parties and may be delayed, missing or wrong. This is not an official meteorological service and cannot replace official warnings, emergency broadcasts or on-site judgement. Do not base disaster prevention, work operations, travel or personal safety solely on this app.",
            "Location and world clock: location results, time-zone conversion and daylight-saving rules may be inaccurate due to devices, OS versions or regional policy changes, and must not be relied on for navigation, cross-border compliance or legal documents.",
            "Installation and updates: update packages are hosted by the developer and may fail to download. The system verifies signature and digest before installing. Do not install modified versions from unofficial channels; the developer is not responsible for consequences arising from them.",
            "Liability cap: to the extent permitted by law, the developer's total liability shall not exceed the amount you actually paid for the app (the app is free, i.e. zero). This clause does not exclude liability that cannot be excluded by law, including for personal injury caused by intent or gross negligence.",
        ]),
        sec("7. Changes and termination", [
            "Features may be updated, changed or discontinued. You may stop using the app and uninstall it at any time. Local data is usually removed on uninstall.",
        ]),
        sec("8. Minors", [
            "This is a general utility without accounts, social features, live streaming, purchases or content publishing. Users under 14 should use it under a guardian's guidance, and the guardian decides whether location, online weather and speech features are enabled.",
        ]),
        sec("9. Open-source licence and third-party builds", [
            "The source code is published under the MIT licence, provided “as is” without warranty. Builds created, modified or distributed by others are their own responsibility and unrelated to the developer.",
            "Third parties must not impersonate the official release or use the app name, icon or interface in misleading promotion. The developer is not liable for losses caused by unofficial builds.",
        ]),
        sec("10. Governing law and contact", [
            "These Terms are governed by the laws of the Chinese mainland. Contact: " + EMAIL + ".",
            "The Simplified Chinese version is authoritative; other translations are for reference only, and the Simplified Chinese text prevails in case of ambiguity.",
        ]),
    ],
}



DISCLAIMER_ZH = {
    "title": "免责声明",
    "intro": (
        "本免责声明是《用户协议》的组成部分，用于说明辰光时钟（下称“本应用”）的能力边界和责任范围。"
        "使用本应用即表示你已阅读并理解以下内容。本声明不能排除法律不允许排除的责任。"
    ),
    "sections": [
        sec("一、总则", [
            "本应用由个人开发者免费提供，按“现状”交付，不提供任何形式的明示或默示担保，包括适销性、特定用途适用性和不侵权担保。",
            "本声明不免除依法应由开发者承担的责任（例如因故意或重大过失造成的人身损害责任）；若本声明某条与法律强制性规定冲突，以法律规定为准，其余条款继续有效。",
        ]),
        sec("二、天气与预警", [
            "应用内的天气、预报、空气质量、灾害预警等信息均来自第三方数据源或气象主管机构公开信息，本应用只做展示与转播，不制作、不改写、不背书。",
            "本应用不是气象服务产品，与中国气象局及各级气象、应急部门不存在隶属、合作或授权关系。",
            "数据可能延迟、缺报、错误或因接口调整中断。请以官方气象台、应急管理部门发布的最新预警为唯一依据，并据此采取避险措施；不得将本应用用于防灾决策、生产作业、交通出行或人身安全的唯一判断依据。",
            "不得将本应用展示的预警信息篡改、拼接后以自己名义对外发布，或用于违反气象信息发布管理规定的用途。",
        ]),
        sec("三、时间、定位与世界时钟", [
            "网络对时受网络延迟、服务器状态和设备晶振影响，误差通常在数十毫秒到数秒；设备重启、断网、省电策略或系统限制也可能造成偏差。",
            "本应用的时间仅用于日常看时和生活提醒，不得用于航空、航海、铁路调度、医疗设备、金融交易、工业控制、考勤计时、法律时效等对精度有严格要求的场景；重要事项请同时使用专门设备或系统闹钟。",
            "定位结果、时区换算与夏令时规则可能因设备、系统版本或地区政策调整而不准确，不得作为导航、跨境合规或法律文书依据。",
        ]),
        sec("四、安装包与更新", [
            "安装包由开发者自行托管，下载可能因网络、存储或服务端调整失败；安装前系统会校验签名与文件哈希。",
            "请从官方渠道（GitHub Releases、Gitee 发行版或应用内更新）获取安装包。第三方修改版可能被植入恶意代码，由此产生的任何后果与开发者无关。",
            "更新安装始终由你确认后执行，本应用不会在后台静默安装。",
        ]),
        sec("五、你自行提供的内容", [
            "自定义壁纸、提示音、播报文本等由你自行选择或输入，其合法性、版权与后果由你承担。",
            "严禁在自定义内容中放入违反法律法规的信息，包括危害国家安全、泄露国家秘密、煽动仇恨歧视、暴力色情、侵犯他人权益或用于非法监控他人的内容。",
        ]),
        sec("六、开源与第三方版本", [
            "本应用源代码以 MIT 许可证公开，按“现状”提供，不附带任何担保。任何人基于源码编译、修改、分发的版本，由其自行负责，与开发者无关。",
            "禁止冒充官方版本发布或使用本应用名称、图标、界面进行误导性宣传。",
        ]),
        sec("七、责任限制与适用法律", [
            "在法律允许的范围内，开发者对你承担的责任总额不超过你为本应用实际支付的费用（本应用免费，即零元）；对间接损失、预期利益损失、数据丢失不承担责任。",
            "本声明适用中华人民共和国大陆地区法律。发生争议应先友好协商，协商不成可向有管辖权的人民法院提起诉讼。本声明以简体中文版本为准，其他语言译文仅供参考。",
        ]),
    ],
}


DISCLAIMER_EN = {
    "title": "Disclaimer",
    "intro": (
        "This Disclaimer forms part of the Terms of Use and explains the limits of Chenguang Clock "
        "and of the developer's responsibility. By using the app you confirm that you have read it. "
        "Nothing here excludes liability that cannot be excluded by law."
    ),
    "sections": [
        sec("1. General", [
            "The app is provided free of charge by an individual developer, “as is”, without any express or implied warranty, including merchantability, fitness for a particular purpose or non-infringement.",
            "This Disclaimer does not exclude liability that the developer must bear by law (for example personal injury caused by intent or gross negligence). If any clause conflicts with mandatory law, the law prevails and the remaining clauses stay effective.",
        ]),
        sec("2. Weather and alerts", [
            "Weather, forecasts, air quality and disaster warnings shown in the app come from third-party data sources or public information released by meteorological authorities. The app only displays and relays them; it does not create, rewrite or endorse them.",
            "The app is not a meteorological service and has no affiliation, partnership or authorisation relationship with the China Meteorological Administration or any emergency-management authority.",
            "Data may be delayed, missing, wrong or interrupted. Always follow the latest warnings issued by official meteorological and emergency-management channels, and never rely on this app as the sole basis for disaster prevention, operations, travel or personal safety.",
            "Do not alter or splice alerts shown by the app and publish them in your own name, or use them in ways that violate weather-information publication rules.",
        ]),
        sec("3. Time, location and world clock", [
            "Network time synchronisation depends on network latency, server state and the device oscillator; errors are typically tens of milliseconds to a few seconds, and reboots, offline states, battery optimisation or system limits may cause larger deviations.",
            "The clock is for everyday reading and reminders only. Do not use it for aviation, maritime, railway dispatch, medical devices, financial trading, industrial control, attendance timing or statutory deadlines. For important schedules use dedicated devices or the system alarm as well.",
            "Location results, time-zone conversion and daylight-saving rules may be inaccurate due to devices, OS versions or regional policy changes, and must not be relied on for navigation, cross-border compliance or legal documents.",
        ]),
        sec("4. Installers and updates", [
            "Installers are hosted by the developer and downloads may fail because of networks, storage or server changes. The system verifies signature and file digest before installing.",
            "Obtain installers only from official channels (GitHub Releases, Gitee releases or the in-app updater). Modified third-party builds may contain malicious code; the developer is not responsible for any consequences.",
            "Installation always requires your confirmation; the app never installs anything silently in the background.",
        ]),
        sec("5. Content you provide", [
            "Custom wallpapers, sounds and announcement text are chosen or entered by you; you are responsible for their legality, copyright and consequences.",
            "Never place unlawful content in custom material, including content that endangers national security, discloses state secrets, incites hatred or discrimination, contains violence or pornography, infringes others' rights, or is used to covertly monitor people.",
        ]),
        sec("6. Open source and third-party builds", [
            "The source code is published under the MIT licence, “as is”, without warranty. Builds compiled, modified or distributed by others are their own responsibility and unrelated to the developer.",
            "Impersonating the official release, or using the app name, icon or interface in misleading promotion, is prohibited.",
        ]),
        sec("7. Liability and governing law", [
            "To the extent permitted by law, the developer's total liability shall not exceed the amount you actually paid for the app (the app is free, i.e. zero), and the developer is not liable for indirect losses, lost profits or data loss.",
            "This Disclaimer is governed by the laws of the Chinese mainland. Disputes should first be resolved amicably; otherwise either party may bring an action before a competent court. The Simplified Chinese version prevails; other translations are for reference only.",
        ]),
    ],
}

def to_traditional(doc: dict) -> dict:
    def conv(value):
        if isinstance(value, str):
            return cc.convert(value)
        if isinstance(value, list):
            return [conv(v) for v in value]
        if isinstance(value, dict):
            return {k: conv(v) for k, v in value.items()}
        return value

    return conv(doc)


def build_json() -> dict:
    return {
        "appName": {
            "zh": APP_NAME,
            "zh_hant": cc.convert(APP_NAME),
            "en": "Chenguang Clock",
        },
        "email": EMAIL,
        "updated": UPDATED,
        "docs": {
            "privacy": {
                "zh": PRIVACY_ZH,
                "zh_hant": to_traditional(PRIVACY_ZH),
                "en": PRIVACY_EN,
            },
            "terms": {
                "zh": TERMS_ZH,
                "zh_hant": to_traditional(TERMS_ZH),
                "en": TERMS_EN,
            },
            "disclaimer": {
                "zh": DISCLAIMER_ZH,
                "zh_hant": to_traditional(DISCLAIMER_ZH),
                "en": DISCLAIMER_EN,
            },
        },
    }


def render_blocks(doc: dict) -> str:
    parts = []
    parts.append(f'<p class="intro">{html.escape(doc["intro"])}</p>')
    for s in doc["sections"]:
        parts.append(f"<section><h2>{html.escape(s['h'])}</h2>")
        for p in s.get("p", []):
            parts.append(f"<p>{html.escape(p)}</p>")
        if s.get("items"):
            parts.append("<ul>")
            for item in s["items"]:
                parts.append(f"<li>{html.escape(item)}</li>")
            parts.append("</ul>")
        parts.append("</section>")
    return "\n".join(parts)


def render_html(kind: str, payload: dict) -> str:
    docs = payload["docs"][kind]
    titles = {
        "privacy": ("辰光时钟 · 隐私政策", "Chenguang Clock Privacy Policy"),
        "terms": ("辰光时钟 · 用户协议", "Chenguang Clock Terms of Use"),
        "disclaimer": ("辰光时钟 · 免责声明", "Chenguang Clock Disclaimer"),
    }
    return f"""<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="format-detection" content="telephone=no">
<title>{html.escape(titles[kind][0])}</title>
<style>
:root {{ color-scheme: light; }}
* {{ box-sizing: border-box; }}
body {{ margin:0; background:#f5f7fb; color:#172033; font:16px/1.75 -apple-system,BlinkMacSystemFont,"Segoe UI","PingFang SC","Microsoft YaHei",sans-serif; }}
main {{ max-width:860px; margin:0 auto; padding:28px 18px 64px; }}
.card {{ background:#fff; border:1px solid #e5e9f2; border-radius:18px; padding:28px; box-shadow:0 10px 30px rgba(20,40,80,.06); }}
h1 {{ font-size:26px; line-height:1.3; margin:0 0 8px; }}
.meta {{ color:#667085; font-size:14px; margin-bottom:18px; }}
.langs {{ display:flex; gap:8px; flex-wrap:wrap; margin:18px 0 22px; }}
.langs button {{ border:1px solid #d0d5dd; background:#fff; color:#344054; border-radius:999px; padding:7px 14px; font-size:14px; cursor:pointer; }}
.langs button.active {{ background:#111827; border-color:#111827; color:#fff; }}
article {{ display:none; }}
article.active {{ display:block; }}
h2 {{ font-size:18px; margin:24px 0 8px; }}
p {{ margin:8px 0; }}
ul {{ padding-left:22px; margin:8px 0; }}
li {{ margin:6px 0; }}
.intro {{ background:#f8fafc; border-left:4px solid #38bdf8; padding:12px 14px; border-radius:8px; }}
a {{ color:#0284c7; word-break:break-all; }}
.footer {{ color:#98a2b3; font-size:13px; text-align:center; margin-top:18px; }}
@media (max-width:600px) {{ .card {{ padding:20px 16px; border-radius:14px; }} h1{{font-size:22px;}} }}
</style>
</head>
<body>
<main>
  <div class="card">
    <h1 id="page-title">{html.escape(docs['zh']['title'])}</h1>
    <div class="meta">更新日期：{UPDATED}　联系邮箱：<a href="mailto:{EMAIL}">{EMAIL}</a></div>
    <div class="langs">
      <button type="button" class="active" data-lang="zh">简体中文</button>
      <button type="button" data-lang="zh_hant">繁體中文</button>
      <button type="button" data-lang="en">English</button>
    </div>
    <article class="active" data-doc="zh">{render_blocks(docs['zh'])}</article>
    <article data-doc="zh_hant">{render_blocks(docs['zh_hant'])}</article>
    <article data-doc="en">{render_blocks(docs['en'])}</article>
  </div>
  <div class="footer">{html.escape(APP_NAME)} · {html.escape(PACKAGE_NAME)}</div>
</main>
<script>
const titleMap = {{
  zh: {json.dumps(docs['zh']['title'], ensure_ascii=False)},
  zh_hant: {json.dumps(docs['zh_hant']['title'], ensure_ascii=False)},
  en: {json.dumps(docs['en']['title'], ensure_ascii=False)}
}};
document.querySelectorAll('.langs button').forEach(btn => {{
  btn.addEventListener('click', () => {{
    const lang = btn.dataset.lang;
    document.querySelectorAll('.langs button').forEach(b => b.classList.toggle('active', b === btn));
    document.querySelectorAll('article').forEach(a => a.classList.toggle('active', a.dataset.doc === lang));
    document.getElementById('page-title').textContent = titleMap[lang];
    document.documentElement.lang = lang === 'en' ? 'en' : (lang === 'zh_hant' ? 'zh-Hant' : 'zh-CN');
  }});
}});
</script>
</body>
</html>
"""


def main():
    payload = build_json()
    ASSET_JSON.parent.mkdir(parents=True, exist_ok=True)
    STORE_DIR.mkdir(parents=True, exist_ok=True)
    ASSET_JSON.write_text(
        json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    for kind, filename in (
        ("privacy", "privacy.html"),
        ("terms", "terms.html"),
        ("disclaimer", "disclaimer.html"),
    ):
        (STORE_DIR / filename).write_text(
            render_html(kind, payload), encoding="utf-8"
        )
    print(f"JSON: {ASSET_JSON}")
    print(f"HTML: {STORE_DIR / 'privacy.html'}")
    print(f"HTML: {STORE_DIR / 'terms.html'}")


if __name__ == "__main__":
    main()
