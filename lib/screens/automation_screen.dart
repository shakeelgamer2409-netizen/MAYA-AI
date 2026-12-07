import 'package:flutter/material.dart';
import '../services/automation_service.dart';
import '../services/action_handler.dart';
import '../models/agent_action.dart';

class AutomationScreen extends StatefulWidget {
  final ActionHandler? actionHandler;

  const AutomationScreen({super.key, this.actionHandler});

  @override
  State<AutomationScreen> createState() => _AutomationScreenState();
}

class _AutomationScreenState extends State<AutomationScreen> {
  List<AutomationRule> _rules = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rules = await AutomationService.getRules();
    if (!mounted) return;
    setState(() {
      _rules = rules;
      _loading = false;
    });
  }

  Future<void> _runRule(AutomationRule rule) async {
    if (widget.actionHandler == null) return;
    Map<String, dynamic> params = {};
    if (rule.actionType == 'toggle_dnd' || rule.actionType == 'toggle_flashlight') {
      params = {'enable': rule.actionParam.toLowerCase() != 'false'};
    } else if (rule.actionType == 'set_ringer_mode') {
      params = {'mode': rule.actionParam.isEmpty ? 'silent' : rule.actionParam};
    } else if (rule.actionType == 'open_app') {
      params = {'app_name': rule.actionParam};
    }

    await widget.actionHandler!.execute(
      AgentAction(
        action: rule.actionType == 'speak_text' ? 'none' : rule.actionType,
        params: params,
        response: rule.actionParam,
      ),
    );
    await AutomationService.markRun(rule.id);
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Executed "${rule.name}"')),
      );
    }
  }

  void _showAddDialog() {
    final nameCtrl = TextEditingController();
    final filterCtrl = TextEditingController();
    final paramCtrl = TextEditingController();
    String trigger = 'whatsapp_message';
    String actionType = 'toggle_dnd';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF12121E),
          title: const Text(
            'New Jarvis Automation',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Rule Name',
                    hintText: 'e.g. Night Silent Mode',
                    labelStyle: TextStyle(color: Color(0xFF8B8BA7)),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: trigger,
                  dropdownColor: const Color(0xFF1A1A2E),
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Trigger',
                    labelStyle: TextStyle(color: Color(0xFF8B8BA7)),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'whatsapp_message', child: Text('WhatsApp Message')),
                    DropdownMenuItem(value: 'incoming_call', child: Text('Incoming Call')),
                    DropdownMenuItem(value: 'battery_low', child: Text('Battery Low (%)')),
                    DropdownMenuItem(value: 'manual', child: Text('Manual / Voice Trigger')),
                  ],
                  onChanged: (v) => setDialogState(() => trigger = v ?? 'manual'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: filterCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Filter (optional)',
                    hintText: 'Sender name or battery % (e.g. 20)',
                    labelStyle: TextStyle(color: Color(0xFF8B8BA7)),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: actionType,
                  dropdownColor: const Color(0xFF1A1A2E),
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Action',
                    labelStyle: TextStyle(color: Color(0xFF8B8BA7)),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'toggle_dnd', child: Text('Toggle DND (true/false)')),
                    DropdownMenuItem(value: 'set_ringer_mode', child: Text('Set Ringer (silent/vibrate/normal)')),
                    DropdownMenuItem(value: 'toggle_flashlight', child: Text('Flashlight (true/false)')),
                    DropdownMenuItem(value: 'open_app', child: Text('Open App (name)')),
                    DropdownMenuItem(value: 'speak_text', child: Text('Speak Alert')),
                  ],
                  onChanged: (v) => setDialogState(() => actionType = v ?? 'toggle_dnd'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: paramCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Action Value',
                    hintText: 'true / silent / WhatsApp / text',
                    labelStyle: TextStyle(color: Color(0xFF8B8BA7)),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF22D3EE)),
              onPressed: () async {
                final rule = AutomationRule(
                  id: 'auto_${DateTime.now().millisecondsSinceEpoch}',
                  name: nameCtrl.text.trim().isEmpty ? 'Jarvis Rule' : nameCtrl.text.trim(),
                  trigger: trigger,
                  triggerFilter: filterCtrl.text.trim(),
                  actionType: actionType,
                  actionParam: paramCtrl.text.trim(),
                );
                await AutomationService.addRule(rule);
                if (ctx.mounted) Navigator.pop(ctx);
                _load();
              },
              child: const Text('Save', style: TextStyle(color: Colors.black)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF07070C),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0E0E18),
        title: const Text('Jarvis Automation Studio'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: Color(0xFF22D3EE)),
            onPressed: _showAddDialog,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _rules.isEmpty
              ? const Center(
                  child: Text(
                    'No automations yet. Tap + to create one.',
                    style: TextStyle(color: Color(0xFF8B8BA7)),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: _rules.length,
                  itemBuilder: (ctx, i) {
                    final r = _rules[i];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF12121E),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: r.enabled
                              ? const Color(0xFF22D3EE).withValues(alpha: 0.45)
                              : Colors.white10,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.bolt, color: Color(0xFF22D3EE), size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  r.name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                              Switch(
                                value: r.enabled,
                                activeThumbColor: const Color(0xFF22D3EE),
                                onChanged: (val) async {
                                  await AutomationService.toggleRule(r.id, val);
                                  _load();
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'When: ${r.trigger}${r.triggerFilter.isNotEmpty ? ' (${r.triggerFilter})' : ''}  →  Do: ${r.actionType} ${r.actionParam}',
                            style: const TextStyle(color: Color(0xFF9EA0BC), fontSize: 12.5),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton.icon(
                                onPressed: () => _runRule(r),
                                icon: const Icon(Icons.play_arrow, size: 18, color: Color(0xFF10B981)),
                                label: const Text('Run Now', style: TextStyle(color: Color(0xFF10B981))),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                                onPressed: () async {
                                  await AutomationService.deleteRule(r.id);
                                  _load();
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF22D3EE),
        foregroundColor: Colors.black,
        onPressed: _showAddDialog,
        icon: const Icon(Icons.add),
        label: const Text('New Rule'),
      ),
    );
  }
}