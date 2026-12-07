import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../services/ai_service.dart';
import '../services/media_studio_service.dart';

class MediaStudioScreen extends StatefulWidget {
  final AiService aiService;
  final String? initialMode; // 'photo', 'video_reel', 'video_3d'

  const MediaStudioScreen({
    super.key,
    required this.aiService,
    this.initialMode,
  });

  @override
  State<MediaStudioScreen> createState() => _MediaStudioScreenState();
}

class _MediaStudioScreenState extends State<MediaStudioScreen> {
  final TextEditingController _promptCtrl = TextEditingController();
  String _mode = 'photo';
  String _style = 'Anime';
  bool _generating = false;
  List<CreativeMediaItem> _items = [];
  CreativeMediaItem? _activeItem;
  late final WebViewController _webCtrl;

  static const _styles = [
    'Anime',
    'Cyberpunk 3D',
    'Photorealistic',
    'Cinematic',
    '3D Pixar',
  ];

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode ?? 'photo';
    _webCtrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF04050B));
    _load();
  }

  Future<void> _load() async {
    final items = await MediaStudioService.getItems();
    if (!mounted) return;
    setState(() {
      _items = items;
      if (items.isNotEmpty && _activeItem == null) {
        _selectItem(items.first);
      }
    });
  }

  void _selectItem(CreativeMediaItem item) {
    setState(() => _activeItem = item);
    if (item.type != 'photo' && item.htmlContent.isNotEmpty) {
      _webCtrl.loadHtmlString(item.htmlContent);
    }
  }

  Future<void> _generate() async {
    final prompt = _promptCtrl.text.trim();
    if (prompt.isEmpty) return;
    setState(() => _generating = true);
    try {
      CreativeMediaItem item;
      if (_mode == 'photo') {
        item = await MediaStudioService.generatePhoto(
          prompt: prompt,
          style: _style,
        );
      } else if (_mode == 'video_reel') {
        item = await MediaStudioService.generateVideoReel(
          aiService: widget.aiService,
          prompt: prompt,
          style: _style,
        );
      } else {
        item = await MediaStudioService.generate3DVideo(
          aiService: widget.aiService,
          prompt: prompt,
          style: _style,
        );
      }
      _promptCtrl.clear();
      await _load();
      _selectItem(item);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Generation error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Aira Creative Studio'),
        actions: [
          if (_activeItem != null)
            IconButton(
              tooltip: 'Share / Export',
              icon: const Icon(Icons.share_rounded),
              onPressed: () => MediaStudioService.shareItem(_activeItem!),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'photo',
                      icon: Icon(Icons.image_rounded, size: 16),
                      label: Text('AI Photo'),
                    ),
                    ButtonSegment(
                      value: 'video_reel',
                      icon: Icon(Icons.movie_creation_rounded, size: 16),
                      label: Text('AI Video'),
                    ),
                    ButtonSegment(
                      value: 'video_3d',
                      icon: Icon(Icons.view_in_ar_rounded, size: 16),
                      label: Text('3D Video'),
                    ),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (v) => setState(() => _mode = v.first),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _styles.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final s = _styles[i];
                      final selected = s == _style;
                      return ChoiceChip(
                        label: Text(s, style: const TextStyle(fontSize: 12)),
                        selected: selected,
                        onSelected: (_) => setState(() => _style = s),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _promptCtrl,
                        decoration: InputDecoration(
                          hintText: _mode == 'photo'
                              ? 'Describe AI photo (e.g. Cyberpunk Tokyo girl)...'
                              : (_mode == 'video_reel'
                                  ? 'Describe AI video reel story...'
                                  : 'Describe 3D motion video scene...'),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _generating ? null : _generate,
                      child: _generating
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Create'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _activeItem == null
                ? Center(
                    child: Text(
                      'Generate AI Photos, Video Reels, or 3D Motion Videos',
                      style: TextStyle(
                        color: isDark ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: _activeItem!.type == 'photo'
                          ? Image.network(
                              _activeItem!.imageUrl,
                              fit: BoxFit.contain,
                              loadingBuilder: (_, child, progress) {
                                if (progress == null) return child;
                                return const Center(
                                  child: CircularProgressIndicator(),
                                );
                              },
                              errorBuilder: (_, __, ___) => const Center(
                                child: Text('Could not load generated image'),
                              ),
                            )
                          : WebViewWidget(controller: _webCtrl),
                    ),
                  ),
          ),
          if (_items.isNotEmpty)
            SizedBox(
              height: 82,
              child: ListView.separated(
                padding: const EdgeInsets.all(10),
                scrollDirection: Axis.horizontal,
                itemCount: _items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final item = _items[i];
                  final active = _activeItem?.id == item.id;
                  return InkWell(
                    onTap: () => _selectItem(item),
                    child: Container(
                      width: 140,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: active
                              ? const Color(0xFF22D3EE)
                              : Colors.grey.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            item.type == 'photo'
                                ? 'PHOTO'
                                : (item.type == 'video_3d'
                                    ? '3D VIDEO'
                                    : 'VIDEO REEL'),
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF22D3EE),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _promptCtrl.dispose();
    super.dispose();
  }
}