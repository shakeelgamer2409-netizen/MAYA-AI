import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ai_service.dart';

class CreativeMediaItem {
  final String id;
  final String type; // 'photo', 'video_reel', 'video_3d'
  final String title;
  final String prompt;
  final String style;
  final String imageUrl; // For photo or poster
  final String htmlContent; // For 3D video / animated storyboard reel
  final DateTime createdAt;

  CreativeMediaItem({
    required this.id,
    required this.type,
    required this.title,
    required this.prompt,
    required this.style,
    this.imageUrl = '',
    this.htmlContent = '',
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'title': title,
        'prompt': prompt,
        'style': style,
        'imageUrl': imageUrl,
        'htmlContent': htmlContent,
        'createdAt': createdAt.toIso8601String(),
      };

  factory CreativeMediaItem.fromJson(Map<String, dynamic> json) =>
      CreativeMediaItem(
        id: json['id']?.toString() ?? '',
        type: json['type']?.toString() ?? 'photo',
        title: json['title']?.toString() ?? 'Aira Creation',
        prompt: json['prompt']?.toString() ?? '',
        style: json['style']?.toString() ?? 'Cinematic',
        imageUrl: json['imageUrl']?.toString() ?? '',
        htmlContent: json['htmlContent']?.toString() ?? '',
        createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
            DateTime.now(),
      );
}

class MediaStudioService {
  static const _storageKey = 'aira_creative_media_v1';

