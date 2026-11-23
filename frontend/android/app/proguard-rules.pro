# Aturan R8/ProGuard untuk build release Android Isyaratify.

# 1. MediaPipe Tasks Vision (0.10.14) membawa dependensi transitif auto-value
#    annotation processor yang merujuk paket JDK desktop javax.lang.model.*.
-dontwarn javax.lang.model.**
-dontwarn com.google.auto.value.processor.**
-dontwarn autovalue.shaded.**
-dontwarn com.google.mediapipe.proto.**

# 2. Pertahankan kelas JNI & callback native MediaPipe Tasks Vision + Protobuf
#    agar tidak terhapus oleh R8 saat minifikasi release APK.
-keep class com.google.mediapipe.** { *; }
-keep class com.google.protobuf.** { *; }
