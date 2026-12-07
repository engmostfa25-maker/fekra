package com.fekra.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.content.ContextCompat

/** المنبه ضرب: بنشغّل خدمة الأذان، وبعدين بنرجّع ترتيب المنبهات الجاية. */
class AdhanAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val name = intent.getStringExtra("name") ?: "الصلاة"
        val key = intent.getStringExtra("key") ?: "prayer"
        val service = Intent(context, AdhanService::class.java).apply {
            action = AdhanService.ACTION_PLAY
            putExtra("key", key)
            putExtra("name", name)
        }
        try {
            ContextCompat.startForegroundService(context, service)
        } catch (e: Exception) {
            // الموبايل رفض يشغّل الخدمة من الخلفية: بنسجّل السبب عشان يبان
            // للمستخدم في كارت حالة الأذان بدل ما يفضل ساكت.
            AdhanScheduler.noteError(context, "service start refused: ${e.javaClass.simpleName}")
        }
        try {
            AdhanScheduler.armAll(context)
        } catch (_: Exception) {
        }
    }
}
