# =========================================
# Drivo R8 / ProGuard Rules (Android Phase 4 Production Release)
# =========================================

# Giữ Flutter embedding & toàn bộ plugin registrant
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Bỏ cảnh báo R8 cho các lớp optional PlayCore Deferred Components không sử dụng trong Flutter embedding
-dontwarn com.google.android.play.core.splitcompat.**
-dontwarn com.google.android.play.core.splitinstall.**
-dontwarn com.google.android.play.core.tasks.**

# Giữ toàn bộ mã nguồn Drivo & lớp Pigeon sinh tự động (HostApi, Codec, DTO, Companion)
-keep class vn.drivo.** { *; }
-keep class vn.drivo.plugins.** { *; }
-keep interface vn.drivo.plugins.** { *; }
-keepclassmembers class vn.drivo.plugins.** {
    public *;
    private static ** codec;
}

# Giữ plugin bảo vệ màn hình nhạy cảm (`drivo_secure_screen`: ActivityAware + FLAG_SECURE + Watermark)
-keep class vn.drivo.plugins.securescreen.** { *; }

# Giữ plugin Key Access V2.0 (`drivo_key_access`: Tier-2 BLE IoT Digital Key, Tier-1 Key-box RAM session,
# AndroidKeyStore StrongBox/TEE ECDSA P-256, VendorBleIoTAdapter, MockBleVehicleBox, VendorBleSdkBridge)
-keep class vn.drivo.plugins.keyaccess.** { *; }
-keep interface vn.drivo.plugins.keyaccess.VendorBleIoTAdapter { *; }
-keep class * implements vn.drivo.plugins.keyaccess.VendorBleIoTAdapter { *; }
-keep class vn.drivo.plugins.keyaccess.MockBleVehicleBox { *; }
-keep interface vn.drivo.plugins.keyaccess.VendorBleSdkBridge { *; }
-keep class * implements vn.drivo.plugins.keyaccess.VendorBleSdkBridge { *; }
-keep class android.security.keystore.** { *; }
-dontwarn android.bluetooth.**

# Giữ plugin eKYC V2.0 (`drivo_ekyc`: CCCD NFC + ICAO 9303 e-Passport NFC + Liveness + SDK thương mại)
-keep class vn.drivo.plugins.ekyc.** { *; }
-keep interface vn.drivo.plugins.ekyc.VendorEkycSdkBridge { *; }
-keep class * implements vn.drivo.plugins.ekyc.VendorEkycSdkBridge { *; }
-dontwarn com.vnpt.**
-dontwarn com.fpt.**
-dontwarn vn.kalapa.**
-keep class com.vnpt.** { *; }
-keep class com.fpt.** { *; }
-keep class vn.kalapa.** { *; }

# Giữ AndroidX Media3 Transformer / Effect / Common (watermark video phần cứng, không dùng FFmpeg)
-keep class vn.drivo.plugins.mediawatermark.** { *; }
-keep interface vn.drivo.plugins.mediawatermark.Media3OverlayWatermarkBridge { *; }
-keep class * implements vn.drivo.plugins.mediawatermark.Media3OverlayWatermarkBridge { *; }
-keep class androidx.media3.transformer.** { *; }
-keep class androidx.media3.effect.** { *; }
-keep class androidx.media3.common.** { *; }
-dontwarn androidx.media3.**

# Giữ lớp bảo vệ runtime freeRASP / Talsec (chống root, Frida/hook, giả lập, tamper, overlay)
-dontwarn com.aheaditec.talsec_security.**
-dontwarn com.aheaditec.freerasp.**
-dontwarn com.talsec.**
-keep class com.aheaditec.talsec_security.** { *; }
-keep class com.aheaditec.freerasp.** { *; }
-keep class com.talsec.** { *; }

# Giữ Google ML Kit (On-device OCR táp-lô ODO/%SoC/Range & nhận diện văn bản cục bộ)
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.vision.** { *; }
-keep class com.google.android.odml.** { *; }
-dontwarn com.google.mlkit.**
-dontwarn com.google.android.gms.vision.**
-dontwarn com.google.android.odml.**

# Giữ Drift / SQLite native bindings (`sqlite3_flutter_libs`) & cấu trúc serialization (Riverpod/Freezed/Dio)
-keep class com.simolus3.sqlite3.** { *; }
-keep class eu.simonbinder.sqlite3.** { *; }
-dontwarn com.simolus3.sqlite3.**
-dontwarn eu.simonbinder.sqlite3.**
-keep class okhttp3.** { *; }
-keep class okio.** { *; }
-dontwarn okhttp3.**
-dontwarn okio.**
-dontwarn org.conscrypt.**
-dontwarn org.bouncycastle.**
-dontwarn org.openjsse.**

# Giữ Background Downloader / WorkManager, Secure Storage (Tink/Keystore) & Biometric (local_auth)
-keep class com.bbflight.background_downloader.** { *; }
-keep class androidx.work.** { *; }
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-keep class com.google.crypto.tink.** { *; }
-keep class androidx.biometric.** { *; }
-dontwarn com.bbflight.background_downloader.**
-dontwarn com.google.crypto.tink.**
-dontwarn com.google.errorprone.annotations.**
-dontwarn javax.annotation.**

# Tắt log debug/verbose ở tầng Android native trong bản phát hành release (Luật BVDLCN 91/2025)
-assumenosideeffects class android.util.Log {
    public static int v(...);
    public static int d(...);
    public static int i(...);
}

# Giữ nguyên annotation, Kotlin Metadata và generic signature cho serialization (Gson/Moshi/Pigeon/Freezed)
-keepattributes Signature, InnerClasses, EnclosingMethod
-keepattributes RuntimeVisibleAnnotations, RuntimeVisibleParameterAnnotations
-keep class kotlin.Metadata { *; }
