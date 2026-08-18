import 'package:flutter_test/flutter_test.dart';
import 'package:zhiyi_app/core/ai/intent_parser.dart';

void main() {
  test('parses a daily medication reminder', () async {
    final result = await DemoIntentParser().parse(
      '每天晚上八点提醒我吃降压药',
      DateTime(2026, 8, 19, 10),
    );

    expect(result.intent, AppIntent.createMedication);
    expect(result.content, '降压药');
    expect(result.scheduledAt, DateTime(2026, 8, 19, 20));
    expect(result.missingField, isNull);
  });

  test('daily medication reminder asks for a missing time', () async {
    final result = await DemoIntentParser().parse(
      '每天提醒我服用阿司匹林',
      DateTime(2026, 8, 19, 10),
    );

    expect(result.intent, AppIntent.createMedication);
    expect(result.content, '阿司匹林');
    expect(result.missingField, 'time');
  });

  test('one-off medicine reminder stays a normal reminder', () async {
    final result = await DemoIntentParser().parse(
      '两分钟后提醒我吃药',
      DateTime(2026, 8, 19, 10),
    );

    expect(result.intent, AppIntent.createReminder);
    expect(result.content, '吃药');
  });

  final parser = DemoIntentParser();

  test('解析下午四点提醒', () async {
    final now = DateTime(2026, 7, 29, 14, 0);
    final result = await parser.parse('下午四点提醒我收衣服', now);

    expect(result.intent, AppIntent.createReminder);
    expect(result.content, '收衣服');
    expect(result.scheduledAt, DateTime(2026, 7, 29, 16, 0));
    expect(result.missingField, isNull);
  });

  test('缺时间时只标记 time 缺失', () async {
    final now = DateTime(2026, 7, 29, 14, 0);
    final result = await parser.parse('明天提醒我交电费', now);

    expect(result.intent, AppIntent.createReminder);
    expect(result.content, '交电费');
    expect(result.missingField, 'time');
  });

  test('解析中文两分钟后的提醒', () async {
    final now = DateTime(2026, 7, 29, 14, 0);
    final result = await parser.parse('两分钟后提醒我喝水', now);

    expect(result.intent, AppIntent.createReminder);
    expect(result.content, '喝水');
    expect(result.scheduledAt, DateTime(2026, 7, 29, 14, 2));
    expect(result.missingField, isNull);
  });

  test('解析阿拉伯数字和以后表达', () async {
    final now = DateTime(2026, 7, 29, 14, 0);
    final result = await parser.parse('2 分钟以后提醒我吃药', now);

    expect(result.intent, AppIntent.createReminder);
    expect(result.content, '吃药');
    expect(result.scheduledAt, DateTime(2026, 7, 29, 14, 2));
  });

  test('兼容语音识别返回的数字点钟', () async {
    final now = DateTime(2026, 7, 29, 14, 0);
    final result = await parser.parse('明天下午4点提醒我取快递', now);

    expect(result.intent, AppIntent.createReminder);
    expect(result.content, '取快递');
    expect(result.scheduledAt, DateTime(2026, 7, 30, 16, 0));
    expect(result.missingField, isNull);
  });

  test('兼容点半表达', () async {
    final now = DateTime(2026, 7, 29, 14, 0);
    final result = await parser.parse('明天下午四点半提醒我取快递', now);

    expect(result.scheduledAt, DateTime(2026, 7, 30, 16, 30));
  });

  test('相对时间优先于提醒内容中的绝对时间', () async {
    final now = DateTime(2026, 7, 29, 14, 0);
    final result = await parser.parse('两分钟后提醒我三点开会', now);

    expect(result.content, '三点开会');
    expect(result.scheduledAt, DateTime(2026, 7, 29, 14, 2));
  });

  test('兼容语音标点和省略“我”', () async {
    final now = DateTime(2026, 7, 29, 14, 0);
    final result = await parser.parse('过两分钟以后，提醒喝水。', now);

    expect(result.intent, AppIntent.createReminder);
    expect(result.content, '喝水');
    expect(result.scheduledAt, DateTime(2026, 7, 29, 14, 2));
  });

  test('兼容叫我表达', () async {
    final now = DateTime(2026, 7, 29, 14, 0);
    final result = await parser.parse('两分钟后叫我收衣服', now);

    expect(result.intent, AppIntent.createReminder);
    expect(result.content, '收衣服');
    expect(result.scheduledAt, DateTime(2026, 7, 29, 14, 2));
  });

  test('提醒我睡觉的两分钟后表达不会丢失时间', () async {
    final now = DateTime(2026, 7, 29, 23, 58);
    final result = await parser.parse('两分钟后提醒我睡觉', now);

    expect(result.intent, AppIntent.createReminder);
    expect(result.content, '睡觉');
    expect(result.scheduledAt, DateTime(2026, 7, 30, 0, 0));
    expect(result.missingField, isNull);
  });

  test('晚上十二点按午夜处理而不是中午', () async {
    final now = DateTime(2026, 7, 29, 14, 0);
    final result = await parser.parse('晚上12点提醒我睡觉', now);

    expect(result.intent, AppIntent.createReminder);
    expect(result.content, '睡觉');
    expect(result.scheduledAt, DateTime(2026, 7, 30, 0, 0));
  });

  test('支持半小时后的提醒', () async {
    final now = DateTime(2026, 7, 29, 14, 0);
    final result = await parser.parse('半小时后提醒我休息', now);

    expect(result.content, '休息');
    expect(result.scheduledAt, DateTime(2026, 7, 29, 14, 30));
  });

  test('时间说在提醒我后面时仍能提取干净内容', () async {
    final now = DateTime(2026, 7, 29, 14, 0);
    final result = await parser.parse('提醒我两分钟后睡觉', now);

    expect(result.content, '睡觉');
    expect(result.scheduledAt, DateTime(2026, 7, 29, 14, 2));
  });

  test('覆盖日常口语提醒并只保留真正的提醒内容', () async {
    final now = DateTime(2026, 7, 29, 14, 0);
    final cases = <String, ({String content, DateTime? scheduledAt})>{
      '提醒一下我明天早上八点吃药': (
        content: '吃药',
        scheduledAt: DateTime(2026, 7, 30, 8),
      ),
      '明早八点叫我取快递': (
        content: '取快递',
        scheduledAt: DateTime(2026, 7, 30, 8),
      ),
      '今晚八点别让我忘了关灯': (
        content: '关灯',
        scheduledAt: DateTime(2026, 7, 29, 20),
      ),
      '请在十分钟后提醒我喝水': (
        content: '喝水',
        scheduledAt: DateTime(2026, 7, 29, 14, 10),
      ),
      '记得提醒我下午三点量血压': (
        content: '量血压',
        scheduledAt: DateTime(2026, 7, 29, 15),
      ),
      '明天别让我忘了取快递': (
        content: '取快递',
        scheduledAt: null,
      ),
      '明天晚上提醒我睡觉': (
        content: '睡觉',
        scheduledAt: null,
      ),
      '提醒我明天八点收衣服': (
        content: '收衣服',
        scheduledAt: DateTime(2026, 7, 30, 8),
      ),
      '提醒我在晚上八点吃药': (
        content: '吃药',
        scheduledAt: DateTime(2026, 7, 29, 20),
      ),
      '后天上午九点半提醒我复诊': (
        content: '复诊',
        scheduledAt: DateTime(2026, 7, 31, 9, 30),
      ),
      '等会儿提醒我休息': (
        content: '休息',
        scheduledAt: null,
      ),
    };

    for (final entry in cases.entries) {
      final result = await parser.parse(entry.key, now);
      expect(result.intent, AppIntent.createReminder, reason: entry.key);
      expect(result.content, entry.value.content, reason: entry.key);
      expect(result.scheduledAt, entry.value.scheduledAt, reason: entry.key);
      expect(result.missingField,
          entry.value.scheduledAt == null ? 'time' : isNull,
          reason: entry.key);
    }
  });

  test('能记录眼镜以外的物品', () async {
    final result = await parser.parse('帮我记住钥匙放在玄关抽屉里', DateTime(2026, 7, 29));

    expect(result.intent, AppIntent.saveObject);
    expect(result.objectName, '钥匙');
    expect(result.location, '玄关抽屉里');
  });

  test('清除顺手等口语填充词后记录物品', () async {
    final result = await parser.parse('公交卡我顺手搁蓝色外套兜里了', DateTime(2026, 7, 29));

    expect(result.intent, AppIntent.saveObject);
    expect(result.objectName, '公交卡');
    expect(result.location, '蓝色外套兜里');
  });

  test('省略记住也能记录物品', () async {
    final result = await parser.parse('遥控器放在茶几上', DateTime(2026, 7, 29));

    expect(result.intent, AppIntent.saveObject);
    expect(result.objectName, '遥控器');
    expect(result.location, '茶几上');
  });

  test('兼容放到和记一下表达', () async {
    final result = await parser.parse('记一下手机放到床头柜', DateTime(2026, 7, 29));

    expect(result.intent, AppIntent.saveObject);
    expect(result.objectName, '手机');
    expect(result.location, '床头柜');
  });

  test('兼容物品在某处表达', () async {
    final result = await parser.parse('记录一下药盒在厨房柜子里', DateTime(2026, 7, 29));

    expect(result.intent, AppIntent.saveObject);
    expect(result.objectName, '药盒');
    expect(result.location, '厨房柜子里');
  });

  test('自然语言告诉我物品位置时不误判为提醒', () async {
    final result = await parser.parse(
      '记得告诉我我的抽屉在水泥柜里',
      DateTime(2026, 7, 29),
    );

    expect(result.intent, AppIntent.saveObject);
    expect(result.objectName, '抽屉');
    expect(result.location, '水泥柜里');
  });

  test('直接陈述物品位置时保存为生活记忆', () async {
    final result = await parser.parse('我的抽屉在水泥柜里', DateTime(2026, 7, 29));

    expect(result.intent, AppIntent.saveObject);
    expect(result.objectName, '抽屉');
    expect(result.location, '水泥柜里');
  });

  test('第一人称计划句不会被误存为物品位置', () async {
    final cases = [
      '我要在下午三点去超市买菜',
      '我要在厨房做饭',
      '我准备在门口放一把椅子',
      '我打算在客厅看电视',
    ];

    for (final text in cases) {
      final result = await parser.parse(text, DateTime(2026, 7, 29));
      expect(result.intent, isNot(AppIntent.saveObject), reason: text);
    }
  });

  test('我想说物品位置仍然可以保存', () async {
    final result = await parser.parse('我想说水杯在衣服架上', DateTime(2026, 7, 29));

    expect(result.intent, AppIntent.saveObject);
    expect(result.objectName, '水杯');
    expect(result.location, '衣服架上');
  });

  test('兼容先说物品后说记一下', () async {
    final result = await parser.parse('把老花镜放在书桌抽屉记一下', DateTime(2026, 7, 29));

    expect(result.intent, AppIntent.saveObject);
    expect(result.objectName, '老花镜');
    expect(result.location, '书桌抽屉');
  });

  test('能查询眼镜以外的物品', () async {
    final result = await parser.parse('帮我找一下遥控器在哪里', DateTime(2026, 7, 29));

    expect(result.intent, AppIntent.queryObject);
    expect(result.objectName, '遥控器');
  });

  test('医疗风险问题不做判断', () async {
    final result = await parser.parse('我漏了要不要补吃', DateTime(2026, 7, 29));
    expect(result.intent, AppIntent.medicalRisk);
  });

  test('日常物品记忆会剥离口语前缀并保留物品名', () async {
    final cases = <String, List<String>>{
      '记得水杯在衣服架上': ['水杯', '衣服架上'],
      '我记住钥匙放在门口柜子里了': ['钥匙', '门口柜子里'],
      '请帮我记一下药盒在客厅抽屉里': ['药盒', '客厅抽屉里'],
      '水杯我顺手搁蓝色外套兜里了': ['水杯', '蓝色外套兜里'],
      '把眼镜收在床头柜里记一下': ['眼镜', '床头柜里'],
      '公交卡塞进玄关的小抽屉': ['公交卡', '玄关的小抽屉'],
      '我的帽子挂在门后': ['帽子', '门后'],
      '记得告诉我雨伞在鞋柜旁边': ['雨伞', '鞋柜旁边'],
    };

    for (final entry in cases.entries) {
      final result = await parser.parse(entry.key, DateTime(2026, 7, 29));
      expect(result.intent, AppIntent.saveObject, reason: entry.key);
      expect(result.objectName, entry.value[0], reason: entry.key);
      expect(result.location, entry.value[1], reason: entry.key);
    }
  });
}
