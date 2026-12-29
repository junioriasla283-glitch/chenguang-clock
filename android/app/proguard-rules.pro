# 辰光时钟 release 混淆/压缩兜底规则（R8）
#
# Flutter 引擎与绝大多数插件通过各自的 consumer-proguard 规则自动保留，
# 这里只放“保险”规则；能被 R8 安全裁掉的代码仍然会裁掉。

# Flutter 引擎与插件注册（反射/原生通道入口）。
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# 本应用 Kotlin 包名与 applicationId 不同，但 MainActivity 仍在该命名空间，
# 且在 AndroidManifest 中按类名声明；保留入口 Activity。
-keep class com.oledclock.oled_landscape_clock.** { *; }

# 各插件若引用了可选依赖中不存在的类，仅警告不阻断构建。
-dontwarn com.google.android.play.core.**
