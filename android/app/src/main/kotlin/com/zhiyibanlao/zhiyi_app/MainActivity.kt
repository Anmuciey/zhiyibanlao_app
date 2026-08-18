package com.zhiyibanlao.zhiyi_app

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import android.os.Build
import android.speech.RecognizerIntent
import android.util.Log

import com.huawei.hms.mlsdk.common.MLApplication
import com.huawei.hms.mlsdk.common.MLApplicationSetting
import com.huawei.hms.mlsdk.asr.MLAsrConstants
import com.huawei.hms.mlsdk.asr.MLAsrListener
import com.huawei.hms.mlsdk.asr.MLAsrRecognizer
import com.huawei.hms.network.NetworkKit

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "zhiyi/huawei_asr"
    private val reminderSpeechChannelName = "zhiyi/reminder_speech"
    private val asrLogTag = "ZhiyiHuaweiAsr"
    private val microphonePermissionRequest = 4207
    private var asrRecognizer: MLAsrRecognizer? = null
    private var flutterChannel: MethodChannel? = null
    private var pendingStartResult: MethodChannel.Result? = null
    private var voiceCallbackCount = 0
    private var networkKitReady = false
    private var networkKitStarting = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        flutterChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        flutterChannel!!
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isHuaweiDevice" -> result.success(isHuaweiDevice())
                    "isAvailable" -> result.success(isAsrAvailable())
                    "start" -> startHuaweiAsrWithPermission(result)
                    "stop" -> {
                        stopHuaweiAsr()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, reminderSpeechChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "schedule" -> {
                        val reminderId = call.argument<String>("id").orEmpty()
                        val content = call.argument<String>("content").orEmpty()
                        val triggerAt = call.argument<Number>("triggerAt")?.toLong() ?: 0L
                        val requestCode = call.argument<Number>("requestCode")?.toInt() ?: 0
                        if (reminderId.isEmpty() || content.isEmpty() || triggerAt <= 0L) {
                            result.success(false)
                        } else {
                            result.success(
                                ReminderSpeechReceiver.schedule(
                                    applicationContext,
                                    reminderId,
                                    content,
                                    triggerAt,
                                    requestCode,
                                ),
                            )
                        }
                    }
                    "scheduleDaily" -> {
                        val reminderId = call.argument<String>("id").orEmpty()
                        val content = call.argument<String>("content").orEmpty()
                        val triggerAt = call.argument<Number>("triggerAt")?.toLong() ?: 0L
                        val requestCode = call.argument<Number>("requestCode")?.toInt() ?: 0
                        if (reminderId.isEmpty() || content.isEmpty() || triggerAt <= 0L) {
                            result.success(false)
                        } else {
                            result.success(
                                ReminderSpeechReceiver.scheduleDaily(
                                    applicationContext,
                                    reminderId,
                                    content,
                                    triggerAt,
                                    requestCode,
                                ),
                            )
                        }
                    }
                    "cancel" -> {
                        val requestCode = call.argument<Number>("requestCode")?.toInt() ?: 0
                        ReminderSpeechReceiver.cancel(applicationContext, requestCode)
                        result.success(true)
                    }
                    "cancelAll" -> {
                        ReminderSpeechReceiver.cancelAll(applicationContext)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun startHuaweiAsrWithPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
        ) {
            startHuaweiAsr()
            result.success(null)
            return
        }
        pendingStartResult?.error(
            "request_in_progress",
            "Microphone permission request is already in progress.",
            null,
        )
        pendingStartResult = result
        requestPermissions(
            arrayOf(Manifest.permission.RECORD_AUDIO),
            microphonePermissionRequest,
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != microphonePermissionRequest) return
        val result = pendingStartResult
        pendingStartResult = null
        if (grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        ) {
            startHuaweiAsr()
            result?.success(null)
        } else {
            sendError("麦克风权限未允许，请在系统设置中开启后重试。")
            result?.success(null)
        }
    }

    private fun isHuaweiDevice(): Boolean {
        val manufacturer = Build.MANUFACTURER.lowercase()
        val brand = Build.BRAND.lowercase()
        return manufacturer.contains("huawei") ||
            manufacturer.contains("honor") ||
            brand.contains("huawei") ||
            brand.contains("honor") ||
            packageExists("com.huawei.vassistant")
    }

    private fun packageExists(packageName: String): Boolean {
        return try {
            packageManager.getPackageInfo(packageName, 0)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun configureHuaweiMlKit() {
        val settingConstructor = MLApplicationSetting::class.java
            .getDeclaredConstructor(
                String::class.java,
                String::class.java,
                String::class.java,
                String::class.java,
                String::class.java,
                java.lang.Boolean::class.java,
                String::class.java,
                java.util.List::class.java,
                java.util.List::class.java,
                java.util.Map::class.java,
                String::class.java,
                String::class.java,
            )
        settingConstructor.isAccessible = true
        val setting = settingConstructor.newInstance(
            BuildConfig.HUAWEI_APP_ID,
            BuildConfig.HUAWEI_API_KEY,
            packageName,
            "",
            "3.9.0.300",
            false,
            "CN",
            emptyList<String>(),
            emptyList<String>(),
            emptyMap<String, Any>(),
            "",
            "",
        ) as MLApplicationSetting
        MLApplication.initialize(this, setting)
        MLApplication.getInstance().apiKey = BuildConfig.HUAWEI_API_KEY
    }

    private fun isAsrAvailable(): Boolean {
        return try {
            configureHuaweiMlKit()
            if (asrRecognizer == null) {
                asrRecognizer = MLAsrRecognizer.createAsrRecognizer(this)
            }
            asrRecognizer != null
        } catch (_: Exception) {
            false
        }
    }

    private fun startHuaweiAsr() {
        if (!networkKitReady) {
            if (networkKitStarting) return
            networkKitStarting = true
            NetworkKit.init(applicationContext, object : NetworkKit.Callback() {
                override fun onResult(result: Boolean) {
                    networkKitStarting = false
                    networkKitReady = result
                    runOnUiThread {
                        if (result) {
                            startHuaweiAsr()
                        } else {
                            sendError("Huawei NetworkKit 初始化失败，请检查 HMS Core 和网络。")
                        }
                    }
                }
            })
            return
        }
        startHuaweiAsrNow()
    }

    private fun startHuaweiAsrNow() {
        if (!isAsrAvailable()) {
            sendError("Huawei ASR 不可用，请确认 HMS Core 和 ML Kit 已安装并开通。")
            return
        }
        val recognizer = asrRecognizer ?: return
        voiceCallbackCount = 0
        recognizer.setAsrListener(object : MLAsrListener {
            override fun onStartListening() {
                Log.i(asrLogTag, "onStartListening")
                sendEvent("started", null)
            }

            override fun onStartingOfSpeech() {
                Log.i(asrLogTag, "onStartingOfSpeech")
            }

            override fun onVoiceDataReceived(data: ByteArray, energy: Float, bundle: Bundle) {
                voiceCallbackCount += 1
                if (voiceCallbackCount == 1 || voiceCallbackCount % 20 == 0) {
                    Log.i(
                        asrLogTag,
                        "onVoiceDataReceived count=$voiceCallbackCount bytes=${data.size} energy=$energy",
                    )
                }
            }

            override fun onState(state: Int, bundle: Bundle) {
                Log.i(asrLogTag, "onState state=$state keys=${bundle.keySet()}")
            }

            override fun onRecognizingResults(partialResults: Bundle) {
                val text = partialResults.getString(MLAsrRecognizer.RESULTS_RECOGNIZED)
                Log.i(
                    asrLogTag,
                    "onRecognizingResults text=$text keys=${partialResults.keySet()}",
                )
                if (!text.isNullOrBlank()) sendEvent("result", text)
            }

            override fun onResults(results: Bundle) {
                val text = results.getString(MLAsrRecognizer.RESULTS_RECOGNIZED)
                Log.i(asrLogTag, "onResults text=$text keys=${results.keySet()}")
                if (!text.isNullOrBlank()) sendEvent("result", text)
                sendEvent("done", null)
            }

            override fun onError(error: Int, errorMessage: String) {
                sendError("Huawei ASR 错误 $error：$errorMessage")
            }
        })

        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
            .putExtra(MLAsrConstants.LANGUAGE, "zh-CN")
            .putExtra(MLAsrConstants.FEATURE, MLAsrConstants.FEATURE_WORDFLUX)
            .putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
        Log.i(asrLogTag, "startRecognizing language=zh-CN feature=WORDFLUX")
        recognizer.startRecognizing(intent)
    }

    private fun stopHuaweiAsr() {
        asrRecognizer?.destroy()
        asrRecognizer = null
        sendEvent("done", null)
    }

    private fun sendEvent(method: String, value: String?) {
        runOnUiThread {
            flutterChannel?.invokeMethod(method, value)
        }
    }

    private fun sendError(message: String) {
        sendEvent("error", message)
    }

    override fun onDestroy() {
        stopHuaweiAsr()
        super.onDestroy()
    }
}
