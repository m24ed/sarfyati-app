import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

val signingProperties = Properties().apply {
    val keyFile = rootProject.file("key.properties")
    if (keyFile.exists()) keyFile.inputStream().use { load(it) }
}
val localTestingSigning = providers.gradleProperty("localTestingSigning").orNull == "true"

android {
    namespace = "net.astraiq.sarfiati"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "net.astraiq.sarfiati"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        // Keep the public store version concise while versionCode tracks builds.
        versionName = "2.4"
    }

    signingConfigs {
        create("production") {
            if (signingProperties.isNotEmpty()) {
                keyAlias = signingProperties.getProperty("keyAlias")
                keyPassword = signingProperties.getProperty("keyPassword")
                storeFile = file(signingProperties.getProperty("storeFile"))
                storePassword = signingProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (localTestingSigning) "debug" else "production")
        }
    }
}

flutter {
    source = "../.."
}

// Never silently distribute a debug-signed store bundle.
tasks.configureEach {
    if (name == "validateSigningRelease") {
        doFirst {
            if (!localTestingSigning && signingProperties.isEmpty()) {
                throw GradleException("Configure android/key.properties with the production upload key. Debug signing is allowed only with -PlocalTestingSigning=true for local phone updates.")
            }
        }
    }
}
