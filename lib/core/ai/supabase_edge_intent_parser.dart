import 'dart:convert';

import 'package:flutter/services.dart' show appFlavor;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'ai_intent_decoder.dart';
import 'intent_parser.dart';

/// Production and edge-test flavors must never silently lose AI merely because
/// a developer omitted the optional dart-define while building by hand.
const bool isSupabaseEdgeAiBuild =
    bool.fromEnvironment('SUPABASE_EDGE_AI_MODE') ||
        appFlavor == 'production' ||
        appFlavor == 'edgeTest';

const String _defaultSupabaseUrl = 'https://slxljespmjjnyttnrzli.supabase.co';
const String _defaultSupabasePublishableKey =
    'sb_publishable_wxnxgAbvOUDMilr6CnGIfw_tbsGbGx1';
const String _defaultFunctionName = 'zhiyi-intent';
const String _deviceIdPreference = 'supabase_edge_ai_device_id';

typedef EdgeDeviceIdProvider = Future<String> Function();

/// Calls the Supabase-hosted intent function only when local rules cannot
/// safely resolve the phrase. The GLM secret remains inside Supabase.
class SupabaseEdgeIntentParser implements IntentParser {
  SupabaseEdgeIntentParser({
    required this.endpoint,
    required this.publishableKey,
    required this.fallback,
    http.Client? client,
    EdgeDeviceIdProvider? deviceIdProvider,
    this.timeout = const Duration(seconds: 18),
  })  : _client = client ?? http.Client(),
        _deviceIdProvider = deviceIdProvider ?? _getOrCreateDeviceId;

  final Uri endpoint;
  final String publishableKey;
  final IntentParser fallback;
  final Duration timeout;
  final http.Client _client;
  final EdgeDeviceIdProvider _deviceIdProvider;

  @override
  Future<ParsedIntent> parse(String text, DateTime now) async {
    final localResult = await fallback.parse(text, now);
    final needsAi = localResult.intent == AppIntent.unknown ||
        (localResult.intent == AppIntent.createReminder &&
            localResult.scheduledAt == null) ||
        localResult.intent == AppIntent.createMedication;
    if (!needsAi) return localResult;

    if (text.trim().isEmpty || text.runes.length > 300) {
      return localResult.copyWith(
        source: ParseSource.fallback,
        sourceDetail: '输入内容过长，请简短一些再试',
      );
    }

    try {
      final deviceId = await _deviceIdProvider();
      final response = await _client
          .post(
            endpoint,
            headers: {
              'Content-Type': 'application/json; charset=utf-8',
              'Accept': 'application/json',
              'apikey': publishableKey,
              'Authorization': 'Bearer $publishableKey',
              'X-Zhiyi-Device-Id': deviceId,
            },
            body: jsonEncode({
              'schema_version': 1,
              'text': text,
              'now_local': now.toIso8601String(),
              'timezone_offset_minutes': now.timeZoneOffset.inMinutes,
            }),
          )
          .timeout(timeout);

      if (response.statusCode == 429) {
        return localResult.copyWith(
          source: ParseSource.fallback,
          sourceDetail: 'AI 使用次数已达限制，请稍后再试',
        );
      }
      if (response.statusCode == 401 || response.statusCode == 403) {
        return localResult.copyWith(
          source: ParseSource.fallback,
          sourceDetail: 'Edge AI 鉴权失败，请检查配置',
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return localResult.copyWith(
          source: ParseSource.fallback,
          sourceDetail: 'Edge AI 返回 HTTP ${response.statusCode}',
        );
      }

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) {
        return localResult.copyWith(
          source: ParseSource.fallback,
          sourceDetail: 'Edge AI 返回格式无效',
        );
      }
      return decodeAiIntentForInput(
            decoded,
            text,
            now,
          )?.copyWith(source: ParseSource.ai) ??
          localResult.copyWith(
            source: ParseSource.fallback,
            sourceDetail: 'Edge AI 返回内容不完整',
          );
    } on Object {
      return localResult.copyWith(
        source: ParseSource.fallback,
        sourceDetail: '网络超时或无法连接 Edge AI',
      );
    }
  }
}

bool get isSupabaseEdgeAiConfigured {
  if (!isSupabaseEdgeAiBuild) return false;
  final endpoint = _configuredEndpoint();
  return endpoint != null && _configuredPublishableKey().isNotEmpty;
}

IntentParser createSupabaseEdgeIntentParser({
  IntentParser? fallback,
  http.Client? client,
  EdgeDeviceIdProvider? deviceIdProvider,
}) {
  final localParser = fallback ?? DemoIntentParser();
  if (!isSupabaseEdgeAiBuild) return localParser;

  final endpoint = _configuredEndpoint();
  final key = _configuredPublishableKey();
  if (endpoint == null || endpoint.scheme != 'https' || key.isEmpty) {
    return localParser;
  }

  return SupabaseEdgeIntentParser(
    endpoint: endpoint,
    publishableKey: key,
    fallback: localParser,
    client: client,
    deviceIdProvider: deviceIdProvider,
  );
}

Uri? _configuredEndpoint() {
  const explicitUrl = String.fromEnvironment('SUPABASE_EDGE_AI_URL');
  if (explicitUrl.isNotEmpty) return Uri.tryParse(explicitUrl);

  const projectUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: _defaultSupabaseUrl,
  );
  const functionName = String.fromEnvironment(
    'SUPABASE_EDGE_AI_FUNCTION',
    defaultValue: _defaultFunctionName,
  );
  final base = projectUrl.replaceFirst(RegExp(r'\/$'), '');
  if (base.isEmpty || functionName.isEmpty) return null;
  return Uri.tryParse('$base/functions/v1/$functionName');
}

String _configuredPublishableKey() => const String.fromEnvironment(
      'SUPABASE_PUBLISHABLE_KEY',
      defaultValue: _defaultSupabasePublishableKey,
    );

Future<String> _getOrCreateDeviceId() async {
  final preferences = await SharedPreferences.getInstance();
  final existing = preferences.getString(_deviceIdPreference)?.trim();
  if (existing != null && existing.length >= 16 && existing.length <= 128) {
    return existing;
  }
  final created = const Uuid().v4();
  await preferences.setString(_deviceIdPreference, created);
  return created;
}
