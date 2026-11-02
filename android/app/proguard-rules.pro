# Room (pulled in by play-services-ads -> androidx.work) creates generated
# *_Impl database classes by reflection. R8 full mode strips their no-arg
# constructors, which crashes release builds at startup in WorkManagerInitializer.
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
