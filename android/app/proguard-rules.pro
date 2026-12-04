# Room databases are created by reflection (Class.forName(name + "_Impl")).
# WorkManager (pulled in by Google Mobile Ads) uses one; without these
# rules R8 strips the generated constructor and the release build crashes
# on start-up with "Failed to create an instance of WorkDatabase".
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
-keep class androidx.work.impl.** extends androidx.room.RoomDatabase { *; }
