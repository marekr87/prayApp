# The widget (Glance) uses WorkManager, whose database Room creates by reflection
# from the generated *_Impl class – R8 must keep its constructor
-keep class * extends androidx.room.RoomDatabase { <init>(); }
