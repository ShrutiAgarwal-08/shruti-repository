# OkHttp / Okio (used by uCrop in image_cropper)
-dontwarn okhttp3.**
-keep class okhttp3.** { *; }

-dontwarn okio.**
-keep class okio.** { *; }

# uCrop classes
-keep class com.yalantis.ucrop.** { *; }

# Extra: suppress warnings seen in missing_rules.txt
-dontwarn okhttp3.Call
-dontwarn okhttp3.Dispatcher
-dontwarn okhttp3.OkHttpClient
-dontwarn okhttp3.Request$Builder
-dontwarn okhttp3.Request
-dontwarn okhttp3.Response
-dontwarn okhttp3.ResponseBody
