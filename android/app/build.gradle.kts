import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing comes from android/key.properties (gitignored) or, in CI,
// from environment variables. Neither exists in the repo: the upload key is
// created and kept by hand, never committed. With neither present, release
// builds fall back to the committed debug keystore, which is what the
// Obtainium/GitHub releases have always used, so local builds keep working.
//
// key.properties:
//   storeFile=/absolute/path/to/upload-keystore.jks
//   storePassword=...
//   keyAlias=upload
//   keyPassword=...
// Env vars (same meaning): PICOPAGES_KEYSTORE_PATH, PICOPAGES_KEYSTORE_PASSWORD,
// PICOPAGES_KEY_ALIAS, PICOPAGES_KEY_PASSWORD.
val keyProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}

fun signingValue(property: String, env: String): String? =
    (keyProperties.getProperty(property) ?: System.getenv(env))?.takeIf { it.isNotBlank() }

val releaseStoreFile = signingValue("storeFile", "PICOPAGES_KEYSTORE_PATH")
val hasReleaseKey = releaseStoreFile != null && file(releaseStoreFile).exists()

android {
    namespace = "com.picopages.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.picopages.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        // Debug builds need a stable signing identity across machines and
        // CI runs — without this, AGP falls back to an implicit
        // ~/.android/debug.keystore that's freshly (and differently)
        // auto-generated on every fresh environment (like a GitHub Actions
        // runner), so each CI-built APK ends up signed with a different
        // key and can't be installed as an update over the last one. This
        // keystore is debug-only — never used for release signing.
        getByName("debug") {
            storeFile = file("debug.keystore")
            storePassword = "android"
            keyAlias = "androiddebugkey"
            keyPassword = "android"
        }
        if (hasReleaseKey) {
            create("release") {
                storeFile = file(releaseStoreFile!!)
                storePassword = signingValue("storePassword", "PICOPAGES_KEYSTORE_PASSWORD")
                keyAlias = signingValue("keyAlias", "PICOPAGES_KEY_ALIAS")
                keyPassword = signingValue("keyPassword", "PICOPAGES_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            // The real upload key when one is configured (see the top of
            // this file); otherwise the committed debug key.
            signingConfig = signingConfigs.getByName(if (hasReleaseKey) "release" else "debug")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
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
