plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "app.mobin.mobin"
    // (flutter_local_notifications 23 and androidx.core 1.19 compile against Android 37)
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // (the plans' reminders: flutter_local_notifications needs the newer Java library on older Android)
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // The store's package is mobin.app (the one registered in Play Console). A trial build takes a suffix and a name of
        // its own (MOBIN_ID_SUFFIX, MOBIN_APP_NAME), so it installs beside the published app and never replaces it.
        applicationId = "mobin.app" + (System.getenv("MOBIN_ID_SUFFIX") ?: "")
        manifestPlaceholders["appName"] = System.getenv("MOBIN_APP_NAME") ?: "مبين"
        // (the build for Huawei's store signs in to Google in the browser: MOBIN_GOOGLE_CLIENT is the client's id without
        // «.apps.googleusercontent.com»; the other builds have none, and the name below is never called)
        manifestPlaceholders["googleScheme"] =
            System.getenv("MOBIN_GOOGLE_CLIENT").let { if (it.isNullOrEmpty()) "app.mobin.google" else "com.googleusercontent.apps.$it" }
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // Quran Lab's SDK (the recitation) needs Android 8.0 (API 26).
        minSdk = maxOf(flutter.minSdkVersion, 26)
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // The store's file is signed with the upload key Play Console knows: the build is told where the key is and its words
    // through the environment (MOBIN_UPLOAD_STORE, MOBIN_UPLOAD_STORE_PASSWORD, MOBIN_UPLOAD_KEY_ALIAS,
    // MOBIN_UPLOAD_KEY_PASSWORD: the repository's secrets, never in the repository). MOBIN_UNSIGNED=1 leaves the file
    // unsigned, to be signed where the key is kept. With neither, a build is signed as a trial.
    val uploadStore: String? = System.getenv("MOBIN_UPLOAD_STORE")
    signingConfigs {
        if (!uploadStore.isNullOrEmpty()) {
            create("upload") {
                storeFile = file(uploadStore)
                storePassword = System.getenv("MOBIN_UPLOAD_STORE_PASSWORD")
                keyAlias = System.getenv("MOBIN_UPLOAD_KEY_ALIAS")
                keyPassword = System.getenv("MOBIN_UPLOAD_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = when {
                !uploadStore.isNullOrEmpty() -> signingConfigs.getByName("upload")
                System.getenv("MOBIN_UNSIGNED") == "1" -> null
                else -> signingConfigs.getByName("debug")
            }
            // (the app's own keep rules, beside Flutter's: what R8 must not remove, see proguard-rules.pro)
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
