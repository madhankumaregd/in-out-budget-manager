# Let Flutter & Firebase AAR consumer rules govern R8 keep policies instead of blanket wildcards
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**
-dontwarn com.google.android.play.core.**
-dontwarn io.flutter.embedding.engine.deferredcomponents.**

# R8 Optimizations
-allowaccessmodification
-repackageclasses 'o'

# Native & JNI bindings
-keepclasseswithmembernames class * {
    native <methods>;
}

-keepclassmembers class * extends java.lang.Enum {
    public static **[] values();
    public static ** valueOf(java.lang.String);
}

