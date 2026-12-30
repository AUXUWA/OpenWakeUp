# OpenWakeUp Android R8 / ProGuard keep rules
-keep class com.openwakeup.openwakeup.** { *; }

# Keep Flutter embedding & plugins invoked via reflection / JNI
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**
