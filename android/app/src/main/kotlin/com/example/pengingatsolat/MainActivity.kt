package com.example.pengingatsolat

import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.Ringtone
import android.media.RingtoneManager
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val audioChannel = "ruang_ibadah/android_audio"
    private var demoPlayer: MediaPlayer? = null
    private var demoRingtone: Ringtone? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, audioChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "playPreview" -> {
                        val sound = call.argument<String>("sound")
                        if (sound == null) {
                            result.error("missing_sound", "Suara demo belum dipilih.", null)
                        } else {
                            try {
                                playPreview(sound)
                                result.success(null)
                            } catch (error: Exception) {
                                result.error("audio_unavailable", "Audio demo tidak dapat diputar.", error.message)
                            }
                        }
                    }
                    "stopPreview" -> {
                        stopPreview()
                        result.success(null)
                    }
                    "openNotificationSettings" -> {
                        val channelId = call.argument<String>("channelId")
                        if (channelId.isNullOrBlank()) {
                            result.error("missing_channel", "Kategori notifikasi belum dipilih.", null)
                        } else {
                            try {
                                val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                    Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS).apply {
                                        putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                                        putExtra(Settings.EXTRA_CHANNEL_ID, channelId)
                                    }
                                } else {
                                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                        data = Uri.parse("package:$packageName")
                                    }
                                }
                                startActivity(intent)
                                result.success(null)
                            } catch (error: Exception) {
                                result.error("settings_unavailable", "Pengaturan notifikasi HP tidak dapat dibuka.", error.message)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun playPreview(name: String) {
        stopPreview()
        if (name == "system_alarm") {
            playSystemAlarm()
            return
        }
        val resource = resources.getIdentifier(name, "raw", packageName)
        if (resource == 0) {
            playSystemAlarm()
            return
        }
        val player = MediaPlayer.create(this, resource)
        if (player == null) {
            playSystemAlarm()
            return
        }
        player.setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                .build(),
        )
        player.setOnCompletionListener {
            it.release()
            if (demoPlayer === it) demoPlayer = null
        }
        demoPlayer = player
        player.start()
    }

    private fun playSystemAlarm() {
        val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            ?: throw IllegalStateException("Suara alarm bawaan tidak tersedia.")
        val ringtone = RingtoneManager.getRingtone(this, uri)
            ?: throw IllegalStateException("Suara alarm bawaan tidak tersedia.")
        ringtone.audioAttributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()
        demoRingtone = ringtone
        ringtone.play()
    }

    private fun stopPreview() {
        demoPlayer?.run {
            setOnCompletionListener(null)
            if (isPlaying) stop()
            release()
        }
        demoPlayer = null
        demoRingtone?.stop()
        demoRingtone = null
    }

    override fun onPause() {
        stopPreview()
        super.onPause()
    }

    override fun onDestroy() {
        stopPreview()
        super.onDestroy()
    }
}
