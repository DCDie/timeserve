plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.e_stand_assistant"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    // AGP 9 убрал блок android.resConfigs — отбор локалей переехал сюда.
    androidResources {
        localeFilters += listOf("ru", "en")
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.e_stand_assistant"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Ключ релиза не лежит в репозитории: путь и пароль берутся из окружения.
    // Относительный путь считается от корня репозитория.
    val keystorePath = System.getenv("KEYSTORE")?.takeIf { it.isNotEmpty() }
    signingConfigs {
        if (keystorePath != null) {
            create("release") {
                storeFile = rootProject.projectDir.parentFile.resolve(keystorePath)
                storePassword = System.getenv("KEYSTORE_PASS")
                keyAlias = "androiddebugkey"
                keyPassword = System.getenv("KEYSTORE_PASS")
            }
        }
    }

    buildTypes {
        release {
            // Без KEYSTORE подписываем обычным локальным debug-ключом.
            signingConfig = signingConfigs.getByName(if (keystorePath != null) "release" else "debug")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

flutter {
    source = "../.."
}

// AGP 9 убрал android.kotlinOptions; jvmTarget задаётся через Kotlin DSL.
kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    implementation("com.google.android.play:core:1.10.3")
    implementation("com.google.android.gms:play-services-wearable:20.0.1")
}
