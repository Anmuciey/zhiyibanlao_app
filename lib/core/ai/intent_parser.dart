enum AppIntent {
  createReminder,
  createMedication,
  queryToday,
  saveObject,
  queryObject,
  clearAllData,
  medicalRisk,
  unknown,
}

/// Identifies whether an intent came from local rules, an AI service, or a
/// safe local fallback after an AI request could not be completed.
enum ParseSource { local, ai, fallback }

class ParsedIntent {
  const ParsedIntent({
    required this.intent,
    this.content,
    this.scheduledAt,
    this.objectName,
    this.location,
    this.missingField,
    this.source = ParseSource.local,
    this.sourceDetail,
  });

  final AppIntent intent;
  final String? content;
  final DateTime? scheduledAt;
  final String? objectName;
  final String? location;
  final String? missingField;
  final ParseSource source;
  final String? sourceDetail;

  ParsedIntent copyWith({ParseSource? source, String? sourceDetail}) {
    return ParsedIntent(
      intent: intent,
      content: content,
      scheduledAt: scheduledAt,
      objectName: objectName,
      location: location,
      missingField: missingField,
      source: source ?? this.source,
      sourceDetail: sourceDetail ?? this.sourceDetail,
    );
  }
}

abstract class IntentParser {
  Future<ParsedIntent> parse(String text, DateTime now);
}

/// MVP deterministic parser.
/// It handles the common reminder and object-memory phrases locally so these
/// core features do not depend on a network or an LLM.
class DemoIntentParser implements IntentParser {
  @override
  Future<ParsedIntent> parse(String text, DateTime now) async {
    final normalized = text
        .replaceAll(RegExp(r'\s+'), '')
        .replaceAll(RegExp(r'[，。！？、,.!?]'), '');

    if (_isMedicalRisk(normalized)) {
      return const ParsedIntent(intent: AppIntent.medicalRisk);
    }

    if (RegExp(r'^(?:请)?(?:帮我)?(?:清除|清空|删除|清楚)(?:全部|所有)(?:数据|内容)$')
        .hasMatch(normalized)) {
      return const ParsedIntent(intent: AppIntent.clearAllData);
    }

    if (normalized.contains('今天有什么') || normalized.contains('今天的提醒')) {
      return const ParsedIntent(intent: AppIntent.queryToday);
    }

    final objectMemory = _parseObjectMemory(normalized);
    if (objectMemory != null) {
      return objectMemory;
    }

    if (normalized.contains('在哪') || normalized.contains('哪里')) {
      final objectName = _cleanObjectName(
        normalized
            .replaceAll(RegExp(r'^(?:请问|麻烦)?(?:帮我)?(?:找一下|找找|找)?'), '')
            .replaceAll('我想找', '')
            .replaceAll('我的', '')
            .replaceAll('在哪里', '')
            .replaceAll('在哪儿', '')
            .replaceAll('在哪', '')
            .replaceAll('哪里', ''),
      );
      if (objectName.isNotEmpty) {
        return ParsedIntent(
          intent: AppIntent.queryObject,
          objectName: objectName,
        );
      }
    }

    final medication = _parseMedication(normalized, now);
    if (medication != null) return medication;

    // Put the longer conversational forms first.  Otherwise phrases such as
    // “提醒一下我” would match the shorter “提醒” and leave “一下我” in the
    // reminder content.
    final reminderTrigger = RegExp(
      r'(不要忘了提醒我|别忘了提醒我|别让我忘了|不要忘了|别忘了|'
      r'提醒一下我|提醒一下|提醒下我|提醒下|提醒我|提醒|叫我|喊我|告诉我)',
    );
    final reminderMatch = reminderTrigger.firstMatch(normalized);
    if (reminderMatch != null) {
      final rawContent = normalized.substring(reminderMatch.end);
      final timeBeforeTrigger = _extractTime(
        normalized.substring(0, reminderMatch.start),
        now,
      );
      // The trigger may appear before or after the time expression.  Clean
      // the text after it in both cases so “提醒我一下明天八点吃药” and
      // “今晚八点提醒我一下吃药” both keep only “吃药” as the content.
      // When a relative time is before the trigger, an absolute time in the
      // content can be intentional (for example “两分钟后提醒我三点开会”),
      // so only remove conversational fillers in that case.
      final content = _cleanReminderContent(
        rawContent,
        stripTime: timeBeforeTrigger == null,
      );
      final parsedTime = _extractTime(normalized, now);
      return ParsedIntent(
        intent: AppIntent.createReminder,
        content: content.isEmpty ? null : content,
        scheduledAt: parsedTime,
        missingField: parsedTime == null ? 'time' : null,
      );
    }

    return const ParsedIntent(intent: AppIntent.unknown);
  }

