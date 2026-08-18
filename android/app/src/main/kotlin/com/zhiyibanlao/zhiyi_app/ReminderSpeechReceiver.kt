package com.zhiyibanlao.zhiyi_app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import java.util.Locale
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Delivers the spoken part of a reminder without starting a Flutter engine.
 * The receiver is deliberately independent of Flutter so it still works when
 * the app process has been removed from recents or the screen is locked.
 */
class ReminderSpeechReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != ACTION_SPEAK) return

        val content = intent.getStringExtra(EXTRA_CONTENT)?.trim().orEmpty()
        if (content.isEmpty()) return

        if (intent.getBooleanExtra(EXTRA_REPEAT_DAILY, false)) {
            val reminderId = intent.getStringExtra(EXTRA_REMINDER_ID).orEmpty()
            val requestCode = intent.getIntExtra(EXTRA_REQUEST_CODE, 0)
            scheduleDaily(
                context.applicationContext,
                reminderId,
                content,
                nextDailyTrigger(System.currentTimeMillis()),
                requestCode,
            )
        }

        val pendingResult = goAsync()
        val finished = AtomicBoolean(false)
        val wakeLock = acquireWakeLock(context)
        var tts: TextToSpeech? = null

        fun finish() {
            if (!finished.compareAndSet(false, true)) return
            try {
                tts?.stop()
                tts?.shutdown()
            } catch (_: Exception) {
                // TTS cleanup is best effort.
            }
            try {
                if (wakeLock?.isHeld == true) wakeLock.release()
            } catch (_: Exception) {
                // Some OEMs may revoke the wake lock while the process exits.
            }
            pendingResult.finish()
        }

        // A broken or missing TTS engine must never leave the broadcast pending.
        Handler(Looper.getMainLooper()).postDelayed({ finish() }, TTS_TIMEOUT_MS)

        tts = TextToSpeech(context.applicationContext) { status ->
            if (status != TextToSpeech.SUCCESS) {
                finish()
                return@TextToSpeech
            }

            val engine = tts ?: run {
                finish()
                return@TextToSpeech
            }
            val languageResult = engine.setLanguage(Locale.SIMPLIFIED_CHINESE)
            if (languageResult == TextToSpeech.LANG_MISSING_DATA ||
                languageResult == TextToSpeech.LANG_NOT_SUPPORTED
            ) {
                val fallbackResult = engine.setLanguage(Locale.CHINA)
                if (fallbackResult == TextToSpeech.LANG_MISSING_DATA ||
                    fallbackResult == TextToSpeech.LANG_NOT_SUPPORTED
                ) {
                    finish()
                    return@TextToSpeech
                }
            }

            engine.setSpeechRate(0.42f)
            engine.setPitch(1.0f)
            val utteranceId = "zhiyi-reminder-${System.currentTimeMillis()}"
            engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                override fun onStart(utteranceId: String?) = Unit

                override fun onDone(utteranceId: String?) {
                    finish()
                }

                @Deprecated("Deprecated in Java")
                override fun onError(utteranceId: String?) {
                    finish()
                }

                override fun onError(utteranceId: String?, errorCode: Int) {
                    finish()
                }
            })

            val params = Bundle().apply {
                putString(TextToSpeech.Engine.KEY_PARAM_UTTERANCE_ID, utteranceId)
            }
            val speakResult = engine.speak(
                buildSpeechText(context, content),
                TextToSpeech.QUEUE_FLUSH,
                params,
                utteranceId,
            )
            if (speakResult == TextToSpeech.ERROR) finish()
        }
    }

    private fun buildSpeechText(context: Context, content: String): String {
        val preferences = context.getSharedPreferences(
            FLUTTER_PREFERENCES,
            Context.MODE_PRIVATE,
        )
        val displayName = preferences
            .getString(FLUTTER_DISPLAY_NAME, "")
            ?.trim()
            .orEmpty()
            .takeUnless { it.isEmpty() || it == "您好" }
        val prefix = if (displayName == null) {
            "小智提醒您"
        } else {
            "$displayName，小智提醒您"
        }
        return "$prefix：现在您应该${content.trimEnd('。')}了。"
    }

    private fun acquireWakeLock(context: Context): PowerManager.WakeLock? {
        val powerManager = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
            ?: return null
        return try {
            @Suppress("DEPRECATION")
            powerManager.newWakeLock(
                PowerManager.PARTIAL_WAKE_LOCK,
                "zhiyi:reminder-speech",
            ).apply {
                setReferenceCounted(false)
                acquire(TTS_TIMEOUT_MS)
            }
        } catch (_: Exception) {
            null
        }
    }

    companion object {
        const val ACTION_SPEAK = "com.zhiyibanlao.zhiyi_app.SPEAK_REMINDER"
        const val EXTRA_REMINDER_ID = "reminder_id"
        const val EXTRA_CONTENT = "content"
        const val EXTRA_REPEAT_DAILY = "repeat_daily"
        const val EXTRA_REQUEST_CODE = "request_code"
        private const val TTS_TIMEOUT_MS = 60_000L

        fun schedule(
            context: Context,
            reminderId: String,
            content: String,
            triggerAtMillis: Long,
            requestCode: Int,
        ): Boolean {
            val alarmManager =
                context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
                    ?: return false
            val pendingIntent = pendingIntent(context, reminderId, content, requestCode, false)
            val triggerAt = triggerAtMillis.coerceAtLeast(System.currentTimeMillis() + 500L)
            return try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                    alarmManager.canScheduleExactAlarms()
                ) {
                    alarmManager.setExactAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerAt,
                        pendingIntent,
                    )
                } else {
                    alarmManager.setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerAt,
                        pendingIntent,
                    )
                }
                rememberRequestCode(context, requestCode)
                true
            } catch (_: SecurityException) {
                // Exact-alarm permission can be revoked between the check and
                // the call. Fall back to an inexact idle-allowed alarm.
                try {
                    alarmManager.setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerAt,
                        pendingIntent,
                    )
                    rememberRequestCode(context, requestCode)
                    true
                } catch (_: Exception) {
                    false
                }
            } catch (_: Exception) {
                false
            }
        }

        fun scheduleDaily(
            context: Context,
            reminderId: String,
            content: String,
            triggerAtMillis: Long,
            requestCode: Int,
        ): Boolean {
            val alarmManager =
                context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
                    ?: return false
            val pendingIntent = pendingIntent(
                context,
                reminderId,
                content,
                requestCode,
                true,
            )
            val triggerAt = triggerAtMillis.coerceAtLeast(System.currentTimeMillis() + 500L)
            return try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                    alarmManager.canScheduleExactAlarms()
                ) {
                    alarmManager.setExactAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerAt,
                        pendingIntent,
                    )
                } else {
                    alarmManager.setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerAt,
                        pendingIntent,
                    )
                }
                rememberRequestCode(context, requestCode)
                true
            } catch (_: SecurityException) {
                try {
                    alarmManager.setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerAt,
                        pendingIntent,
                    )
                    rememberRequestCode(context, requestCode)
                    true
                } catch (_: Exception) {
                    false
                }
            } catch (_: Exception) {
                false
            }
        }

        fun cancel(context: Context, requestCode: Int) {
            val alarmManager =
                context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
            val pendingIntent = pendingIntent(context, "", "", requestCode, false)
            alarmManager.cancel(pendingIntent)
            pendingIntent.cancel()
            forgetRequestCode(context, requestCode)
        }

        fun cancelAll(context: Context) {
            val alarmManager =
                context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
            val preferences = context.getSharedPreferences(
                SPEECH_PREFERENCES,
                Context.MODE_PRIVATE,
            )
            val requestCodes = preferences
                .getStringSet(SPEECH_REQUEST_CODES, emptySet())
                ?.toSet()
                .orEmpty()
            for (requestCodeText in requestCodes) {
                val requestCode = requestCodeText.toIntOrNull() ?: continue
                val pendingIntent = pendingIntent(context, "", "", requestCode, false)
                alarmManager.cancel(pendingIntent)
                pendingIntent.cancel()
            }
            preferences.edit().remove(SPEECH_REQUEST_CODES).apply()
        }

        private fun pendingIntent(
            context: Context,
            reminderId: String,
            content: String,
            requestCode: Int,
            repeatDaily: Boolean,
        ): PendingIntent {
            val intent = Intent(context, ReminderSpeechReceiver::class.java).apply {
                action = ACTION_SPEAK
                putExtra(EXTRA_REMINDER_ID, reminderId)
                putExtra(EXTRA_CONTENT, content)
                putExtra(EXTRA_REPEAT_DAILY, repeatDaily)
                putExtra(EXTRA_REQUEST_CODE, requestCode)
            }
            var flags = PendingIntent.FLAG_UPDATE_CURRENT
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                flags = flags or PendingIntent.FLAG_IMMUTABLE
            }
            return PendingIntent.getBroadcast(context, requestCode, intent, flags)
        }

        private fun nextDailyTrigger(nowMillis: Long): Long {
            return java.util.Calendar.getInstance().apply {
                timeInMillis = nowMillis
                add(java.util.Calendar.DAY_OF_YEAR, 1)
            }.timeInMillis
        }

        private fun rememberRequestCode(context: Context, requestCode: Int) {
            val preferences = context.getSharedPreferences(
                SPEECH_PREFERENCES,
                Context.MODE_PRIVATE,
            )
            val requestCodes = preferences
                .getStringSet(SPEECH_REQUEST_CODES, emptySet())
                ?.toMutableSet()
                ?: mutableSetOf()
            requestCodes.add(requestCode.toString())
            preferences.edit().putStringSet(SPEECH_REQUEST_CODES, requestCodes).apply()
        }

        private fun forgetRequestCode(context: Context, requestCode: Int) {
            val preferences = context.getSharedPreferences(
                SPEECH_PREFERENCES,
                Context.MODE_PRIVATE,
            )
            val requestCodes = preferences
                .getStringSet(SPEECH_REQUEST_CODES, emptySet())
                ?.toMutableSet()
                ?: mutableSetOf()
            requestCodes.remove(requestCode.toString())
            preferences.edit().putStringSet(SPEECH_REQUEST_CODES, requestCodes).apply()
        }

        private const val SPEECH_PREFERENCES = "reminder_speech"
        private const val SPEECH_REQUEST_CODES = "request_codes"
        private const val FLUTTER_PREFERENCES = "FlutterSharedPreferences"
        private const val FLUTTER_DISPLAY_NAME = "flutter.display_name"
    }
}
