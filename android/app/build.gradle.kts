import java.util.Properties

plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.compose)
    alias(libs.plugins.kotlin.serialization)
}

android {
    namespace = "marekr.pray"
    // Compose 1.13 needs the 37.1 platform
    compileSdk {
        version = release(37) { minorApiLevel = 1 }
    }

    defaultConfig {
        // The same identifier as the iOS app
        applicationId = "marekr.pray"
        minSdk = 26
        targetSdk = 37
        versionCode = 4
        versionName = "1.6"
    }

    // The upload key for Google Play, from android/keystore.properties (not in git).
    // Without that file (or with empty passwords) the release build is left unsigned, and Android Studio
    // (Build → Generate Signed App Bundle) can sign it instead.
    val keystoreFile = rootProject.file("keystore.properties")
    val props = Properties().apply { if (keystoreFile.exists()) keystoreFile.inputStream().use { load(it) } }
    val upload = if (!props.getProperty("storePassword").isNullOrEmpty()) {
        signingConfigs.create("upload") {
            storeFile = file(props.getProperty("storeFile"))
            storePassword = props.getProperty("storePassword")
            keyAlias = props.getProperty("keyAlias")
            keyPassword = props.getProperty("keyPassword")
        }
    } else null

    buildTypes {
        release {
            signingConfig = upload
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }

    // The prayer texts and additions are shared with the iOS app (pray/Resources);
    // extras.json is exported from L10n.swift by tools/export_extras.py
    sourceSets {
        getByName("main") {
            assets.directories.add("../../pray/Resources")
            // The data sent to the Wear OS watch, shared with the watch app
            kotlin.directories.add("../shared")
        }
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }
}

dependencies {
    implementation(libs.androidx.core.ktx)
    implementation(libs.androidx.activity.compose)
    implementation(libs.androidx.lifecycle.viewmodel.compose)
    implementation(libs.androidx.navigation.compose)
    implementation(platform(libs.compose.bom))
    implementation(libs.compose.ui)
    implementation(libs.compose.ui.tooling.preview)
    implementation(libs.compose.material3)
    implementation(libs.compose.material.icons)
    implementation(libs.kotlinx.serialization.json)
    implementation(libs.glance.appwidget)
    implementation(libs.glance.material3)
    implementation(libs.play.review)
    implementation(libs.play.wearable)
    implementation(libs.haze)
    implementation(libs.haze.glass)
    implementation(libs.androidx.fragment)
    debugImplementation(libs.compose.ui.tooling)

    testImplementation(libs.junit)
}
