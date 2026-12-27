plugins {
    id("com.android.application") version "9.5.3"
    // The version of Kotlin that the line above brings. Raise the two together.
    id("org.jetbrains.kotlin.plugin.compose") version "2.2.10"
}

val blood = layout.buildDirectory.dir("blood")

android {
    namespace = "com.example.checklist"
    // Jetpack Compose needs this version to compile. targetSdk says which one the app is made for.
    compileSdk {
        version = release(37) { minorApiLevel = 1 }
    }
    ndkVersion = "27.3.13750724"

    defaultConfig {
        applicationId = "com.example.checklist"
        minSdk = 28
        targetSdk = 36
        versionCode = 1
        versionName = "0.1.0"
        // Blood 0.0.23 builds for no other kind of Android phone.
        ndk { abiFilters += "arm64-v8a" }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    buildFeatures {
        compose = true
    }
    // build-blood leaves the library here, and the Kotlin code of native_screens.
    sourceSets["main"].jniLibs.directories += blood.get().dir("jni").asFile.path
    sourceSets["main"].kotlin.directories += blood.get().dir("kotlin").asFile.path
}

dependencies {
    implementation(platform("androidx.compose:compose-bom:2026.12.00"))
    implementation("androidx.compose.material3:material3")
    implementation("androidx.activity:activity-compose:1.13.1")
}

val buildBlood by tasks.registering(Exec::class) {
    description = "Builds the Blood code. Blood itself knows what changed since the last time."
    commandLine(file("build-blood").path, blood.get().asFile.path)
    environment("ANDROID_NDK_HOME", androidComponents.sdkComponents.ndkDirectory.get().asFile.path)
}

tasks.named("preBuild") { dependsOn(buildBlood) }
