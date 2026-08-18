import 'dart:convert';

import 'package:http/http.dart' as http;

import 'ai_intent_decoder.dart';
import 'intent_parser.dart';

/// Uses the configured HTTPS AI Proxy only when the local parser cannot
/// understand a phrase. Business operations remain in the Flutter app.
class RemoteIntentParser implements IntentParser {
  RemoteIntentParser({
    required this.endpoint,
    required this.fallback,
    this.clientToken = '',
    http.Client? client,
    this.timeout = const Duration(seconds: 12),
  }) : _client = client ?? http.Client();

  final Uri endpoint;
  final IntentParser fallback;
  final String clientToken;
  final Duration timeout;
  final http.Client _client;

  @override
  Future<ParsedIntent> parse(String text, DateTime now) async {
    final localResult = await fallback.parse(text, now);
    final needsAi = localResult.intent == AppIntent.unknown ||
        (localResult.intent == AppIntent.createReminder &&
            localResult.scheduledAt == null) ||
        localResult.intent == AppIntent.createMedication;
    if (!needsAi) {
      return localResult;
    }

    try {
      final response = await _client
          .post(
            endpoint,
            headers: {
              'Content-Type': 'application/json; charset=utf-8',
              'Accept': 'application/json',
              if (clientToken.isNotEmpty)
                'Authorization': 'Bearer $clientToken',
            },
            body: jsonEncode({
              'schema_version': 1,
              'text': text,
              'now_local': now.toIso8601String(),
              'timezone_offset_minutes': now.timeZoneOffset.inMinutes,
            }),
          )
          .timeout(timeout);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return localResult.copyWith(
          source: ParseSource.fallback,
          sourceDetail: 'AI 服务返回 HTTP ${response.statusCode}',
        );
      }

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) {
        return localResult.copyWith(
          source: ParseSource.fallback,
          sourceDetail: 'AI 服务返回格式无效',
        );
      }
      return decodeAiIntentForInput(decoded, text, now)
              ?.copyWith(source: ParseSource.ai) ??
          localResult.copyWith(
            source: ParseSource.fallback,
            sourceDetail: 'AI 服务返回内容不完整',
          );
    } on Object {
      return localResult.copyWith(
        source: ParseSource.fallback,
        sourceDetail: '网络超时或无法连接 AI 服务',
      );
    }
  }
}

IntentParser createIntentParser({IntentParser? fallback, http.Client? client}) {
  final localParser = fallback ?? DemoIntentParser();
  const proxyUrl = String.fromEnvironment('AI_PROXY_URL');
  if (proxyUrl.isEmpty) return localParser;

  final endpoint = Uri.tryParse(proxyUrl);
  const allowInsecureHttp = bool.fromEnvironment(
    'AI_PROXY_ALLOW_INSECURE_HTTP',
  );
  final supportedScheme = endpoint?.scheme == 'https' ||
      (allowInsecureHttp && endpoint?.scheme == 'http');
  if (endpoint == null || !supportedScheme) {
    return localParser;
  }

  return RemoteIntentParser(
    endpoint: endpoint,
    fallback: localParser,
    clientToken: const String.fromEnvironment('AI_PROXY_CLIENT_TOKEN'),
    client: client,
  );
}
