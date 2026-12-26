import java.util.Properties
import org.gradle.api.GradleException

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasKeystoreProperties = keystorePropertiesFile.exists()
if (hasKeystoreProperties) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

val resolvedApplicationId =
    ((project.findProperty("beautyApplicationId") as String?)?.trim()?.takeIf { it.isNotEmpty() })
        ?: "com.example.beauty"
val resolvedLinkDomain =
    ((project.findProperty("linkDomain") as String?)?.trim()?.takeIf { it.isNotEmpty() })
        ?: "beauty.example"

android {
    namespace = "com.example.beauty"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = resolvedApplicationId
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["linkDomain"] = resolvedLinkDomain
    }

    signingConfigs {
        if (hasKeystoreProperties) {
            create("release") {
                storeFile = keystoreProperties.getProperty("storeFile")?.let { file(it) }
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    flavorDimensions += "environment"
    productFlavors {
        create("dev") {
            dimension = "environment"
            applicationIdSuffix = ".dev"
        }
        create("staging") {
            dimension = "environment"
            applicationIdSuffix = ".staging"
        }
        create("prod") {
            dimension = "environment"
        }
    }

    buildTypes {
        getByName("release") {
            // Production builds fail closed below if android/key.properties is missing.
            signingConfig = if (hasKeystoreProperties) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

gradle.taskGraph.whenReady {
    val buildingProdRelease = allTasks.any { task ->
        val name = task.name.lowercase()
        name.contains("prod") && name.contains("release") &&
            (name.startsWith("assemble") || name.startsWith("bundle") || name.startsWith("package"))
    }
    if (buildingProdRelease) {
        val missingKeyFields = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
            .filter { key -> keystoreProperties.getProperty(key).isNullOrBlank() }
        if (!hasKeystoreProperties || missingKeyFields.isNotEmpty()) {
            throw GradleException(
                "Prod release requires android/key.properties with storeFile, storePassword, keyAlias, and keyPassword (OD-06).",
            )
        }
        if (resolvedApplicationId == "com.example.beauty") {
            throw GradleException(
                "Prod release cannot use placeholder applicationId com.example.beauty. Pass -PbeautyApplicationId=<final_id> (OD-06).",
            )
        }
        if (resolvedLinkDomain == "beauty.example") {
            throw GradleException(
                "Prod release cannot use placeholder linkDomain beauty.example. Pass -PlinkDomain=<final_domain> (OD-05).",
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
