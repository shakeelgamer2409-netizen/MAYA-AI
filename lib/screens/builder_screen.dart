import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../services/ai_service.dart';
import '../services/builder_service.dart';

class BuilderScreen extends StatefulWidget {
  final AiService aiService;
  final String? initialType;
  final String? initialPrompt;

  const BuilderScreen({
    super.key,
    required this.aiService,
    this.initialType,
    this.initialPrompt,
  });

  @override
  State<BuilderScreen> createState() => _BuilderScreenState();
}

class _BuilderScreenState extends State<BuilderScreen>
    with SingleTickerProviderStateMixin {
  late final TextEditingController _promptController;
  late String _selectedType;
  bool _generating = false;
  BuiltProject? _currentProject;
  List<BuiltProject> _history = [];
  late final WebViewController _previewController;
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _selectedType = widget.initialType ?? 'website';
    _promptController = TextEditingController(text: widget.initialPrompt ?? '');
    _tabController = TabController(length: 2, vsync: this);
    _previewController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF07070C));
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final list = await BuilderService.getProjects();
    if (!mounted) return;
    setState(() {
      _history = list;
      if (_currentProject == null && list.isNotEmpty) {
        _openProject(list.first);
      }
    });
  }

  void _openProject(BuiltProject project) {
    setState(() {
      _currentProject = project;
      _selectedType = project.type;
    });
    if (project.type == 'website' && project.code.isNotEmpty) {
      _previewController.loadHtmlString(project.code);
    }
  }

  Future<void> _generate() async {
    final prompt = _promptController.text.trim();
    if (prompt.isEmpty || _generating) return;
    setState(() => _generating = true);
    try {
      final project = await BuilderService.generateProject(
        aiService: widget.aiService,
        type: _selectedType,
        prompt: prompt,
      );
      if (!mounted) return;
      _openProject(project);
      await _loadHistory();
      if (_selectedType == 'website') {
        _tabController.animateTo(0);
      } else {
        _tabController.animateTo(1);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Build error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  void dispose() {
    _promptController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF07070C),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0E0E18),
        title: const Text('Aira App & Web Studio'),
        actions: [
          if (_currentProject != null)
            IconButton(
              icon: const Icon(Icons.share, color: Color(0xFF22D3EE)),
              tooltip: 'Export / Share File',
              onPressed: () => BuilderService.shareProjectFile(_currentProject!),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(child: Text('Website (HTML5)')),
                        selected: _selectedType == 'website',
                        selectedColor: const Color(0xFF22D3EE),
                        labelStyle: TextStyle(
                          color: _selectedType == 'website' ? Colors.black : Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                        onSelected: (_) => setState(() => _selectedType = 'website'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(child: Text('Flutter App (Dart)')),
                        selected: _selectedType == 'flutter_app',
                        selectedColor: const Color(0xFF7C6CF0),
                        labelStyle: TextStyle(
                          color: _selectedType == 'flutter_app' ? Colors.white : Colors.white70,
                          fontWeight: FontWeight.w600,
                        ),
                        onSelected: (_) => setState(() => _selectedType = 'flutter_app'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _promptController,
                        style: const TextStyle(color: Colors.white, fontSize: 13.5),
                        maxLines: 2,
                        decoration: InputDecoration(
                          hintText: _selectedType == 'website'
                              ? 'Describe your professional website...'
                              : 'Describe your Flutter mobile app...',
                          hintStyle: const TextStyle(color: Color(0xFF7B7D96)),
                          filled: true,
                          fillColor: const Color(0xFF141422),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF22D3EE),
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _generating ? null : _generate,
                      child: _generating
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                            )
                          : const Text('Build', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (_history.isNotEmpty)
            SizedBox(
              height: 36,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: _history.length,
                itemBuilder: (ctx, i) {
                  final p = _history[i];
                  final active = _currentProject?.id == p.id;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      backgroundColor: active
                          ? const Color(0xFF22D3EE).withValues(alpha: 0.22)
                          : const Color(0xFF161624),
                      label: Text(
                        '${p.type == 'website' ? '🌐' : '📱'} ${p.title}',
                        style: const TextStyle(color: Colors.white, fontSize: 11.5),
                      ),
                      onPressed: () => _openProject(p),
                    ),
                  );
                },
              ),
            ),
          TabBar(
            controller: _tabController,
            indicatorColor: const Color(0xFF22D3EE),
            tabs: const [
              Tab(text: 'Live Preview'),
              Tab(text: 'Source Code'),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _currentProject == null
                    ? const Center(
                        child: Text(
                          'Describe a website or app above and tap Build.',
                          style: TextStyle(color: Color(0xFF8B8BA7)),
                        ),
                      )
                    : _currentProject!.type == 'website'
                        ? WebViewWidget(controller: _previewController)
                        : Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.phone_android, size: 48, color: Color(0xFF7C6CF0)),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'Flutter App Generated!',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Switch to Source Code tab or tap Share to export main.dart.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: Color(0xFF9EA0BC)),
                                  ),
                                ],
                              ),
                            ),
                          ),
                _currentProject == null
                    ? const Center(
                        child: Text('No code yet.', style: TextStyle(color: Color(0xFF8B8BA7))),
                      )
                    : Stack(
                        children: [
                          SingleChildScrollView(
                            padding: const EdgeInsets.all(14),
                            child: SelectableText(
                              _currentProject!.code,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12,
                                color: Color(0xFFE2E8F0),
                              ),
                            ),
                          ),
                          Positioned(
                            right: 14,
                            bottom: 14,
                            child: FloatingActionButton.small(
                              backgroundColor: const Color(0xFF22D3EE),
                              foregroundColor: Colors.black,
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: _currentProject!.code));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Code copied to clipboard')),
                                );
                              },
                              child: const Icon(Icons.copy),
                            ),
                          ),
                        ],
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}