plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.plugin.compose")
}

// Another server than the one on this computer: ./gradlew assembleRelease -Pserver=https://kitchen_sink.example
val server = providers.gradleProperty("server").getOrElse("http://localhost:12080")
val blood = layout.buildDirectory.dir("blood")

android {
    namespace = "com.example.kitchen_sink"
    // Jetpack Compose needs this version to compile. targetSdk says which one the app is made for.
    compileSdk {
        version = release(37) { minorApiLevel = 1 }
    }
    ndkVersion = "27.3.13750724"

    defaultConfig {
        // Google Play doesn't take com.example, and the name can't change after the first release.
        applicationId = "com.example.kitchen_sink"
        minSdk = 28
        targetSdk = 36
        versionCode = 1
        versionName = "0.1.0"
        manifestPlaceholders["server"] = server
        // Blood 0.0.23 builds for no other kind of Android phone.
        ndk { abiFilters += "arm64-v8a" }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    buildTypes {
        release {
            isMinifyEnabled = false
        }
    }
    buildFeatures {
        compose = true
    }
    // build-blood leaves the library here, and Youngblood's Kotlin and Java code side by side.
    sourceSets["main"].jniLibs.directories += blood.get().dir("jni").asFile.path
    sourceSets["main"].kotlin.directories += blood.get().dir("java").asFile.path
    sourceSets["main"].java.directories += blood.get().dir("java").asFile.path
}

dependencies {
    implementation(platform("androidx.compose:compose-bom:2026.12.00"))
    implementation("androidx.compose.material3:material3")
    implementation("androidx.activity:activity-compose:1.13.1")
}

val buildBlood by tasks.registering(Exec::class) {
    description = "Builds the Blood code. Blood itself knows what changed since the last time."
    commandLine(file("../build-blood").path, blood.get().asFile.path)
    environment("ANDROID_NDK_HOME", androidComponents.sdkComponents.ndkDirectory.get().asFile.path)
}

tasks.named("preBuild") { dependsOn(buildBlood) }

// Only a debug build may use the server on this computer, which has no encryption.
tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    val address = server
    // Or Gradle would skip the check after one build that passed it.
    inputs.property("server", address)
    doFirst { check(address.startsWith("https://")) { "A release build needs -Pserver=https://... with the address of your server" } }
}
