import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zhiyi_app/core/ai/intent_parser.dart';
import 'package:zhiyi_app/core/ai/supabase_edge_intent_parser.dart';

void main() {
  final endpoint = Uri.parse(
    'https://project.supabase.co/functions/v1/zhiyi-intent',
  );
  final now = DateTime(2026, 8, 10, 10);

  test('本地规则成功时不调用 Edge Function', () async {
    var requests = 0;
    final parser = SupabaseEdgeIntentParser(
      endpoint: endpoint,
      publishableKey: 'publishable-test-key',
      fallback: DemoIntentParser(),
      deviceIdProvider: () async => 'device-0000000000001',
      client: MockClient((request) async {
        requests++;
        return http.Response('{}', 500);
      }),
    );

    final result = await parser.parse('两分钟后提醒我喝水', now);

    expect(result.intent, AppIntent.createReminder);
    expect(result.content, '喝水');
    expect(requests, 0);
  });

  test('Edge Function 请求携带公开密钥和设备标识', () async {
    final parser = SupabaseEdgeIntentParser(
      endpoint: endpoint,
      publishableKey: 'publishable-test-key',
      fallback: _UnknownParser(),
      deviceIdProvider: () async => 'device-0000000000001',
      client: MockClient((request) async {
        expect(request.headers['apikey'], 'publishable-test-key');
        expect(request.headers['authorization'], 'Bearer publishable-test-key');
        expect(request.headers['x-zhiyi-device-id'], 'device-0000000000001');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['schema_version'], 1);
        expect(body['text'], '公交卡我搁蓝色外套兜里了');
        return http.Response(
          jsonEncode({
            'intent': 'save_object',
            'content': null,
            'scheduled_at': null,
            'object_name': '公交卡',
            'location': '蓝色外套兜里',
            'missing_field': null,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    final result = await parser.parse('公交卡我搁蓝色外套兜里了', now);

    expect(result.source, ParseSource.ai);
    expect(result.intent, AppIntent.saveObject);
    expect(result.objectName, '公交卡');
    expect(result.location, '蓝色外套兜里');
  });

  test('Edge Function 限流时安全回退并返回明确原因', () async {
    final parser = SupabaseEdgeIntentParser(
      endpoint: endpoint,
      publishableKey: 'publishable-test-key',
      fallback: _UnknownParser(),
      deviceIdProvider: () async => 'device-0000000000001',
      client: MockClient(
        (request) async =>
            http.Response(jsonEncode({'error': 'rate_limited'}), 429),
      ),
    );

    final result = await parser.parse('这是一句需要 AI 理解的话', now);

    expect(result.intent, AppIntent.unknown);
    expect(result.source, ParseSource.fallback);
    expect(result.sourceDetail, contains('使用次数'));
  });

  test('超过三百字时不发送网络请求', () async {
    var requests = 0;
    final parser = SupabaseEdgeIntentParser(
      endpoint: endpoint,
      publishableKey: 'publishable-test-key',
      fallback: _UnknownParser(),
      deviceIdProvider: () async => 'device-0000000000001',
      client: MockClient((request) async {
        requests++;
        return http.Response('{}', 200);
      }),
    );

    final result = await parser.parse(List.filled(301, '话').join(), now);

    expect(requests, 0);
    expect(result.source, ParseSource.fallback);
    expect(result.sourceDetail, contains('过长'));
  });

  test('没有具体时间时忽略模型猜测的提醒时间', () async {
    final parser = SupabaseEdgeIntentParser(
      endpoint: endpoint,
      publishableKey: 'publishable-test-key',
      fallback: _UnknownParser(),
      deviceIdProvider: () async => 'device-0000000000001',
      client: MockClient(
        (request) async => http.Response(
          jsonEncode({
            'intent': 'create_reminder',
            'content': '睡觉',
            'scheduled_at': '2026-08-11T10:00:00',
            'object_name': null,
            'location': null,
            'missing_field': null,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
    );

    final result = await parser.parse('明天记得告诉我睡觉', now);

    expect(result.intent, AppIntent.createReminder);
    expect(result.scheduledAt, isNull);
    expect(result.missingField, 'time');
  });

  test('本地用药意图缺少时间时交给 Edge AI 补充理解', () async {
    var requests = 0;
    final parser = SupabaseEdgeIntentParser(
      endpoint: endpoint,
      publishableKey: 'publishable-test-key',
      fallback: DemoIntentParser(),
      deviceIdProvider: () async => 'device-0000000000001',
      client: MockClient((request) async {
        requests++;
        return http.Response(
          jsonEncode({
            'intent': 'create_medication',
            'content': '降压药',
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

    final result = await parser.parse('记得每天提醒我吃降压药', now);

    expect(requests, 1);
    expect(result.source, ParseSource.ai);
    expect(result.intent, AppIntent.createMedication);
    expect(result.content, '降压药');
    expect(result.scheduledAt, isNull);
    expect(result.missingField, 'time');
  });

  test('完整的每日用药安排也经过 Edge AI 并兼容旧函数', () async {
    var requests = 0;
    final parser = SupabaseEdgeIntentParser(
      endpoint: endpoint,
      publishableKey: 'publishable-test-key',
      fallback: DemoIntentParser(),
      deviceIdProvider: () async => 'device-0000000000001',
      client: MockClient((request) async {
        requests++;
        return http.Response(
          jsonEncode({
            'intent': 'create_reminder',
            'content': '吃降压药',
            'scheduled_at': '2026-08-10T20:00:00+08:00',
            'object_name': null,
            'location': null,
            'missing_field': null,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    final result = await parser.parse('每天晚上八点提醒我吃降压药', now);

    expect(requests, 1);
    expect(result.source, ParseSource.ai);
    expect(result.intent, AppIntent.createMedication);
    expect(result.content, '降压药');
    expect(result.scheduledAt?.hour, 20);
  });
}

class _UnknownParser implements IntentParser {
  @override
  Future<ParsedIntent> parse(String text, DateTime now) async =>
      const ParsedIntent(intent: AppIntent.unknown);
}
