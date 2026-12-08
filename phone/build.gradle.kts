import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("tourist.android-application")
    id("tourist.distribution-variants")
    alias(libs.plugins.ksp)
    alias(libs.plugins.hilt)
}

android {
    namespace = "com.sza.tourist"

    defaultConfig {
        // Frozen anchor (owner, 2026-10-02): one base id for the phone and the watch app, because the Data
        // Layer routes by (package name, signing certificate) and drops a message whose package name
        // differs across the two devices. The store and noLegal flavors share it without a flavor suffix;
        // debug builds append ".debug" on both phone and wear together (TOURST-0113).
        applicationId = "com.sza.tourist"
        val license = rootProject.file("LICENSE").readText().replace("\\", "\\\\")
            .replace("\"", "\\\"").replace("\r", "").replace("\n", "\\n")
        buildConfigField("String", "LICENSE_TEXT", "\"$license\"")
    }

    buildFeatures {
        buildConfig = true
        viewBinding = true
    }

    buildTypes {
        debug {
            // TOURST-0113: phone-debug and wear-debug share com.sza.tourist.debug for Wear Data Layer
            // routing while installing side by side with the Google Play release build.
            applicationIdSuffix = ".debug"
            versionNameSuffix = "-DEBUG"
        }
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }

    packaging {
        jniLibs {
            // DataStore 1.1 bundles a native counter that only MultiProcessDataStore loads; the phone uses the
            // single-process preferencesDataStore, so the library is left out and the APK stays ABI-universal (the
            // reach baseline of 2.61.1171.702 has no native code on the phone; canon invariant 2, TOURST-0094).
            excludes += "**/libdatastore_shared_counter.so"
        }
    }

    testOptions {
        unitTests {
            isIncludeAndroidResources = true
            isReturnDefaultValues = true
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = JvmTarget.JVM_17
        // The ported classes annotate constructor properties (`@ApplicationContext private val`) and are
        // written for this target; FastMediaSorter builds with the same flag, so the annotations land on
        // the same elements here.
        freeCompilerArgs.add("-Xannotation-default-target=param-property")
    }
}

dependencies {
    implementation(libs.androidx.core.ktx)
    implementation(libs.androidx.appcompat)
    implementation(libs.androidx.documentfile)
    implementation(libs.google.material)
    implementation(libs.androidx.activity.ktx)
    implementation(libs.androidx.recyclerview)
    implementation(libs.androidx.constraintlayout)
    implementation(libs.okhttp.okhttp)
    implementation(libs.androidx.fragment.ktx)
    implementation(libs.androidx.lifecycle.runtime.ktx)
    implementation(libs.androidx.lifecycle.viewmodel.ktx)

    implementation(libs.kotlinx.coroutines.core)
    implementation(libs.kotlinx.coroutines.android)
    implementation(libs.kotlinx.coroutines.play.services)
    implementation(libs.google.gms.play.services.wearable)
    implementation(libs.androidx.wear.remote.interactions)
    implementation(libs.androidx.concurrent.futures.ktx)
    implementation(libs.gson)
    // DataStore: the watch-face slot and clock-style stores of TOURST-0133, as FastMediaSorter's app module.
    implementation(libs.androidx.datastore.preferences)

    implementation(libs.timber)

    implementation(libs.dagger.hilt.android)
    ksp(libs.dagger.hilt.android.compiler)

    testImplementation(libs.junit)
    testImplementation(libs.kotlinx.coroutines.test)
    testImplementation(libs.mockk)
    testImplementation(libs.robolectric)
}
