plugins {
    id("com.android.application") version "9.3.3"
    id("org.jetbrains.kotlin.plugin.compose") version "2.3.21"
    id("org.jetbrains.kotlin.plugin.serialization") version "2.3.21"
}

// Версия общая с телефоном: pubspec.yaml в корне репозитория.
val version = Regex("""(?m)^version:\s*([^+\s]+)\+(\d+)""")
    .find(rootDir.parentFile.resolve("pubspec.yaml").readText())!!

android {
    namespace = "com.example.e_stand_assistant.wear"
    compileSdk = 37

    defaultConfig {
        // Data Layer связывает только приложения с одним id и одной подписью.
        applicationId = "com.example.e_stand_assistant"
        minSdk = 30
        targetSdk = 36
        // Коды в Google Play общие для телефона и часов и не должны совпадать.
        versionCode = 100_000_000 + version.groupValues[2].toInt()
        versionName = version.groupValues[1]
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures { compose = true }

    // Та же подпись, что в android/app/build.gradle.kts.
    val keystorePath = System.getenv("KEYSTORE")?.takeIf { it.isNotEmpty() }
    signingConfigs {
        if (keystorePath != null) {
            create("release") {
                storeFile = rootDir.parentFile.resolve(keystorePath)
                storePassword = System.getenv("KEYSTORE_PASS")
                keyAlias = "androiddebugkey"
                keyPassword = System.getenv("KEYSTORE_PASS")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (keystorePath != null) "release" else "debug")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }
}

dependencies {
    implementation("androidx.activity:activity-compose:1.13.1")
    implementation("androidx.wear.compose:compose-material3:1.7.2")
    implementation("androidx.wear.compose:compose-foundation:1.7.2")
    implementation("androidx.wear.compose:compose-navigation:1.7.2")
    implementation("androidx.wear.tiles:tiles:1.6.2")
    implementation("androidx.wear.protolayout:protolayout:1.4.2")
    implementation("androidx.wear.protolayout:protolayout-material3:1.4.2")
    implementation("androidx.concurrent:concurrent-futures:1.3.0")
    implementation("com.google.android.gms:play-services-wearable:20.0.1")
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.9.0")
    testImplementation("junit:junit:4.13.2")
}