  ParsedIntent? _parseMedication(String text, DateTime now) {
    // In the general assistant only explicit recurring wording creates a
    // medication schedule. A one-off “两分钟后提醒我吃药” remains a normal
    // reminder, which avoids silently turning it into a daily instruction.
    if (!RegExp(r'(?:每天|每日|天天)').hasMatch(text) ||
        !RegExp(r'(?:吃药|服药|用药|服用|吃.+药)').hasMatch(text)) {
      return null;
    }
    final parsedTime = _extractTime(text, now);
    final nameMatch =
        RegExp(r'(?:服用|吃|服)([^，。！？]+?)(?:了|吧)?$').firstMatch(text);
    var name = nameMatch?.group(1)?.trim();
    name ??= '药';
    if (name == '药') name = '日常用药';
    return ParsedIntent(
      intent: AppIntent.createMedication,
      content: name,
      scheduledAt: parsedTime,
      missingField: parsedTime == null ? 'time' : null,
    );
  }

  ParsedIntent? _parseObjectMemory(String text) {
    const rememberVerb = r'(?:记住|记一下|记下|记录一下|记录|记好)';
    const politePrefix = r'^(?:请|麻烦)?(?:帮我)?';
    const placementVerb = r'(?:放在|放到|放进|放|搁在|搁到|搁进|搁|收在|收进|塞在|塞进|藏在|装在|挂在|摆在)';
    const placementFiller = r'(?:(?:我)?(?:顺手|顺便))?';

    // “我要在下午去买菜”“我准备在门口放椅子” describe a plan or
    // future action. The generic “X 在 Y” memory grammar must never treat
    // “我要/我准备” as an object name.
    if (RegExp(
      r'^(?:我|我们)(?:要|想|会|得|准备|打算|计划|需要|应该|必须)(?:在|去|到|把)',
    ).hasMatch(text)) {
      return null;
    }

    // A location statement is a memory, not a reminder. This must run before
    // the generic “告诉我” reminder trigger below.
    if (!text.contains('在哪里') &&
        !text.contains('在哪儿') &&
        !text.endsWith('在哪') &&
        !text.endsWith('哪里')) {
      final statement = RegExp(r'^(.+?)(?:在|位于)(.+)$').firstMatch(text);
      if (statement != null &&
          !RegExp(r'(?:放|搁|收|塞|藏|装|挂|摆)$').hasMatch(statement.group(1)!)) {
        var objectText = statement.group(1)!;
        final locationText = statement.group(2)!;
        objectText = objectText
            .replaceFirst(RegExp(r'^(?:我说|我想说|你要记得)'), '')
            .replaceFirst(
              RegExp(
                r'^(?:我(?:想|要)?|请|麻烦)?(?:帮我)?(?:记得|记住|记一下|记下|记录一下|记录|记好)',
              ),
              '',
            )
            .replaceFirst(RegExp(r'^(?:以后)?(?:告诉我|提醒我)'), '')
            .replaceFirst(RegExp(r'^(?:请|麻烦)?(?:帮我)?'), '');

        final objectName = _cleanObjectName(objectText);
        final location = _cleanLocation(locationText);
        final looksLikeTimedReminder =
            (text.contains('提醒我') || text.contains('告诉我')) &&
                (text.contains('明天') ||
                    text.contains('后天') ||
                    RegExp(r'\d|[一二两三四五六七八九十]点').hasMatch(text));
        if (!looksLikeTimedReminder &&
            objectName.isNotEmpty &&
            location.isNotEmpty) {
          return ParsedIntent(
            intent: AppIntent.saveObject,
            objectName: objectName,
            location: location,
          );
        }
      }
    }

    final patterns = <RegExp>[
      // “帮我记住钥匙放在玄关抽屉里”
      RegExp(
        '$politePrefix$rememberVerb(?:我的)?(?:把)?(.+?)'
        '$placementFiller$placementVerb(.+)\$',
      ),
      // “记录一下药盒在厨房柜子里”
      RegExp('$politePrefix$rememberVerb(?:我的)?(.+?)(?:在|位于)(.+)\$'),
      // “把遥控器放在茶几上记一下”
      RegExp(
        '$politePrefix(?:我的|我把|我)?(.+?)'
        '$placementFiller$placementVerb'
        '(.+?)(?:帮我)?$rememberVerb\$',
      ),
      // “钥匙放在玄关抽屉里”
      RegExp(
        '$politePrefix(?:我的|我把|我)?(.+?)'
        '$placementFiller$placementVerb(.+)\$',
      ),
    ];

    for (final pattern in patterns) {
      final match = pattern.firstMatch(text);
      if (match == null) continue;

      final objectName = _cleanObjectName(match.group(1)!);
      final location = _cleanLocation(match.group(2)!);
      if (objectName.isNotEmpty && location.isNotEmpty) {
        return ParsedIntent(
          intent: AppIntent.saveObject,
          objectName: objectName,
          location: location,
        );
      }
    }

    return null;
  }

