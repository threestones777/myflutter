fun RepositoryHandler.aliyunMirrors() {
    maven("https://maven.aliyun.com/repository/google")
    maven("https://maven.aliyun.com/repository/central")
}

val useFlutterEngineMirror =
    providers.environmentVariable("FLUTTER_STORAGE_BASE_URL").orNull.isNullOrBlank() &&
        !providers.gradleProperty("local-engine-repo").isPresent

allprojects {
    buildscript.repositories {
        aliyunMirrors()
        google()
        mavenCentral()
    }
    repositories {
        // Android Studio builds may not inherit the mirror configured in the terminal.
        if (useFlutterEngineMirror) {
            maven("https://storage.flutter-io.cn/download.flutter.io") {
                content { includeGroup("io.flutter") }
            }
        }
        aliyunMirrors()
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
