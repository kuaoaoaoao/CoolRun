# kotlinx.serialization models are referenced by serializers; keep them for release builds.
-keepattributes *Annotation*, InnerClasses
-dontnote kotlinx.serialization.**
-keepclassmembers class com.coolrun.core.model.** {
    *** Companion;
}
-keepclasseswithmembers class com.coolrun.core.model.** {
    kotlinx.serialization.KSerializer serializer(...);
}