  String _cleanObjectName(String value) {
    return value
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
        .replaceFirst(RegExp(r'^(?:我的|我把|把)'), '')
        .replaceAll(RegExp(r'(?:我)?(?:顺手|顺便|刚才)$'), '')
        .replaceFirst(RegExp(r'我$'), '')
        .replaceAll(RegExp(r'(?:呢|啊)$'), '')
        .trim();
  }

  String _cleanLocation(String value) {
    return value
        .replaceAll(
          RegExp(r'(?:了)?(?:请|麻烦)?(?:帮我)?(?:记住|记一下|记下|记录一下|记录|记好)$'),
          '',
        )
        .replaceAll(RegExp(r'(?:了|吧|啊)$'), '')
        .trim();
  }

  bool _isMedicalRisk(String text) {
    return text.contains('停药') ||
        text.contains('补吃') ||
        text.contains('几片') ||
        text.contains('换药') ||
        text.contains('剂量');
  }

  DateTime? _extractTime(String text, DateTime now) {
    if (RegExp(r'(?:一刻钟|一刻)(?:后|以后|之后)').hasMatch(text)) {
      return now.add(const Duration(minutes: 15));
    }
    if (RegExp(r'(?:半个小时|半小时)(?:后|以后|之后)').hasMatch(text)) {
      return now.add(const Duration(minutes: 30));
    }

    final relativeMinutes = RegExp(
      r'(?:过)?([零〇一二两俩三四五六七八九十百\d]+)(?:个)?分钟(?:后|以后|之后)',
    ).firstMatch(text);
    if (relativeMinutes != null) {
      final minutes = _number(relativeMinutes.group(1)!);
      if (minutes != null && minutes > 0) {
        return now.add(Duration(minutes: minutes));
      }
    }

    final relativeHours = RegExp(
      r'(?:过)?([零〇一二两俩三四五六七八九十百\d]+)(?:个)?小时(?:后|以后|之后)',
    ).firstMatch(text);
    if (relativeHours != null) {
      final hours = _number(relativeHours.group(1)!);
      if (hours != null && hours > 0) {
        return now.add(Duration(hours: hours));
      }
    }

    final hhmm = RegExp(r'(\d{1,2})[:：](\d{2})').firstMatch(text);
    if (hhmm != null) {
      final hour = int.tryParse(hhmm.group(1)!);
      final minute = int.tryParse(hhmm.group(2)!);
      if (hour != null && minute != null && hour < 24 && minute < 60) {
        return _clockTime(text, now, hour, minute);
      }
    }

    final spokenHour = RegExp(
      r'([一二两三四五六七八九十\d]{1,3})点(?:(半)|([零〇一二两俩三四五六七八九十\d]{1,3})分?)?',
    ).firstMatch(text);
    if (spokenHour != null) {
      final hour = _number(spokenHour.group(1)!);
      final minute = spokenHour.group(2) != null
          ? 30
          : spokenHour.group(3) == null
              ? 0
              : _number(spokenHour.group(3)!);
      if (hour != null && hour < 24 && minute != null && minute < 60) {
        return _clockTime(text, now, hour, minute);
      }
    }

    return null;
  }

