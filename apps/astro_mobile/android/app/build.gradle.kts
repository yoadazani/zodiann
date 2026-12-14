plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.zodiann.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.zodiann.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // ZOD-NFR-011: Android 7.0, see docs/decisions/ZOD-NFR-011-supported-android-versions.md
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        debug {
            // A device test build gets its own application id, so it installs
            // beside the app instead of over it, and the app and its data are
            // left alone. Only with the `zodiannDeviceTest` property, as in
            // `flutter build apk -PzodiannDeviceTest=true`; every other
            // debug and release build keeps `applicationId`.
            if (providers.gradleProperty("zodiannDeviceTest").isPresent) {
                applicationIdSuffix = ".devicetest"
            }
        }
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

// The same for a profile build (ZOD-NFR-002): frame times are measured on one,
// and it must not replace the installed app. It is set on the app's variant,
// not the build type: Flutter copies the app's profile build type to every
// plugin library, and a library refuses an application id suffix.
androidComponents {
    onVariants(selector().withBuildType("profile")) { variant ->
        if (providers.gradleProperty("zodiannDeviceTest").isPresent) {
            variant.applicationId.set("com.zodiann.app.devicetest")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
