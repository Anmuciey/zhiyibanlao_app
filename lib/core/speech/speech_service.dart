import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

typedef SpeechTextCallback = void Function(String text);
typedef SpeechDoneCallback = void Function(String? text);
typedef SpeechErrorCallback = void Function(String message);

class SpeechService {
  SpeechService._() {
    _huaweiChannel.setMethodCallHandler(_handleHuaweiEvent);
  }

  static final SpeechService instance = SpeechService._();

  final SpeechToText _speech = SpeechToText();
  final FlutterTts _tts = FlutterTts();
  final MethodChannel _huaweiChannel = const MethodChannel('zhiyi/huawei_asr');

  bool _initialized = false;
  bool _sessionActive = false;
  bool _engineStarting = false;
  bool _huaweiActive = false;
  String _confirmedText = '';
  String _latestText = '';
  String? _localeId;
  Timer? _sessionTimer;
  Timer? _restartTimer;
  SpeechTextCallback? _onPartial;
  SpeechDoneCallback? _onDone;
  SpeechErrorCallback? _onError;

  bool get isListening => _sessionActive;

  Future<bool> startListening({
    required SpeechTextCallback onPartial,
    required SpeechDoneCallback onDone,
    required SpeechErrorCallback onError,
  }) async {
    if (_sessionActive) return true;
    _onPartial = onPartial;
    _onDone = onDone;
    _onError = onError;
    _confirmedText = '';
    _latestText = '';

    try {
      if (await _tryStartHuawei()) return true;
    } catch (_) {
      // Huawei ASR is optional; continue with the system recognizer.
    }
    return _startSystemEngine();
  }

  Future<bool> _startSystemEngine() async {
    try {
      if (!_initialized) {
        _initialized = await _speech.initialize(
          onStatus: _handleStatus,
          onError: _handleError,
          debugLogging: true,
          finalTimeout: const Duration(seconds: 5),
        );
      }
      if (!_initialized) {
        _finishWithError('手机没有可用的语音识别服务，或麦克风权限未允许。');
        return false;
      }

      final locales = await _speech.locales();
      final systemLocale = await _speech.systemLocale();
      _localeId = locales
          .where(
            (locale) =>
                locale.localeId.toLowerCase() == 'zh_cn' ||
                locale.localeId.toLowerCase() == 'zh-cn',
          )
          .map((locale) => locale.localeId)
          .firstOrNull;
      _localeId ??= systemLocale?.localeId;

      _sessionActive = true;
      _sessionTimer = Timer(const Duration(seconds: 30), stopListening);
      final started = await _startEngine();
      if (!started) {
        _finishWithError('语音识别没有启动，请检查麦克风权限和系统语音服务。');
        return false;
      }
      return true;
    } catch (_) {
      _finishWithError('语音识别启动失败，请检查麦克风权限和系统语音服务。');
      return false;
    }
  }

  Future<bool> _tryStartHuawei() async {
    // Do not gate HMS ASR by the handset brand. HMS Core/ML Kit can be
    // installed on other Android devices too; if it is unavailable, the
    // native bridge throws/returns false and we fall back to the system
    // RecognitionService below.
    final available =
        await _huaweiChannel.invokeMethod<bool>('isAvailable') ?? false;
    if (!available) return false;
    _sessionActive = true;
    _huaweiActive = true;
    _sessionTimer = Timer(const Duration(seconds: 30), stopListening);
    await _huaweiChannel.invokeMethod<void>('start');
    return true;
  }

  Future<void> _handleHuaweiEvent(MethodCall call) async {
    if (!_sessionActive || !_huaweiActive) return;
    switch (call.method) {
      case 'result':
        final text = (call.arguments as String?)?.trim() ?? '';
        if (text.isNotEmpty) {
          _latestText = text;
          _onPartial?.call(text);
        }
      case 'done':
        _huaweiActive = false;
        _finish();
      case 'error':
        _huaweiActive = false;
        _finishWithError(call.arguments as String? ?? 'Huawei ASR 识别失败，请重试。');
    }
  }

  Future<void> stopListening() async {
    if (!_sessionActive) return;
    _sessionActive = false;
    _sessionTimer?.cancel();
    _restartTimer?.cancel();
    if (_huaweiActive) {
      try {
        await _huaweiChannel.invokeMethod<void>('stop');
      } catch (_) {}
      _huaweiActive = false;
    } else {
      await _speech.stop();
    }
    _finish();
  }

  Future<bool> _startEngine() async {
    if (!_sessionActive || _engineStarting) return _sessionActive;
    _engineStarting = true;
    try {
      await _speech.listen(
        onResult: _handleResult,
        listenOptions: SpeechListenOptions(
          localeId: _localeId,
          listenFor: const Duration(seconds: 30),
          pauseFor: const Duration(seconds: 5),
          listenMode: ListenMode.dictation,
          partialResults: true,
          cancelOnError: false,
          autoPunctuation: true,
        ),
      );
      return _speech.isListening;
    } finally {
      _engineStarting = false;
    }
  }

  void _handleResult(SpeechRecognitionResult result) {
    final words = result.recognizedWords.trim();
    if (words.isEmpty) return;
    if (result.finalResult) {
      _confirmedText = _joinText(_confirmedText, words);
      _latestText = _confirmedText;
    } else {
      _latestText = _joinText(_confirmedText, words);
    }
    _onPartial?.call(_latestText);
  }

  void _handleStatus(String status) {
    if (!_sessionActive) return;
    if (status == SpeechToText.doneStatus ||
        status == SpeechToText.notListeningStatus) {
      _restartTimer?.cancel();
      _restartTimer = Timer(const Duration(milliseconds: 300), () async {
        if (!_sessionActive) return;
        try {
          await _startEngine();
        } catch (_) {
          _finishWithError('系统语音识别服务中断，请再试一次。');
        }
      });
    }
  }

  void _handleError(SpeechRecognitionError error) {
    if (!_sessionActive) return;
    if (error.permanent) {
      _finishWithError(_errorMessage(error.errorMsg));
      return;
    }
    _handleStatus(SpeechToText.notListeningStatus);
  }

  String _errorMessage(String code) {
    if (code.contains('permission')) return '麦克风权限未允许，请到系统设置中开启。';
    if (code.contains('network')) return '语音识别网络不可用，请检查网络后重试。';
    if (code.contains('recognizer') || code.contains('client')) {
      return '手机没有可用的系统语音识别服务。';
    }
    return '语音识别失败（$code），请再试一次。';
  }

  String _joinText(String confirmed, String current) {
    if (confirmed.isEmpty) return current;
    if (current.isEmpty || confirmed.endsWith(current)) return confirmed;
    return '$confirmed$current';
  }

  void _finish() {
    final callback = _onDone;
    final text = _latestText.trim();
    _clearSession();
    callback?.call(text.isEmpty ? null : text);
  }

  void _finishWithError(String message) {
    final callback = _onError;
    _clearSession();
    callback?.call(message);
  }

  void _clearSession() {
    _sessionActive = false;
    _engineStarting = false;
    _huaweiActive = false;
    _sessionTimer?.cancel();
    _restartTimer?.cancel();
    _sessionTimer = null;
    _restartTimer = null;
    _onPartial = null;
    _onDone = null;
    _onError = null;
  }

  Future<void> speak(String text) async {
    await _tts.stop();
    await _tts.setLanguage('zh-CN');
    await _tts.setSpeechRate(0.42);
    await _tts.speak(text);
  }

  Future<void> stopSpeaking() => _tts.stop();
}