  static Future<List<CreativeMediaItem>> getItems() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) =>
              CreativeMediaItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveItem(CreativeMediaItem item) async {
    final items = await getItems();
    items.insert(0, item);
    if (items.length > 20) items.removeRange(20, items.length);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  static Future<void> deleteItem(String id) async {
    final items = await getItems();
    items.removeWhere((e) => e.id == id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  static String buildPhotoUrl(String prompt, {String style = 'Cinematic'}) {
    final styled = '$prompt, $style style, ultra detailed, 8k, sharp focus';
    final encoded = Uri.encodeComponent(styled);
    final seed = DateTime.now().millisecondsSinceEpoch % 99999;
    return 'https://image.pollinations.ai/prompt/$encoded?width=1024&height=1024&nologo=true&seed=$seed';
  }

  static Future<CreativeMediaItem> generatePhoto({
    required String prompt,
    String style = 'Cinematic',
  }) async {
    final url = buildPhotoUrl(prompt, style: style);
    final item = CreativeMediaItem(
      id: 'img_${DateTime.now().millisecondsSinceEpoch}',
      type: 'photo',
      title: prompt.length > 30 ? '${prompt.substring(0, 27)}...' : prompt,
      prompt: prompt,
      style: style,
      imageUrl: url,
      createdAt: DateTime.now(),
    );
    await saveItem(item);
    return item;
  }

  static Future<CreativeMediaItem> generateVideoReel({
    required AiService aiService,
    required String prompt,
    String style = 'Cinematic',
  }) async {
    List<String> scenes = [
      '$prompt establishing wide shot',
      '$prompt dramatic close up action',
      '$prompt glowing futuristic finale',
    ];
    String narration = 'Aira AI Storyboard: $prompt';

    if (aiService.isConfigured) {
      try {
        final raw = await aiService.sendMessage(
          'Create a 3-scene short video storyboard for: "$prompt" in $style style. '
          'Return ONLY JSON: {"narration":"short 1 sentence voiceover","scenes":["scene 1 visual prompt","scene 2 visual prompt","scene 3 visual prompt"]}',
          isAgentMode: false,
        );
        final match = RegExp(r'\{[\s\S]*\}').firstMatch(raw);
        if (match != null) {
          final parsed = jsonDecode(match.group(0)!) as Map<String, dynamic>;
          if (parsed['narration'] != null) {
            narration = parsed['narration'].toString();
          }
          if (parsed['scenes'] is List && (parsed['scenes'] as List).isNotEmpty) {
            scenes = (parsed['scenes'] as List)
                .take(4)
                .map((e) => e.toString())
                .toList();
          }
        }
      } catch (_) {}
    }

    final urls = scenes.map((s) => buildPhotoUrl(s, style: style)).toList();
    final html = _buildReelHtml(
      title: prompt,
      narration: narration,
      imageUrls: urls,
    );

    final item = CreativeMediaItem(
      id: 'vid_${DateTime.now().millisecondsSinceEpoch}',
      type: 'video_reel',
      title: prompt.length > 30 ? '${prompt.substring(0, 27)}...' : prompt,
      prompt: prompt,
      style: style,
      imageUrl: urls.first,
      htmlContent: html,
      createdAt: DateTime.now(),
    );
    await saveItem(item);
    return item;
  }

  static Future<CreativeMediaItem> generate3DVideo({
    required AiService aiService,
    required String prompt,
    String style = 'Cyberpunk 3D',
  }) async {
    String themeColor = '#22d3ee';
    String secondaryColor = '#7c6cf0';
    String headline = prompt.length > 28 ? prompt.substring(0, 28) : prompt;

    if (aiService.isConfigured) {
      try {
        final raw = await aiService.sendMessage(
          'Pick 2 hex colors and a short 4-word title for a 3D WebGL motion video about: "$prompt". '
          'Return ONLY JSON: {"title":"...","primary":"#22d3ee","secondary":"#7c6cf0"}',
          isAgentMode: false,
        );
        final match = RegExp(r'\{[\s\S]*\}').firstMatch(raw);
        if (match != null) {
          final parsed = jsonDecode(match.group(0)!) as Map<String, dynamic>;
          headline = parsed['title']?.toString() ?? headline;
          themeColor = parsed['primary']?.toString() ?? themeColor;
          secondaryColor = parsed['secondary']?.toString() ?? secondaryColor;
        }
      } catch (_) {}
    }

    final html = _build3DVideoHtml(
      title: headline,
      subtitle: prompt,
      primaryHex: themeColor,
      secondaryHex: secondaryColor,
    );

    final item = CreativeMediaItem(
      id: 'vid3d_${DateTime.now().millisecondsSinceEpoch}',
      type: 'video_3d',
      title: headline,
      prompt: prompt,
      style: style,
      htmlContent: html,
      createdAt: DateTime.now(),
    );
    await saveItem(item);
    return item;
  }

  static Future<void> shareItem(CreativeMediaItem item) async {
    final dir = await getTemporaryDirectory();
    if (item.type == 'photo' && item.imageUrl.isNotEmpty) {
      final res = await http.get(Uri.parse(item.imageUrl));
      final file = File('${dir.path}/${item.id}.jpg');
      await file.writeAsBytes(res.bodyBytes);
      await Share.shareXFiles([XFile(file.path)], text: 'Created by Aira AI: ${item.prompt}');
    } else {
      final file = File('${dir.path}/${item.id}.html');
      await file.writeAsString(item.htmlContent);
      await Share.shareXFiles([XFile(file.path)], text: 'Aira 3D/Video Creation: ${item.title}');
    }
  }

  static String _buildReelHtml({
    required String title,
    required String narration,
    required List<String> imageUrls,
  }) {
    final imgsJson = jsonEncode(imageUrls);
    final safeTitle = const HtmlEscape().convert(title);
    final safeNarration = const HtmlEscape().convert(narration);
    return '''<!DOCTYPE html>
<html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<style>
*{margin:0;padding:0;box-sizing:border-box}
body{background:#05060c;color:#fff;font-family:system-ui,sans-serif;overflow:hidden;height:100vh;display:flex;flex-direction:column;justify-content:center;align-items:center}
.stage{position:relative;width:100%;height:100%;overflow:hidden}
.slide{position:absolute;inset:0;background-size:cover;background-position:center;opacity:0;transform:scale(1);transition:opacity 1.2s ease,transform 6s ease}
.slide.active{opacity:1;transform:scale(1.12)}
.overlay{position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0.2) 0%,rgba(5,6,12,0.85) 100%);display:flex;flex-direction:column;justify-content:flex-end;padding:24px}
.badge{display:inline-block;background:rgba(34,211,238,0.2);border:1px solid #22d3ee;color:#22d3ee;padding:4px 10px;border-radius:999px;font-size:11px;margin-bottom:8px;width:fit-content}
h2{font-size:20px;margin-bottom:6px}
p{font-size:13px;color:#cbd5e1;line-height:1.4}
.bar{height:3px;background:rgba(255,255,255,0.2);border-radius:3px;margin-top:14px;overflow:hidden}
.fill{height:100%;width:0%;background:#22d3ee;transition:width 0.2s linear}
</style></head>
<body>
<div class="stage" id="stage">
  <div class="overlay">
    <div class="badge">AIRA AI VIDEO REEL</div>
    <h2>$safeTitle</h2>
    <p>$safeNarration</p>
    <div class="bar"><div class="fill" id="fill"></div></div>
  </div>
</div>
<script>
const urls = $imgsJson;
const stage = document.getElementById('stage');
const fill = document.getElementById('fill');
const slides = urls.map((u, i) => {
  const d = document.createElement('div');
  d.className = 'slide' + (i === 0 ? ' active' : '');
  d.style.backgroundImage = 'url("' + u + '")';
  stage.insertBefore(d, stage.firstChild);
  return d;
});
let idx = 0;
let progress = 0;
setInterval(() => {
  progress += 2;
  if (progress > 100) {
    progress = 0;
    slides[idx].classList.remove('active');
    idx = (idx + 1) % slides.length;
    slides[idx].classList.add('active');
  }
  fill.style.width = progress + '%';
}, 90);
</script></body></html>''';
  }

  static String _build3DVideoHtml({
    required String title,
    required String subtitle,
    required String primaryHex,
    required String secondaryHex,
  }) {
    final safeTitle = const HtmlEscape().convert(title);
    final safeSub = const HtmlEscape().convert(subtitle);
    return '''<!DOCTYPE html>
<html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<style>
*{margin:0;padding:0;box-sizing:border-box}
body{background:#04050b;color:#fff;font-family:system-ui,sans-serif;overflow:hidden;height:100vh}
canvas{display:block;width:100vw;height:100vh}
.hud{position:fixed;bottom:20px;left:18px;right:18px;background:rgba(10,12,24,0.65);backdrop-filter:blur(10px);border:1px solid rgba(255,255,255,0.14);border-radius:16px;padding:14px 16px}
.tag{font-size:10px;letter-spacing:1.4px;color:$primaryHex;font-weight:700;margin-bottom:4px}
h1{font-size:18px;margin-bottom:4px}
p{font-size:12px;color:#cbd5e1}
</style></head>
<body>
<div class="hud">
  <div class="tag">AIRA 3D MOTION STUDIO</div>
  <h1>$safeTitle</h1>
  <p>$safeSub</p>
</div>
<script src="https://cdn.jsdelivr.net/npm/three@0.160.0/build/three.min.js"></script>
<script>
const scene = new THREE.Scene();
const camera = new THREE.PerspectiveCamera(55, innerWidth/innerHeight, 0.1, 100);
camera.position.z = 5.2;
const renderer = new THREE.WebGLRenderer({antialias:true});
renderer.setSize(innerWidth, innerHeight);
renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
document.body.appendChild(renderer.domElement);

const pColor = new THREE.Color('$primaryHex');
const sColor = new THREE.Color('$secondaryHex');

scene.add(new THREE.AmbientLight(0xffffff, 0.5));
const l1 = new THREE.PointLight(pColor, 3, 20); l1.position.set(3,3,4); scene.add(l1);
const l2 = new THREE.PointLight(sColor, 2.5, 20); l2.position.set(-3,-2,3); scene.add(l2);

const core = new THREE.Mesh(
  new THREE.IcosahedronGeometry(1.15, 2),
  new THREE.MeshStandardMaterial({color:pColor, wireframe:true, emissive:pColor, emissiveIntensity:0.45})
);
scene.add(core);

const inner = new THREE.Mesh(
  new THREE.OctahedronGeometry(0.68, 1),
  new THREE.MeshStandardMaterial({color:sColor, metalness:0.85, roughness:0.15})
);
scene.add(inner);

const ring = new THREE.Mesh(
  new THREE.TorusGeometry(1.85, 0.035, 16, 100),
  new THREE.MeshBasicMaterial({color:pColor})
);
scene.add(ring);

const starsGeo = new THREE.BufferGeometry();
const pos = new Float32Array(600 * 3);
for(let i=0;i<pos.length;i++) pos[i]=(Math.random()-0.5)*16;
starsGeo.setAttribute('position', new THREE.BufferAttribute(pos, 3));
const stars = new THREE.Points(starsGeo, new THREE.PointsMaterial({color:0xffffff, size:0.04}));
scene.add(stars);

const clock = new THREE.Clock();
function animate(){
  requestAnimationFrame(animate);
  const t = clock.getElapsedTime();
  core.rotation.y = t * 0.6; core.rotation.x = Math.sin(t*0.4)*0.3;
  inner.rotation.y = -t * 1.1; inner.rotation.z = t * 0.5;
  ring.rotation.x = Math.PI/2.4 + Math.sin(t*0.8)*0.25;
  ring.rotation.y = t * 0.4;
  stars.rotation.y = t * 0.05;
  camera.position.x = Math.sin(t * 0.35) * 0.6;
  camera.position.y = Math.cos(t * 0.25) * 0.35;
  camera.lookAt(0,0,0);
  renderer.render(scene, camera);
}
animate();
</script></body></html>''';
  }
}