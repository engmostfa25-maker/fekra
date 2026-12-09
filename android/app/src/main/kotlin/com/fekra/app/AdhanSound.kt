package com.fekra.app

import android.content.Context
import android.net.Uri
import android.util.Log
import androidx.core.content.FileProvider
import java.io.File

/**
 * ملف صوت الأذان اللي بيتحط على قناة التنبيه نفسها.
 *
 * السبب: القناة بتاخد Uri، والملف جوه الـ APK مش Uri. بننسخه مرة واحدة على
 * مساحة التطبيق وندّي النظام Uri من FileProvider. لو النسخ أو الفتح فشل،
 * بنسجّل سطر واضح — الفشل الساكت هنا معناه أذان من غير صوت والمستخدم مش
 * عارف ليه.
 */
object AdhanSound {
    private const val TAG = "FekraAdhanSound"
    private const val ASSET = "flutter_assets/assets/sounds/adhan.mp3"
    private const val FILE_NAME = "adhan_alert.mp3"

    /** نسخة جاهزة للقراءة، أو null لو حصلت مشكلة (وبنسجّلها). */
    fun uri(context: Context): Uri? {
        return try {
            val dir = File(context.filesDir, "sounds").apply { mkdirs() }
            val target = File(dir, FILE_NAME)
            if (!target.exists() || target.length() < 100_000L) {
                context.assets.open(ASSET).use { input ->
                    target.outputStream().use { out -> input.copyTo(out) }
                }
            }
            if (target.length() < 100_000L) {
                Log.w(TAG, "adhan file too small after copy: ${target.length()} bytes")
                return null
            }
            val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", target)
            // نتأكد إن النظام يقدر يفتحه فعلاً: Uri سليم نظرياً ومش مقروء
            // عملياً = قناة صامتة من غير أي رسالة.
            val ok = try {
                context.contentResolver.openFileDescriptor(uri, "r")?.use { true } ?: false
            } catch (e: Exception) {
                Log.w(TAG, "adhan uri cannot be opened: ${e.javaClass.simpleName}")
                false
            }
            if (ok) uri else null
        } catch (e: Exception) {
            Log.w(TAG, "adhan sound unavailable: ${e.javaClass.simpleName} ${e.message}")
            null
        }
    }
}
