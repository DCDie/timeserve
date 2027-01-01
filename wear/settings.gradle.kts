// Отдельный проект, не включён в android/: поломка часов не должна ломать релиз телефона.
// Сборка: android/gradlew -p wear assembleRelease
pluginManagement {
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

dependencyResolutionManagement {
    repositories {
        google()
        mavenCentral()
    }
}

rootProject.name = "wear"
