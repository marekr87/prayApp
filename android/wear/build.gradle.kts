import java.util.Properties

plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.compose)
    alias(libs.plugins.kotlin.serialization)
}

android {
    namespace = "marekr.pray.wear"
    compileSdk {
        version = release(37) { minorApiLevel = 1 }
    }

    defaultConfig {
        // The same identifier as the phone app – the Data Layer connects only apps with the same id and key
        applicationId = "marekr.pray"
        minSdk = 30
        targetSdk = 37
        // Phone codes plus a million – Google Play needs a different code for each form factor
        versionCode = 1_000_004
        versionName = "1.6"
    }

    // The same upload key as the phone app (android/keystore.properties, not in git)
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
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
        }
    }

    sourceSets {
        getByName("main") {
            // The data sent by the phone, shared with the phone app
            kotlin.directories.add("../shared")
        }
    }

    buildFeatures {
        compose = true
    }
}

dependencies {
    implementation(libs.androidx.core.ktx)
    implementation(libs.androidx.activity.compose)
    implementation(platform(libs.compose.bom))
    implementation(libs.compose.ui)
    implementation(libs.compose.material.icons)
    implementation(libs.wear.compose.material3)
    implementation(libs.wear.compose.foundation)
    implementation(libs.wear.compose.navigation)
    implementation(libs.wear.complications)
    implementation(libs.play.wearable)
    implementation(libs.kotlinx.serialization.json)
    testImplementation(libs.junit)
}
