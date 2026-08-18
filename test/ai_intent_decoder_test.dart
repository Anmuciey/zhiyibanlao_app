import 'package:flutter_test/flutter_test.dart';
import 'package:zhiyi_app/core/ai/ai_intent_decoder.dart';
import 'package:zhiyi_app/core/ai/intent_parser.dart';

void main() {
  test('AI can return a daily medication intent', () {
    final result = decodeAiIntentForInput(
      {
        'intent': 'create_medication',
        'content': '降压药',
        'scheduled_at': '2026-08-19T20:00:00',
        'object_name': null,
        'location': null,
        'missing_field': null,
      },
      '请安排每天晚上八点服用降压药',
    );

    expect(result?.intent, AppIntent.createMedication);
    expect(result?.content, '降压药');
    expect(result?.scheduledAt, DateTime(2026, 8, 19, 20));
  });

  test('AI cannot invent a medication time', () {
    final result = decodeAiIntentForInput(
      {
        'intent': 'create_medication',
        'content': '降压药',
        'scheduled_at': '2026-08-20T08:00:00',
        'object_name': null,
        'location': null,
        'missing_field': null,
      },
      '每天提醒我服用降压药',
    );

    expect(result?.intent, AppIntent.createMedication);
    expect(result?.scheduledAt, isNull);
    expect(result?.missingField, 'time');
  });

  test('older Edge reminder response is upgraded to daily medication', () {
    final result = decodeAiIntentForInput({
      'intent': 'create_reminder',
      'content': '吃降压药',
      'scheduled_at': '2026-08-19T20:00:00+08:00',
      'object_name': null,
      'location': null,
      'missing_field': null,
    }, '记得每天晚上八点提醒我吃降压药');

    expect(result?.intent, AppIntent.createMedication);
    expect(result?.content, '降压药');
    expect(result?.scheduledAt, isNotNull);
  });

  test('AI cannot save a first-person plan subject as an object', () {
    final result = decodeAiIntentForInput({
      'intent': 'save_object',
      'content': null,
      'scheduled_at': null,
      'object_name': '我要',
      'location': '下午三点去超市买菜',
      'missing_field': null,
    }, '我要在下午三点去超市买菜');

    expect(result, isNull);
  });

  test('past clock time without a day becomes the next occurrence', () {
    final result = decodeAiIntentForInput({
      'intent': 'create_reminder',
      'content': '去超市买菜',
      'scheduled_at': '2026-08-19T15:00:00',
      'object_name': null,
      'location': null,
      'missing_field': 'time',
    }, '我要在下午三点去超市买菜', DateTime(2026, 8, 19, 15, 45));

    expect(result?.scheduledAt, DateTime(2026, 8, 20, 15));
    expect(result?.missingField, isNull);
  });
}
