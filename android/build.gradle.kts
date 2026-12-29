allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

// 关闭插件模块的 release lint 致命问题检查。
//
// 原因：本机只有 JDK 17，而 AGP 9.3 自带的 lint 在分析 url_launcher_android
// 的 Java 源码时会调用 JDK 21 才有的 List.removeLast()，直接 NoSuchMethodError
// 把构建打断（报错原文：Unexpected failure during lint analysis ... 'java.lang.Object
// java.util.List.removeLast()'）。这是 lint 自身的兼容问题，不是我们代码的问题。
// 这些第三方插件我们不改其源码，Dart 侧质量由 `flutter analyze` + 全量测试把关，
// 所以这里跳过插件模块的 lintVital 任务；如有 JDK 21 环境可删掉这段恢复。
subprojects {
    tasks.matching { it.name.startsWith("lintVital") }.configureEach {
        enabled = false
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
