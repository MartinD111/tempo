plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "si.sekcijsko.sekcijsko_merjenje"
    // compileSdk 37 allows newest APIs while targetSdk 36 avoids premature Android 17 restrictions.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "si.sekcijsko.sekcijsko_merjenje"
        // Minimum Android 10 (API 29)
        minSdk = 29
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // `internal` adds the Android Auto screen for testers. `store` has no car
    // service: Tempo fits no public car category. Both share one app ID.
    flavorDimensions += "audience"
    productFlavors {
        create("store") {
            dimension = "audience"
            isDefault = true
        }
        create("internal") { dimension = "audience" }
    }

    testOptions { unitTests.isIncludeAndroidResources = true }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    testImplementation("junit:junit:4.13.2")
    // Android ships only a stub of org.json to local unit tests.
    testImplementation("org.json:json:20180813")
    // Native FusedLocationProviderClient for reliable ForegroundService GPS telemetry
    implementation("com.google.android.gms:play-services-location:21.3.0")
    "internalImplementation"("androidx.car.app:app:1.8.0")
    "internalImplementation"("androidx.car.app:app-projected:1.8.0")
    "testInternalImplementation"("androidx.car.app:app-testing:1.8.0")
    "testInternalImplementation"("org.robolectric:robolectric:4.18.1")
}

flutter {
    source = "../.."
}

// The Flutter plugin copies its assets without telling the unit test packaging.
tasks.configureEach {
    Regex("package(.+)UnitTestForUnitTest").matchEntire(name)?.let {
        dependsOn("copyFlutterAssets${it.groupValues[1]}")
    }
}
