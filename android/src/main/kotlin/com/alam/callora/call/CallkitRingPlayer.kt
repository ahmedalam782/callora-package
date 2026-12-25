package com.alam.callora.call

import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager

/**
 * Rings: the ringtone in a loop and the vibration, until [stop] or until the call's
 * duration is over (then it reports a timeout, a missed call).
 *
 * [CallkitSoundPlayerService] uses it, so the ring goes on when the app is closed. But
 * Android 8 and later refuse to start a service from an app in the background, and a
 * call that arrives over the socket while the app is in the background is exactly that:
 * the ring was then silent. In that case the receiver plays it here, inside the app's
 * own process, which needs no service.
 */
class CallkitRingPlayer(
    private val context: Context,
    private val onTimeout: () -> Unit = {},
) {
    private var player: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var data: Bundle? = null
    private val handler = Handler(Looper.getMainLooper())

    // The ringtone loops, so nothing else ends it when nobody answers. With the app
    // terminated there is no Dart code to do it either.
    private val ringTimeout = Runnable {
        data?.let {
            context.sendBroadcast(CallkitIncomingBroadcastReceiver.getIntentTimeout(context, it))
        }
        stop()
        onTimeout()
    }

    fun start(extras: Bundle?) {
        stop()
        data = extras
        playSound()
        playVibration()
        val duration = extras?.getLong(CallkitConstants.EXTRA_CALLKIT_DURATION, 0L) ?: 0L
        if (duration > 0L) handler.postDelayed(ringTimeout, duration)
    }

    fun stop() {
        handler.removeCallbacks(ringTimeout)
        player?.let {
            try {
                it.stop()
            } catch (_: Exception) {
            }
            it.release()
        }
        player = null
        vibrator?.cancel()
        vibrator = null
    }

    private fun playVibration() {
        val vib = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            (context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
        } else {
            context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        }
        vibrator = vib
        val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (audio.ringerMode == AudioManager.RINGER_MODE_SILENT) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            vib.vibrate(VibrationEffect.createWaveform(longArrayOf(0L, 1000L, 1000L), 0))
        } else {
            vib.vibrate(longArrayOf(0L, 1000L, 1000L), 0)
        }
    }

    private fun playSound() {
        val name = data?.getString(CallkitConstants.EXTRA_CALLKIT_RINGTONE_PATH, "") ?: ""
        val first = ringtoneUri(name) ?: RingtoneManager.getActualDefaultRingtoneUri(context, RingtoneManager.TYPE_RINGTONE)
        try {
            first?.let { play(it) } ?: throw IllegalStateException("no ringtone")
        } catch (e: Exception) {
            // The phone's own ringtone may be a file the app may not read: the package's own sound.
            try {
                ringtoneUri("callora_ringtone")?.let { play(it) }
            } catch (e2: Exception) {
                e2.printStackTrace()
            }
        }
    }

    private fun play(uri: Uri) {
        val mp = MediaPlayer()
        player = mp
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            mp.setAudioAttributes(
                AudioAttributes.Builder()
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
                    .setLegacyStreamType(AudioManager.STREAM_RING)
                    .build()
            )
        } else {
            @Suppress("DEPRECATION")
            mp.setAudioStreamType(AudioManager.STREAM_RING)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            val fd = context.contentResolver.openAssetFileDescriptor(uri, "r")
                ?: throw IllegalStateException("cannot open $uri")
            mp.setDataSource(fd)
        } else {
            mp.setDataSource(context, uri)
        }
        mp.prepare()
        mp.isLooping = true
        mp.start()
    }

    /** A file of the app's `res/raw` by name, else the phone's own ringtone. */
    private fun ringtoneUri(fileName: String): Uri? = try {
        val id = if (fileName.isEmpty()) 0 else context.resources.getIdentifier(fileName, "raw", context.packageName)
        if (id != 0) {
            Uri.parse("android.resource://${context.packageName}/$id")
        } else {
            RingtoneManager.getActualDefaultRingtoneUri(context, RingtoneManager.TYPE_RINGTONE)
        }
    } catch (e: Exception) {
        null
    }

    companion object {
        @Volatile
        private var shared: CallkitRingPlayer? = null

        /** Rings from inside the app's process, with no service. */
        fun startShared(context: Context, extras: Bundle?) {
            synchronized(this) {
                val ring = shared ?: CallkitRingPlayer(context.applicationContext).also { shared = it }
                ring.start(extras)
            }
        }

        fun stopShared() {
            synchronized(this) { shared?.stop() }
        }

        /** Ends the ring whichever way it was started. */
        fun stopAll(context: Context) {
            try {
                context.stopService(Intent(context, CallkitSoundPlayerService::class.java))
            } catch (_: Exception) {
            }
            stopShared()
        }
    }
}
