import java.time.LocalDate
import java.time.format.DateTimeParseException
import java.util.Base64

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

// ZOD-ABT-001: a release build must carry its build date, which the About
// screen shows. The date arrives as a compile-time Dart define that
// `tool/build_release.dart` sets; Flutter passes the defines to Gradle as the
// `dart-defines` property (each `KEY=value` base64-encoded, joined by commas).
// A release assemble or bundle without a valid ISO `ZODIANN_BUILD_DATE` fails
// here, with the way to build it. Checked once the task graph is known, so
// IDE sync, `dependencies`, and every non-release build are left alone.
gradle.taskGraph.whenReady {
    val releaseTask = Regex("^(assemble|bundle)(.*)Release$")
    if (allTasks.none { releaseTask.matches(it.name) }) return@whenReady
    val defines = (project.findProperty("dart-defines") as String?)
        ?.split(",")
        .orEmpty()
        .mapNotNull { entry ->
            try {
                String(Base64.getDecoder().decode(entry), Charsets.UTF_8)
            } catch (e: IllegalArgumentException) {
                null
            }
        }
    // The last one wins, as in `String.fromEnvironment`.
    val date = defines
        .lastOrNull { it.startsWith("ZODIANN_BUILD_DATE=") }
        ?.substringAfter("=")
    val valid = date != null && Regex("^\\d{4}-\\d{2}-\\d{2}$").matches(date) &&
        try {
            LocalDate.parse(date)
            true
        } catch (e: DateTimeParseException) {
            false
        }
    if (!valid) {
        throw GradleException(
            "A release build needs its build date (ZODIANN_BUILD_DATE, an ISO " +
                "date). Build it with: dart run apps/astro_mobile/tool/build_release.dart " +
                "apk --release (or appbundle --release)"
        )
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
