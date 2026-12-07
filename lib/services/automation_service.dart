import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class AutomationRule {
  final String id;
  final String name;
  final String trigger; // whatsapp_message, incoming_call, battery_low, manual
  final String triggerFilter; // e.g. sender name or battery %
  final String actionType; // toggle_dnd, set_ringer, toggle_flashlight, speak_text, open_app, ai_command
  final String actionParam;
  final bool enabled;
  final String? lastRun;

  AutomationRule({
    required this.id,
    required this.name,
    required this.trigger,
    this.triggerFilter = '',
    required this.actionType,
    this.actionParam = '',
    this.enabled = true,
    this.lastRun,
  });

  AutomationRule copyWith({
    bool? enabled,
    String? lastRun,
  }) {
    return AutomationRule(
      id: id,
      name: name,
      trigger: trigger,
      triggerFilter: triggerFilter,
      actionType: actionType,
      actionParam: actionParam,
      enabled: enabled ?? this.enabled,
      lastRun: lastRun ?? this.lastRun,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'trigger': trigger,
        'triggerFilter': triggerFilter,
        'actionType': actionType,
        'actionParam': actionParam,
        'enabled': enabled,
        'lastRun': lastRun,
      };

  factory AutomationRule.fromJson(Map<String, dynamic> json) => AutomationRule(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? 'Automation',
        trigger: json['trigger']?.toString() ?? 'manual',
        triggerFilter: json['triggerFilter']?.toString() ?? '',
        actionType: json['actionType']?.toString() ?? 'speak_text',
        actionParam: json['actionParam']?.toString() ?? '',
        enabled: json['enabled'] != false,
        lastRun: json['lastRun']?.toString(),
      );
}

class AutomationService {
  static const _storageKey = 'aira_automations_v1';

  static Future<List<AutomationRule>> getRules() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) {
      final defaults = _defaultRules();
      await _saveAll(defaults);
      return defaults;
    }
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => AutomationRule.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return _defaultRules();
    }
  }

  static List<AutomationRule> _defaultRules() => [
        AutomationRule(
          id: 'auto_eco_battery',
          name: 'Low Battery Eco Guard',
          trigger: 'battery_low',
          triggerFilter: '15',
          actionType: 'toggle_flashlight',
          actionParam: 'false',
          enabled: true,
        ),
        AutomationRule(
          id: 'auto_vip_whatsapp',
          name: 'VIP WhatsApp Voice Alert',
          trigger: 'whatsapp_message',
          triggerFilter: '',
          actionType: 'speak_text',
          actionParam: 'Sir, new WhatsApp message received.',
          enabled: false,
        ),
      ];

  static Future<void> _saveAll(List<AutomationRule> rules) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(rules.map((r) => r.toJson()).toList()),
    );
  }

  static Future<void> addRule(AutomationRule rule) async {
    final rules = await getRules();
    rules.insert(0, rule);
    await _saveAll(rules);
  }

  static Future<void> toggleRule(String id, bool enabled) async {
    final rules = await getRules();
    final updated = rules
        .map((r) => r.id == id ? r.copyWith(enabled: enabled) : r)
        .toList();
    await _saveAll(updated);
  }

  static Future<void> markRun(String id) async {
    final rules = await getRules();
    final now = DateTime.now().toIso8601String();
    final updated =
        rules.map((r) => r.id == id ? r.copyWith(lastRun: now) : r).toList();
    await _saveAll(updated);
  }

  static Future<void> deleteRule(String id) async {
    final rules = await getRules();
    rules.removeWhere((r) => r.id == id);
    await _saveAll(rules);
  }

  static Future<List<AutomationRule>> matchingRules({
    required String trigger,
    String? contextText,
    int? batteryLevel,
  }) async {
    final rules = await getRules();
    return rules.where((r) {
      if (!r.enabled || r.trigger != trigger) return false;
      if (trigger == 'battery_low' && batteryLevel != null) {
        final limit = int.tryParse(r.triggerFilter.trim()) ?? 15;
        return batteryLevel <= limit;
      }
      if (r.triggerFilter.trim().isNotEmpty && contextText != null) {
        return contextText
            .toLowerCase()
            .contains(r.triggerFilter.trim().toLowerCase());
      }
      return true;
    }).toList();
  }
}