  DateTime _clockTime(
    String text,
    DateTime now,
    int hour,
    int minute,
  ) {
    final isDayAfterTomorrow = text.contains('后天');
    final isTomorrow = text.contains('明天') ||
        text.contains('明早') ||
        text.contains('明晨') ||
        text.contains('明上午') ||
        text.contains('明晚');
    final isToday = text.contains('今天') ||
        text.contains('今早') ||
        text.contains('今晨') ||
        text.contains('今晚') ||
        text.contains('今夜');
    final hasExplicitDay = isDayAfterTomorrow || isTomorrow || isToday;
    var dayOffset = isDayAfterTomorrow ? 2 : (isTomorrow ? 1 : 0);
    var adjustedHour = hour;

    final isNight = text.contains('晚上') ||
        text.contains('夜里') ||
        text.contains('今晚') ||
        text.contains('今夜') ||
        text.contains('明晚');
    final isMidnight = text.contains('午夜');
    final isAfternoon = text.contains('下午');
    final isNoon = text.contains('中午');
    final isEarlyMorning = text.contains('凌晨');

    if ((isNight || isMidnight) && adjustedHour == 12) {
      adjustedHour = 0;
      dayOffset += 1;
    } else if ((isNight || isAfternoon || isNoon) && adjustedHour < 12) {
      adjustedHour += 12;
    } else if (isEarlyMorning && adjustedHour == 12) {
      adjustedHour = 0;
    }

    var result = DateTime(
      now.year,
      now.month,
      now.day + dayOffset,
      adjustedHour,
      minute,
    );
    if (!hasExplicitDay && !(isNight && hour == 12) && !result.isAfter(now)) {
      result = result.add(const Duration(days: 1));
    }
    return result;
  }

  String _cleanReminderContent(String value, {bool stripTime = true}) {
    // Only remove the filler “一下”; a standalone “下” can be the first
    // character of “下午”, which must remain part of the time expression.
    var cleaned = value.replaceFirst(RegExp(r'^(?:一下|一下子)'), '');
    if (!stripTime) return cleaned.trim();

    cleaned = cleaned
        .replaceFirst(
          RegExp(
            r'^(?:在|于)(?=(?:过)?[零〇一二两俩三四五六七八九十百\d]+(?:个)?(?:分钟|小时)(?:后|以后|之后)|'
            r'(?:一刻钟|一刻|半个小时|半小时)(?:后|以后|之后)|'
            r'(?:今天|明天|后天|今早|今晨|今晚|今夜|明早|明晨|明上午|明晚|凌晨|早上|上午|中午|下午|晚上|夜里|午夜)?'
            r'[一二两三四五六七八九十\d]{1,3}(?:点|时|[:：]))',
          ),
          '',
        )
        .replaceFirst(
          RegExp(
            r'^(?:过)?[零〇一二两俩三四五六七八九十百\d]+(?:个)?(?:分钟|小时)(?:后|以后|之后)',
          ),
          '',
        )
        .replaceFirst(RegExp(r'^(?:一刻钟|一刻|半个小时|半小时)(?:后|以后|之后)'), '')
        // Strip a day/period prefix separately.  This is deliberately two
        // steps: speech-to-text may produce “下午三点” and a single optional
        // group can otherwise backtrack and leave the first character behind.
        .replaceFirst(
          RegExp(r'^(?:今天|明天|后天|今早|今晨|今晚|今夜|明早|明晨|明上午|明晚)'),
          '',
        )
        .replaceFirst(
          RegExp(r'^(?:凌晨|早上|上午|中午|下午|晚上|夜里|午夜)'),
          '',
        )
        .replaceFirst(
          RegExp(
            r'^[一二两三四五六七八九十\d]{1,3}(?:点钟?|时|[:：])'
            r'(?:半|整|[零〇一二两俩三四五六七八九十\d]{0,3}分?)?',
          ),
          '',
        )
        .trim();
    return cleaned;
  }

  int? _number(String text) {
    final arabic = int.tryParse(text);
    if (arabic != null) return arabic;
    return _chineseNumber(text);
  }

  int? _chineseNumber(String text) {
    const digits = {
      '零': 0,
      '〇': 0,
      '一': 1,
      '二': 2,
      '两': 2,
      '俩': 2,
      '三': 3,
      '四': 4,
      '五': 5,
      '六': 6,
      '七': 7,
      '八': 8,
      '九': 9,
      '十': 10,
    };
    if (digits.containsKey(text)) return digits[text];
    if (text == '百' || text == '一百') return 100;

    final hundredParts = text.split('百');
    if (hundredParts.length == 2) {
      final hundreds = digits[hundredParts.first];
      if (hundreds == null || hundreds == 0) return null;
      if (hundredParts.last.isEmpty) return hundreds * 100;
      final remainder = _chineseNumber(hundredParts.last);
      return remainder == null ? null : hundreds * 100 + remainder;
    }

    final tenParts = text.split('十');
    if (tenParts.length == 2) {
      final tens = tenParts.first.isEmpty ? 1 : digits[tenParts.first];
      final ones = tenParts.last.isEmpty ? 0 : digits[tenParts.last];
      if (tens == null || ones == null) return null;
      return tens * 10 + ones;
    }

    var value = 0;
    for (final character in text.split('')) {
      final digit = digits[character];
      if (digit == null || digit == 10) return null;
      value = value * 10 + digit;
    }
    return value;
  }
}
