// Android application module configuration: Flutter plugin wiring, package
// identity, SDK levels, build variants, and APK signing settings.
plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.neuro_script"
    compileSdk = maxOf(flutter.compileSdkVersion, 35)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    androidResources {
        // Avoid compressing binary assets used by ML Kit OCR models
        noCompress += listOf("bin", "json", "otf", "frag", "tflite", "binarypb", "pb", "gguf", "onnx")
    }
    packaging {
        jniLibs {
            // Qwen3 runs on CPU (gpuLayers = 0). Keep the CPU backend and
            // build one universal APK with all supported ABIs.
            excludes += "**/libggml-vulkan.so"
            useLegacyPackaging = true
        }
    }

    defaultConfig {
        applicationId = "ai.neuroscript.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }
    val releaseStore = System.getenv("NEUROSCRIPT_RELEASE_STORE")
    signingConfigs {
        if (!releaseStore.isNullOrBlank()) {
            create("distribution") {
                storeFile = file(releaseStore)
                storePassword = requireNotNull(System.getenv("NEUROSCRIPT_STORE_PASSWORD"))
                keyAlias = requireNotNull(System.getenv("NEUROSCRIPT_KEY_ALIAS"))
                keyPassword = requireNotNull(System.getenv("NEUROSCRIPT_KEY_PASSWORD"))
            }
        }
    }
    buildTypes {
        release {
            // Existing private installs must retain their original signer.
            signingConfig = signingConfigs.getByName(if (releaseStore.isNullOrBlank()) "debug" else "distribution")
            // ML Kit text recognition uses dependency injection inside its init
            // ContentProvider. R8 removes required obfuscated bindings and crashes
            // before Flutter starts, so keep Android libraries intact. Flutter's
            // release build still AOT-compiles Dart; ABI splits trim native payloads.
            isMinifyEnabled = false
            isShrinkResources = false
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
