plugins {
    alias(libs.plugins.android.application) apply false
    alias(libs.plugins.kotlin.compose) apply false
    alias(libs.plugins.kotlin.serialization) apply false
}

// The repo lives in Documents, which iCloud syncs: it made " 2" copies of build files and broke builds.
// Folders ending in ".nosync" are left out of iCloud, so build output goes there.
allprojects {
    layout.buildDirectory = layout.projectDirectory.dir("build.nosync")
}
