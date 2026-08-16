import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseSigningProperties = Properties()
val releaseSigningPropertiesFile = rootProject.file("key.properties")
if (releaseSigningPropertiesFile.exists()) {
    releaseSigningPropertiesFile.inputStream().use { input ->
        releaseSigningProperties.load(input)
    }
}
val releaseStoreFile = releaseSigningProperties.getProperty("storeFile")?.trim().orEmpty()
val releaseStorePassword = releaseSigningProperties.getProperty("storePassword")?.trim().orEmpty()
val releaseKeyAlias = releaseSigningProperties.getProperty("keyAlias")?.trim().orEmpty()
val releaseKeyPassword = releaseSigningProperties.getProperty("keyPassword")?.trim().orEmpty()
val hasReleaseSigning =
    releaseStoreFile.isNotEmpty() &&
        releaseStorePassword.isNotEmpty() &&
        releaseKeyAlias.isNotEmpty() &&
        releaseKeyPassword.isNotEmpty() &&
        rootProject.file(releaseStoreFile).exists()
val requireReleaseSigning =
    System.getenv("ZHIYI_REQUIRE_RELEASE_SIGNING")?.equals("true", ignoreCase = true) == true

if (requireReleaseSigning && !hasReleaseSigning) {
    throw GradleException(
        "Formal release signing is missing. Run setup_release_signing.ps1 first.",
    )
}

val isDirectTestBuild = gradle.startParameter.taskNames.any {
    it.contains("DirectTest", ignoreCase = true)
}
val agconnectFile = if (isDirectTestBuild) {
    file("src/directTest/agconnect-services.json")
} else {
    file("agconnect-services.json")
}
require(agconnectFile.exists()) {
    "${agconnectFile.path} is required for Huawei ASR"
}
val huaweiApiKey =
    Regex("\"api_key\"\\s*:\\s*\"([^\"]+)\"")
        .find(agconnectFile.readText())
        ?.groupValues
        ?.get(1)
        ?: error("client/api_key is missing from agconnect-services.json")
val huaweiAppId =
    Regex("\"app_id\"\\s*:\\s*\"([^\"]+)\"")
        .find(agconnectFile.readText())
        ?.groupValues
        ?.get(1)
        ?: error("client/app_id is missing from agconnect-services.json")
val escapedHuaweiApiKey =
    huaweiApiKey.replace("\\", "\\\\").replace("\"", "\\\"")
val generatedAgconnectAssets = layout.buildDirectory.dir("generated/agconnect/assets")
val copyAgconnectServices by tasks.registering(Copy::class) {
    from(agconnectFile)
    into(generatedAgconnectAssets)
    rename { "agconnect-services.json" }
}

android {
    namespace = "com.zhiyibanlao.zhiyi_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        multiDexEnabled = true
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.zhiyibanlao.zhiyi_app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["appLabel"] = "智忆伴老"
        buildConfigField(
            "String",
            "HUAWEI_API_KEY",
            "\"$escapedHuaweiApiKey\"",
        )
        buildConfigField(
            "String",
            "HUAWEI_APP_ID",
            "\"$huaweiAppId\"",
        )
    }

    buildFeatures {
        buildConfig = true
    }

    signingConfigs {
        create("release") {
            if (hasReleaseSigning) {
                storeFile = rootProject.file(releaseStoreFile)
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    flavorDimensions += "distribution"
    productFlavors {
        create("standard") {
            dimension = "distribution"
            manifestPlaceholders["appLabel"] = "智忆伴老"
        }
        create("edgeTest") {
            dimension = "distribution"
            versionNameSuffix = "-edge-test"
            manifestPlaceholders["appLabel"] = "智忆伴老-Edge测试"
        }
        create("production") {
            dimension = "distribution"
            manifestPlaceholders["appLabel"] = "智忆伴老"
        }
        create("directTest") {
            dimension = "distribution"
            applicationIdSuffix = ".directtest"
            versionNameSuffix = "-direct-test"
            manifestPlaceholders["appLabel"] = "智忆伴老-直连测试"
        }
    }

    sourceSets {
        getByName("main").assets.srcDir(generatedAgconnectAssets.get().asFile)
    }

    buildTypes {
        release {
            // Huawei ASR bundles optional vendor/network classes. Keep the
            // release artifact reliable across Huawei and non-Huawei devices;
            // R8 otherwise fails on those optional references.
            isMinifyEnabled = false
            isShrinkResources = false
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
            } else {
                // Debug-only fallback keeps local development builds usable.
                // build_production_release.cmd sets ZHIYI_REQUIRE_RELEASE_SIGNING=true,
                // so a formal artifact can never silently use the debug key.
                signingConfigs.getByName("debug")
            }
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    implementation("com.huawei.hms:ml-computer-voice-asr-plugin:3.9.0.300")
    implementation("com.huawei.hms:ml-computer-voice-asr:3.9.0.300")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

tasks.named("preBuild") {
    dependsOn(copyAgconnectServices)
}
