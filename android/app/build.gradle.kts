import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// 正式签名：凭证从 android/key.properties 读取（不进源码包、不进版本库）。
// 缺这个文件时直接报错停下，避免又悄悄打出调试签名的包。
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

android {
    namespace = "com.oledclock.oled_landscape_clock"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // 上架品牌确定为「辰光时钟」后，applicationId 与商店包名统一。
        // 注意：applicationId 上架后不可再改；namespace/Kotlin 包名仅为代码命名空间，保持稳定即可。
        applicationId = "com.chenguang.clock"
        // minSdk / targetSdk 沿用 Flutter 默认（由 flutter.minSdkVersion 提供）。
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            val storePath = keystoreProperties.getProperty("storeFile")
            if (storePath != null) {
                storeFile = file(storePath)
            }
            storePassword = keystoreProperties.getProperty("storePassword")
            keyAlias = keystoreProperties.getProperty("keyAlias")
            keyPassword = keystoreProperties.getProperty("keyPassword")
            // 显式补齐签名方案：v2 是商店硬要求，v3 供新系统校验密钥轮换。
            enableV2Signing = true
            enableV3Signing = true
        }
    }

    buildTypes {
        release {
            if (!keystorePropertiesFile.exists()) {
                throw GradleException(
                    "缺少 android/key.properties：正式包必须用发布签名，" +
                        "不允许回退到调试签名。请按 README 的签名说明补齐后重试。"
                )
            }
            signingConfig = signingConfigs.getByName("release")

            // R8 代码压缩/混淆 + 资源压缩：提高反编译阅读门槛。
            // 注：Flutter 业务代码在 libapp.so 里，不归 R8 管，所以包体变化有限；
            // AGP 9 起已不允许使用带 -dontoptimize 的 proguard-android.txt，
            // 统一用 proguard-android-optimize.txt。
            // Flutter 与各插件自带 consumer 混淆规则；app/proguard-rules.pro
            // 只保留少量兜底 keep。若某插件 release 包运行异常，优先在该文件补规则。
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }

    // 只出 arm64 单架构包：插件自带的 32 位/x86 JNI 库一并剔掉，
    // 避免包体里塞进用不上、还可能被商店判成“多架构不完整”的库。
    packaging {
        jniLibs {
            excludes += listOf(
                "lib/armeabi-v7a/**",
                "lib/armeabi/**",
                "lib/x86/**",
                "lib/x86_64/**",
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
