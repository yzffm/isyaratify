# Aturan R8/ProGuard untuk build release Android Isyaratify.

# 1. MediaPipe Tasks Vision (0.10.14) membawa dependensi transitif auto-value
#    annotation processor yang merujuk paket JDK desktop javax.lang.model.*.
-dontwarn javax.lang.model.**
-dontwarn com.google.auto.value.processor.**
-dontwarn autovalue.shaded.**

# 2. Flutter wrapper & engine
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class com.isyaratify.app.** { *; }

# 3. MediaPipe Tasks Vision & JNI reflection classes
-keep class com.google.mediapipe.** { *; }
-keep interface com.google.mediapipe.** { *; }
-dontwarn com.google.mediapipe.**
-dontwarn com.google.mediapipe.proto.**

# 4. Protobuf (used internally by MediaPipe Tasks calculator graphs)
-keep class com.google.protobuf.** { *; }
-dontwarn com.google.protobuf.**

# 5. CameraX & Guava ListenableFuture
-keep class androidx.camera.** { *; }
-keep interface androidx.camera.** { *; }
-dontwarn androidx.camera.**
-keep class com.google.common.util.concurrent.** { *; }
-dontwarn com.google.common.util.concurrent.**

# 6. Keep all native JNI methods and @Keep annotated classes/members
-keep @androidx.annotation.Keep class * { *; }
-keepclasseswithmembernames class * {
    native <methods>;
}
