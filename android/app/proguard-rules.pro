# Bảo toàn MainActivity & FileProvider khi R8 minify trong bản release
-keep class com.fitapp.fitapp.MainActivity { *; }
-keep class androidx.core.content.FileProvider { *; }
