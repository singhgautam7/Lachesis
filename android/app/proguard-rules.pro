# Isar models
-keep class **.isar.** { *; }
# Widget providers and receivers are named in the manifest and by string.
-keep class com.grs.lachesis.widgets.** { *; }
-keep class * extends android.appwidget.AppWidgetProvider { *; }
-dontwarn com.google.android.play.core.**
