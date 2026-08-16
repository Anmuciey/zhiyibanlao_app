import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zhiyi_app/core/ai/intent_parser.dart';
import 'package:zhiyi_app/core/ai/remote_intent_parser.dart';

void main() {
  final endpoint = Uri.parse('https://proxy.example/v1/intent');
  final now = DateTime(2026, 7, 30, 10);

  test('本地能解析时不请求 AI', () async {
    var requestCount = 0;
    final parser = RemoteIntentParser(
      endpoint: endpoint,
      fallback: DemoIntentParser(),
      client: MockClient((request) async {
        requestCount++;
        return http.Response('{}', 500);
      }),
    );

    final result = await parser.parse('两分钟后提醒我喝水', now);

    expect(result.intent, AppIntent.createReminder);
    expect(result.content, '喝水');
    expect(requestCount, 0);
  });

  test('本地无法理解时使用 AI 的结构化结果', () async {
    final parser = RemoteIntentParser(
      endpoint: endpoint,
      fallback: DemoIntentParser(),
      client: MockClient((request) async {
        final requestBody = jsonDecode(request.body) as Map<String, dynamic>;
        expect(requestBody['schema_version'], 1);
        expect(requestBody['text'], '明天下午可别让我忘了取快递');
        return http.Response(
          jsonEncode({
            'intent': 'create_reminder',
            'content': '取快递',
            'scheduled_at': null,
            'object_name': null,
            'location': null,
            'missing_field': 'time',
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    final result = await parser.parse('明天下午可别让我忘了取快递', now);

    expect(result.intent, AppIntent.createReminder);
    expect(result.content, '取快递');
    expect(result.scheduledAt, isNull);
    expect(result.missingField, 'time');
  });

  test('AI 返回物品位置时只生成待确认意图', () async {
    final parser = RemoteIntentParser(
      endpoint: endpoint,
      fallback: _UnknownParser(),
      client: MockClient(
        (request) async => http.Response(
          jsonEncode({
            'intent': 'save_object',
            'content': null,
            'scheduled_at': null,
            'object_name': '公交卡',
            'location': '蓝色外套口袋',
            'missing_field': null,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
    );

    final result = await parser.parse('公交卡我收在蓝外套兜里了', now);

    expect(result.intent, AppIntent.saveObject);
    expect(result.objectName, '公交卡');
    expect(result.location, '蓝色外套口袋');
  });

  test('AI 服务异常时安全回退到本地结果', () async {
    final parser = RemoteIntentParser(
      endpoint: endpoint,
      fallback: DemoIntentParser(),
      client: MockClient((request) async => http.Response('bad gateway', 502)),
    );

    final result = await parser.parse('这是一句本地不认识的话', now);

    expect(result.intent, AppIntent.unknown);
  });

  test('不接受缺少必要字段的 AI 结果', () async {
    final parser = RemoteIntentParser(
      endpoint: endpoint,
      fallback: DemoIntentParser(),
      client: MockClient(
        (request) async => http.Response(
          jsonEncode({
            'intent': 'save_object',
            'object_name': '钥匙',
            'location': null,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
    );

    final result = await parser.parse('帮我处理一下钥匙', now);

    expect(result.intent, AppIntent.unknown);
  });
}

class _UnknownParser implements IntentParser {
  @override
  Future<ParsedIntent> parse(String text, DateTime now) async =>
      const ParsedIntent(intent: AppIntent.unknown);
}
