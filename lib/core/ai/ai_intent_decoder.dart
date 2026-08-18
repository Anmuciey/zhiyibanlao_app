import 'intent_parser.dart';

ParsedIntent? decodeAiIntent(Map<String, dynamic> json) {
  final intentName = json['intent'];
  if (intentName is! String) return null;

  final content = _optionalString(json['content']);
  final objectName = _cleanObjectName(_optionalString(json['object_name']));
  final location = _cleanLocation(_optionalString(json['location']));
  final missingField = _optionalString(json['missing_field']);
  final scheduledAt = _optionalDateTime(json['scheduled_at']);

  switch (intentName) {
    case 'create_reminder':
      if (content == null) return null;
      return ParsedIntent(
        intent: AppIntent.createReminder,
        content: content,
        scheduledAt: scheduledAt,
        missingField:
            scheduledAt == null ? (missingField ?? 'time') : missingField,
      );
    case 'create_medication':
      if (content == null) return null;
      return ParsedIntent(
        intent: AppIntent.createMedication,
        content: content,
        scheduledAt: scheduledAt,
        missingField:
            scheduledAt == null ? (missingField ?? 'time') : missingField,
      );
    case 'query_today':
      return const ParsedIntent(intent: AppIntent.queryToday);
    case 'save_object':
      if (objectName == null || location == null) return null;
      return ParsedIntent(
        intent: AppIntent.saveObject,
        objectName: objectName,
        location: location,
      );
    case 'query_object':
      if (objectName == null) return null;
      return ParsedIntent(
        intent: AppIntent.queryObject,
        objectName: objectName,
      );
    case 'medical_risk':
      return const ParsedIntent(intent: AppIntent.medicalRisk);
    case 'unknown':
      return const ParsedIntent(intent: AppIntent.unknown);
    default:
      return null;
  }
}

/// Decodes an AI response while enforcing a user-input constraint that the
/// model cannot safely infer: a reminder needs a concrete time expression.
/// Models sometimes turn “明天提醒我……” into tomorrow at the current clock
/// time. That is not what the user said, so force the normal follow-up prompt.
ParsedIntent? decodeAiIntentForInput(
  Map<String, dynamic> json,
  String userText,
) {
  final result = decodeAiIntent(json);
  if (result == null ||
      result.intent != AppIntent.createReminder ||
      result.scheduledAt == null ||
      _hasConcreteTimeExpression(userText)) {
    return result;
  }

  return ParsedIntent(
    intent: AppIntent.createReminder,
    content: result.content,
    missingField: 'time',
  );
}

bool _hasConcreteTimeExpression(String value) {
  final text = value.replaceAll(RegExp(r'\s+'), '');
  const chineseNumber = r'零〇一二两三四五六七八九十百';
  final clock = RegExp(
    '[0-9$chineseNumber]{1,3}(?:点|时)(?:[0-9$chineseNumber]{1,3}分|半)?',
  );
  final colonClock = RegExp(r'\d{1,2}[:：]\d{1,2}');
  final relative = RegExp(
    '[0-9$chineseNumber]+(?:分钟|小时时?)(?:后|以后|之后)',
  );
  return clock.hasMatch(text) ||
      colonClock.hasMatch(text) ||
      relative.hasMatch(text);
}

String? _optionalString(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

String? _cleanObjectName(String? value) {
  if (value == null) return null;
  final cleaned = value
      .replaceFirst(
        RegExp(
          r'^(?:我(?:想|要)?|我说|我想说|你要记得|请|麻烦)?(?:帮我)?(?:记得|记住|记一下|记下|记录一下|记录|记好|告诉我|提醒我)',
        ),
        '',
      )
      .replaceFirst(
        RegExp(
          r'^(?:这个|那个|这把|那把|这只|那只|一个|一把|一只|一件|一部|一串|我的|我把|把)',
        ),
        '',
      )
      .replaceAll(RegExp(r'(?:我)?(?:顺手|顺便|刚才)$'), '')
      .replaceFirst(RegExp(r'我$'), '')
      .trim();
  return cleaned.isEmpty ? null : cleaned;
}

String? _cleanLocation(String? value) {
  if (value == null) return null;
  final cleaned = value.replaceAll(RegExp(r'(?:了|吧|啊)$'), '').trim();
  return cleaned.isEmpty ? null : cleaned;
}

DateTime? _optionalDateTime(Object? value) {
  final text = _optionalString(value);
  if (text == null) return null;
  return DateTime.tryParse(text)?.toLocal();
}
