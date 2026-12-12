package com.aizatfir.sadar

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import org.json.JSONObject

class FocusTimerBroadcastReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != "com.aizatfir.sadar.action.FOCUS_TIMER") return
        val sessionId = intent.getStringExtra("sessionId")?.takeIf { it.isNotBlank() } ?: return
        val active = intent.getBooleanExtra("active", false)
        val snapshot = if (active) JSONObject().apply {
            put("active", true)
            put("title", intent.getStringExtra("title") ?: "Fokus")
            put("remainingSeconds", intent.getIntExtra("remainingSeconds", 0).coerceIn(0, 43200))
            put("paused", intent.getBooleanExtra("paused", false))
            put("sessionId", sessionId)
            put("place", intent.getStringExtra("place")?.take(120) ?: "")
            put("sentAtMs", intent.getLongExtra("sentAtMs", System.currentTimeMillis()))
        } else JSONObject().put("sessionId", sessionId)
        FloatingSadarService.updateExternalTimer(active, snapshot)
    }
}
