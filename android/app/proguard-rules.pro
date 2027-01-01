# حماية فئات جدولة الإشعارات (flutter_local_notifications) و Gson من الحذف في بناء Release
-keep class com.dexterous.** { *; }
-keep class com.google.gson.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.ghallab.muslimcompanion.** { *; }
-keep class * implements androidx.startup.Initializer { public <init>(); }
