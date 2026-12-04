# R-135 S0 (V1 plan, D-651): R8 keep rules for the RELEASE variant (shrinking measured by the manual size-report workflow).
# Flutter and most plugins ship their own consumer rules; these cover reflection users and Sedi's own native code.
-keepattributes Signature,*Annotation*,InnerClasses,EnclosingMethod

# Sedi's own native code (app + the sedi_tray plugin: notification receivers, background runner, grown notification)
-keep class com.sedi.** { *; }

# flutter_local_notifications (Gson reflection on its stored notification models)
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keep class com.google.gson.** { *; }

# flutter_reactive_ble (protobuf-lite generated messages are read by reflection)
-keep class com.signify.hue.** { *; }
-keepclassmembers class * extends com.google.protobuf.GeneratedMessageLite {
    <fields>;
}

-dontwarn com.google.errorprone.annotations.**
-dontwarn javax.annotation.**
-dontwarn org.checkerframework.**
-dontwarn kotlin.**
