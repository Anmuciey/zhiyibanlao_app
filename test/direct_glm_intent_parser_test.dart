import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zhiyi_app/core/ai/direct_glm_intent_parser.dart';
import 'package:zhiyi_app/core/ai/intent_parser.dart';

void main() {
  final now = DateTime(2026, 7, 30, 10);

  test('locally understood input never sends the embedded key', () async {
    var requestCount = 0;
    final parser = DirectGlmIntentParser(
      apiKey: 'disposable-test-key',
      model: 'GLM-4-Flash-250414',
      fallback: DemoIntentParser(),
      client: MockClient((request) async {
        requestCount++;
        return http.Response('{}', 500);
      }),
    );

    final result = await parser.parse('两分钟后提醒我喝水', now);

    expect(result.intent, AppIntent.createReminder);
    expect(requestCount, 0);
  });

  test('unknown input calls GLM and validates its structured result', () async {
    final parser = DirectGlmIntentParser(
      apiKey: 'disposable-test-key',
      model: 'GLM-4-Flash-250414',
      fallback: DemoIntentParser(),
      client: MockClient((request) async {
        expect(
          request.url.toString(),
          'https://open.bigmodel.cn/api/paas/v4/chat/completions',
        );
        expect(request.headers['authorization'], 'Bearer disposable-test-key');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['model'], 'GLM-4-Flash-250414');
        expect(body['response_format'], {'type': 'json_object'});

        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'intent': 'save_object',
                    'content': null,
                    'scheduled_at': null,
                    'object_name': '公交卡',
                    'location': '蓝色外套兜里',
                    'missing_field': null,
                  }),
                },
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    final result = await parser.parse('公交卡我顺手搁蓝色外套兜里了', now);

    expect(result.intent, AppIntent.saveObject);
    expect(result.objectName, '公交卡');
    expect(result.location, '蓝色外套兜里');
  });

  test('AI cannot invent tomorrow current time when the user gave no hour',
      () async {
    final parser = DirectGlmIntentParser(
      apiKey: 'disposable-test-key',
      model: 'GLM-4-Flash-250414',
      fallback: DemoIntentParser(),
      client: MockClient(
        (request) async => http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'intent': 'create_reminder',
                    'content': '睡觉',
                    'scheduled_at': '2026-07-31T10:00:00',
                    'missing_field': null,
                  }),
                },
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
    );

    final result = await parser.parse('明天记得告诉我睡觉', now);

    expect(result.intent, AppIntent.createReminder);
    expect(result.content, '睡觉');
    expect(result.scheduledAt, isNull);
    expect(result.missingField, 'time');
  });

  test('AI object names lose conversational memory prefixes', () async {
    final parser = DirectGlmIntentParser(
      apiKey: 'disposable-test-key',
      model: 'GLM-4-Flash-250414',
      fallback: _UnknownIntentParser(),
      client: MockClient(
        (request) async => http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'intent': 'save_object',
                    'object_name': '记得水杯',
                    'location': '衣服架上',
                  }),
                },
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
    );

    final result = await parser.parse('记得水杯在衣服架上', now);

    expect(result.intent, AppIntent.saveObject);
    expect(result.objectName, '水杯');
    expect(result.location, '衣服架上');
  });

  test(
    'invalid or failed GLM response safely falls back to local result',
    () async {
      final parser = DirectGlmIntentParser(
        apiKey: 'disposable-test-key',
        model: 'GLM-4-Flash-250414',
        fallback: DemoIntentParser(),
        client: MockClient(
          (request) async => http.Response('bad gateway', 502),
        ),
      );

      final result = await parser.parse('这是一句本地无法识别的话', now);

      expect(result.intent, AppIntent.unknown);
    },
  );
}

class _UnknownIntentParser implements IntentParser {
  @override
  Future<ParsedIntent> parse(String text, DateTime now) async =>
      const ParsedIntent(intent: AppIntent.unknown);
}
