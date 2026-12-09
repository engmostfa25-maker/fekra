plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.fekra.app"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.fekra.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        // CI sets GITHUB_RUN_NUMBER so every build has a higher versionCode.
        versionCode = System.getenv("GITHUB_RUN_NUMBER")?.toIntOrNull()?.plus(100) ?: flutter.versionCode
        versionName = flutter.versionName

        // السايدلود لموبايلات حقيقية بس: arm64-v8a (كل موبايل حديث) و
        // armeabi-v7a (الموبايلات القديمة). نسخة x86_64 بتتبني للمحاكي
        // لوحده لما نحتاجها، ومش بتتحط في الملف اللي بيتركّب على جهاز.
    }

    // Release signing. DEVELOPMENT KEY ONLY: android/ci/fekra-dev.jks is committed to
    // this public repo on purpose so every CI build carries the SAME signature and
    // APKs update in place. Anyone can sign with it, so it is NOT the Play key.
    // Play App Signing holds the real key at publish time; rotate before launch.
    // Environment variables (FEKRA_KEYSTORE_PATH etc.) override it if ever supplied.
    val envKeystore = System.getenv("FEKRA_KEYSTORE_PATH")
    signingConfigs {
        create("release") {
            if (envKeystore != null && file(envKeystore).exists()) {
                storeFile = file(envKeystore)
                storePassword = System.getenv("FEKRA_KEYSTORE_PASSWORD")
                keyAlias = System.getenv("FEKRA_KEY_ALIAS")
                keyPassword = System.getenv("FEKRA_KEY_PASSWORD")
            } else {
                storeFile = file("../ci/fekra-dev.jks")
                storePassword = "fekra-dev-key"
                keyAlias = "fekradev"
                keyPassword = "fekra-dev-key"
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }

    lint {
        abortOnError = false
        checkReleaseBuilds = false
    }

    // السايدلود لموبايلات حقيقية بس: نسخة x86_64 بتتبني للمحاكي وبتتشال من
    // الملف النهائي. abiFilters في defaultConfig مش كفاية لأن Flutter بيحط
    // قايمته بنفسه، فبنستثني المكتبات وقت التغليف: ~28 ميجا أقل في الملف.
    packaging {
        jniLibs {
            excludes += listOf("lib/x86_64/**")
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
