package com.orailnoor.privateagent

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log

class AiraNotificationListenerService : NotificationListenerService() {
    companion object {
        var instance: AiraNotificationListenerService? = null
        var eventListener: ((Map<String, Any>) -> Unit)? = null
        private val recentKeys = LinkedHashMap<String, Long>()
        private val whatsappPackages = setOf("com.whatsapp", "com.whatsapp.w4b")

        fun isRunning(): Boolean = instance != null
    }

    override fun onListenerConnected() {
        super.onListenerConnected()
        instance = this
        Log.d("AiraNotifListener", "Notification listener connected")
    }

    override fun onListenerDisconnected() {
        super.onListenerDisconnected()
        instance = null
        Log.d("AiraNotifListener", "Notification listener disconnected")
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return
        val pkg = sbn.packageName ?: return
        if (!whatsappPackages.contains(pkg)) return

        val notification = sbn.notification ?: return
        if ((notification.flags and Notification.FLAG_GROUP_SUMMARY) != 0) return

        val extras = notification.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim() ?: return
        val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim() ?: return
        if (title.isEmpty() || text.isEmpty()) return

        // Ignore WhatsApp system/status notifications
        val lowerText = text.lowercase()
        if (lowerText.contains("checking for new messages") ||
            lowerText.contains("messages from") ||
            lowerText == "new message" ||
            lowerText == "typing..." ||
            lowerText == "recording audio..."
        ) {
            return
        }

        val isGroup = extras.getBoolean(Notification.EXTRA_IS_GROUP_CONVERSATION, false) ||
            title.contains(":")

        val now = System.currentTimeMillis()
        val dedupKey = "$pkg|$title|$text"
        synchronized(recentKeys) {
            val prevTime = recentKeys[dedupKey]
            if (prevTime != null && now - prevTime < 8000L) {
                return
            }
            recentKeys[dedupKey] = now
            if (recentKeys.size > 40) {
                val oldest = recentKeys.entries.firstOrNull()?.key
                if (oldest != null) recentKeys.remove(oldest)
            }
        }

        val event = mapOf(
            "type" to "whatsapp_message",
            "packageName" to pkg,
            "sender" to title,
            "message" to text,
            "isGroup" to isGroup,
            "timestamp" to now
        )
        Log.d("AiraNotifListener", "WhatsApp msg from $title: $text")
        eventListener?.invoke(event)
    }
}
