package com.fekra.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** بعد ما الموبايل يرستّر، المنبهات بتتمسح من النظام: بنرجّعها من المخزّن. */
class AdhanBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        try {
            AdhanScheduler.armAll(context)
        } catch (_: Exception) {
        }
    }
}
