plugins {
    id("com.android.library")
    id("org.jetbrains.kotlin.android")
}

val pluginName = "TuringAndroid"

android {
    namespace = "org.turingpath.android"
    compileSdk = 36

    defaultConfig {
        minSdk = 24
        consumerProguardFiles("consumer-rules.pro")
    }

    buildTypes {
        release {
            isMinifyEnabled = false
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }
}

dependencies {
    compileOnly("org.godotengine:godot:4.7.2.stable")
    implementation("com.google.android.gms:play-services-games-v2:21.0.0")
    implementation("androidx.credentials:credentials:1.5.0")
    implementation("androidx.credentials:credentials-play-services-auth:1.5.0")
    implementation("com.google.android.libraries.identity.googleid:googleid:1.1.1")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0")
}

val copyDebugAar by tasks.registering(Copy::class) {
    from(layout.buildDirectory.dir("outputs/aar"))
    dependsOn("assembleDebug")
    include("plugin-debug.aar")
    rename { "$pluginName-debug.aar" }
    into(rootProject.layout.projectDirectory.dir("bin/debug"))
}

val copyReleaseAar by tasks.registering(Copy::class) {
    from(layout.buildDirectory.dir("outputs/aar"))
    dependsOn("assembleRelease")
    include("plugin-release.aar")
    rename { "$pluginName-release.aar" }
    into(rootProject.layout.projectDirectory.dir("bin/release"))
}

tasks.register("copyAars") {
    dependsOn(copyDebugAar, copyReleaseAar)
}
