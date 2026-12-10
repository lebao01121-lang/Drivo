# =========================================
# Drivo R8 / ProGuard Rules (Android)
# =========================================

# Giữ Flutter embedding & Pigeon generated channels
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class vn.drivo.** { *; }

# Giữ nguyên annotation và generic signature cho serialization (Gson/Moshi của SDK native)
-keepattributes Signature, InnerClasses, EnclosingMethod
-keepattributes RuntimeVisibleAnnotations, RuntimeVisibleParameterAnnotations

# TODO (GĐ MVP Sprint 2): bổ sung rules cụ thể theo tài liệu SDK của đối tác eKYC / thanh toán / IoT.
# Ví dụ:
# -keep class com.vnpt.** { *; }
# -keep class com.fpt.** { *; }
