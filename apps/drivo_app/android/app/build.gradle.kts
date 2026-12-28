import java.util.Properties

plugins {
    id("com.android.application")
    // Flutter Gradle Plugin phải đứng sau Android và Kotlin Gradle plugin.
    id("dev.flutter.flutter-gradle-plugin")
}

// Đọc thông tin ký ứng dụng từ android/key.properties (tệp này nằm trong .gitignore).
// Trên CI có key.properties + keystore thật sẽ dùng production signing;
// trên máy phát triển cục bộ không có key.properties, tự động fallback sang debug signing
// để vẫn kiểm chứng được R8 minify/shrink, obfuscate và kích thước AAB < 40 MB.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
var hasValidReleaseKeystore = false
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
    val storeFilePath = keystoreProperties.getProperty("storeFile")
    val storePassword = keystoreProperties.getProperty("storePassword")
    val keyAlias = keystoreProperties.getProperty("keyAlias")
    val keyPassword = keystoreProperties.getProperty("keyPassword")
    hasValidReleaseKeystore =
        !storeFilePath.isNullOrBlank() &&
            rootProject.file(storeFilePath).exists() &&
            !storePassword.isNullOrBlank() &&
            !keyAlias.isNullOrBlank() &&
            !keyPassword.isNullOrBlank()
}

android {
    namespace = "vn.drivo.drivo_app"
    // Chuẩn Google Play 2026: compileSdk 36, targetSdk 36, minSdk 26, NDK r28+ (hỗ trợ 16 KB page size).
    compileSdk = 36
    ndkVersion = "28.2.13676358"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "vn.drivo.app"
        minSdk = 26
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        missingDimensionStrategy("env", "dev")
    }

    buildFeatures {
        resValues = true
    }

    lint {
        // Giữ tương thích build release trên JDK 17 (tránh lỗi AGP Lint CommentDetector dùng API JDK 21 ở plugin bên thứ ba).
        checkReleaseBuilds = false
        abortOnError = false
    }

    packaging {
        jniLibs {
            // Đảm bảo thư viện native (.so) không nén & căn chỉnh đúng chuẩn 16 KB page size Android 15/16+.
            useLegacyPackaging = false
        }
    }

    flavorDimensions += "env"
    productFlavors {
        create("dev") {
            dimension = "env"
            isDefault = true
            applicationIdSuffix = ".dev"
            versionNameSuffix = "-dev"
            resValue("string", "app_name", "Drivo DEV")
        }
        create("staging") {
            dimension = "env"
            applicationIdSuffix = ".stg"
            versionNameSuffix = "-stg"
            resValue("string", "app_name", "Drivo STG")
        }
        create("prod") {
            dimension = "env"
            resValue("string", "app_name", "Drivo")
        }
    }

    signingConfigs {
        if (hasValidReleaseKeystore) {
            create("release") {
                val storeFilePath = keystoreProperties.getProperty("storeFile")
                storeFile = rootProject.file(storeFilePath)
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        debug {
            isMinifyEnabled = false
        }
        release {
            signingConfig = if (hasValidReleaseKeystore) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            isMinifyEnabled = true
            isShrinkResources = true
            // Bản prod release chuẩn Google Play 2026 (Android 8+/minSdk 26, 64-bit arm64-v8a 16 KB page-size)
            // kèm bảng ký hiệu SYMBOL_TABLE gọn cho Play Console Crashlytics và giữ kích thước AAB < 40 MB.
            ndk {
                debugSymbolLevel = "SYMBOL_TABLE"
            }
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

androidComponents {
    // Bản phát hành release chỉ đóng gói chuẩn 64-bit arm64-v8a (Google Play 2026 + 16 KB page size, minSdk 26)
    // để giữ dung lượng app-prod-release.aab < 40 MB; bản debug vẫn giữ đủ ABI (gồm x86_64) cho máy ảo dev.
    onVariants(selector().withBuildType("release")) { variant ->
        variant.packaging.jniLibs.excludes.addAll(
            listOf(
                "**/x86/**",
                "**/x86_64/**",
                "**/armeabi-v7a/**",
            ),
        )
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
