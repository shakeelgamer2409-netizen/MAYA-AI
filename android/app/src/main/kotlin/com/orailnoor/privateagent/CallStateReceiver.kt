package com.orailnoor.privateagent

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.telephony.TelephonyManager
import android.util.Log

class CallStateReceiver : BroadcastReceiver() {
    companion object {
        var eventListener: ((Map<String, Any>) -> Unit)? = null
        private var lastState: String = ""
        private var lastTimestamp: Long = 0L
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != TelephonyManager.ACTION_PHONE_STATE_CHANGED) return
        val state = intent.getStringExtra(TelephonyManager.EXTRA_STATE) ?: return
        @Suppress("DEPRECATION")
        val incomingNumber = intent.getStringExtra(TelephonyManager.EXTRA_INCOMING_NUMBER) ?: "Unknown"

        val now = System.currentTimeMillis()
        if (state == lastState && now - lastTimestamp < 1500L) return
        lastState = state
        lastTimestamp = now

        val eventType = when (state) {
            TelephonyManager.EXTRA_STATE_RINGING -> "incoming_call"
            TelephonyManager.EXTRA_STATE_OFFHOOK -> "call_answered"
            TelephonyManager.EXTRA_STATE_IDLE -> "call_ended"
            else -> return
        }

        Log.d("AiraCallReceiver", "Phone state: $eventType ($incomingNumber)")
        eventListener?.invoke(
            mapOf(
                "type" to eventType,
                "phoneNumber" to incomingNumber,
                "timestamp" to now
            )
        )
    }
}
