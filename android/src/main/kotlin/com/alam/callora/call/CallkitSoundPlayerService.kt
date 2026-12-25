package com.alam.callora.call

import android.app.Service
import android.content.Intent
import android.os.IBinder

/** Rings while the app is closed. The ringing itself is [CallkitRingPlayer]. */
class CallkitSoundPlayerService : Service() {

    private var ring: CallkitRingPlayer? = null

    override fun onBind(p0: Intent?): IBinder? {
        return null
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val player = ring ?: CallkitRingPlayer(applicationContext) { stopSelf() }.also { ring = it }
        player.start(intent?.extras)
        return START_STICKY
    }

    override fun onDestroy() {
        ring?.stop()
        ring = null
        super.onDestroy()
    }
}
