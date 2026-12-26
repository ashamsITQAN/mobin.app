# Release shrinking (R8). Quran Lab's SDK brings WorkManager, whose start-up (androidx.startup) makes its Room
# database by reflection: AGP 9's stricter R8 removes the generated database's constructor, and the app closed at
# launch («Failed to create an instance of class androidx.work.impl.WorkDatabase», 18 Dec 2026).
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
