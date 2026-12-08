package com.fekra.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * المستخدم سمح بالمنبهات الدقيقة من إعدادات الموبايل.
 *
 * بنرجّع منبهات الأذان على طول من غير ما نستنى التطبيق يفتح، لأن ده الصوت
 * اللي بيضيع لو المنبه فضل غير دقيق. إشعارات فكرة نفسها بتترجع أول ما
 * التطبيق يرجع للواجهة، لأنها متخزنة عند البلجن مش عندنا.
 */
class ExactAlarmPermissionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        try {
            AdhanScheduler.armAll(context)
        } catch (_: Exception) {
        }
    }
}
