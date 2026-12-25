# R8 rules the callora package brings to every app that uses it (consumer rules).
# An app needs no rules of its own for callora.

# Jackson reads and writes the call data (Data, Call, ...) by reflection, and
# the plugin looks classes up by name. Renaming or stripping them would break
# incoming calls, the active-call list and the call events.
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod,Exceptions
-keep class com.alam.callora.** { *; }
-keep class com.fasterxml.jackson.** { *; }
-keepclassmembers class * {
    @com.fasterxml.jackson.annotation.* <fields>;
    @com.fasterxml.jackson.annotation.* <methods>;
    @com.fasterxml.jackson.annotation.* <init>(...);
}
-dontwarn com.fasterxml.jackson.databind.**
-dontwarn java.beans.**
-dontwarn org.w3c.dom.bootstrap.**

# OkHttp refers to TLS providers that are optional.
-dontwarn org.conscrypt.**
-dontwarn org.bouncycastle.**
-dontwarn org.openjsse.**
