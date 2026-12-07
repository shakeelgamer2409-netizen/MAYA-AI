import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ai_service.dart';

class BuiltProject {
  final String id;
  final String title;
  final String type; // 'website' or 'flutter_app'
  final String prompt;
  final String code;
  final String createdAt;

  BuiltProject({
    required this.id,
    required this.title,
    required this.type,
    required this.prompt,
    required this.code,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'type': type,
        'prompt': prompt,
        'code': code,
        'createdAt': createdAt,
      };

  factory BuiltProject.fromJson(Map<String, dynamic> json) => BuiltProject(
        id: json['id']?.toString() ?? '',
        title: json['title']?.toString() ?? 'Untitled Project',
        type: json['type']?.toString() ?? 'website',
        prompt: json['prompt']?.toString() ?? '',
        code: json['code']?.toString() ?? '',
        createdAt: json['createdAt']?.toString() ?? '',
      );
}

class BuilderService {
  static const _storageKey = 'aira_built_projects_v1';

  static Future<List<BuiltProject>> getProjects() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => BuiltProject.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveProject(BuiltProject project) async {
    final projects = await getProjects();
    projects.insert(0, project);
    if (projects.length > 20) {
      projects.removeRange(20, projects.length);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(projects.map((p) => p.toJson()).toList()),
    );
  }

  static Future<void> deleteProject(String id) async {
    final projects = await getProjects();
    projects.removeWhere((p) => p.id == id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(projects.map((p) => p.toJson()).toList()),
    );
  }

  static Future<BuiltProject> generateProject({
    required AiService aiService,
    required String type,
    required String prompt,
  }) async {
    final isWebsite = type == 'website';
    final systemPrompt = isWebsite
        ? '''
You are Aira Pro Web Architect. Generate a complete, single-file, production-grade, responsive HTML5 website using Tailwind CSS CDN (<script src="https://cdn.tailwindcss.com"></script>) and clean vanilla JavaScript.
Requirements:
- Modern, executive-grade UI/UX with smooth animations, glassmorphism/clean typography, hero section, features/cards, interactive elements, and footer.
- Mobile-responsive and self-contained in ONE valid HTML document starting with <!DOCTYPE html>.
- Return ONLY the raw HTML code without markdown fences or explanations.
'''
        : '''
You are Aira Pro App Architect. Generate a complete, production-ready Flutter application in a single main.dart file using Material 3.
Requirements:
- Clean architecture, modern dark/light theme, interactive widgets, state management, and realistic sample data.
- Must be valid Dart code ready to paste into lib/main.dart.
- Return ONLY the raw Dart code without markdown fences or explanations.
''';

    final res = await aiService.sendTaskMessage(systemPrompt, prompt);
    var code = res.content.trim();
    // Strip accidental markdown fences
    if (code.startsWith('```')) {
      final firstNewline = code.indexOf('\n');
      if (firstNewline != -1) {
        code = code.substring(firstNewline + 1);
      }
      if (code.endsWith('```')) {
        code = code.substring(0, code.length - 3).trim();
      }
    }

    final title = prompt.length > 36 ? '${prompt.substring(0, 36)}...' : prompt;
    final project = BuiltProject(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      type: type,
      prompt: prompt,
      code: code,
      createdAt: DateTime.now().toIso8601String(),
    );
    await saveProject(project);
    return project;
  }

  static Future<void> shareProjectFile(BuiltProject project) async {
    final dir = await getTemporaryDirectory();
    final ext = project.type == 'website' ? 'html' : 'dart';
    final safeName = project.title
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final fileName = '${safeName.isEmpty ? 'aira_project' : safeName}.$ext';
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(project.code);
    await Share.shareXFiles([XFile(file.path)], text: 'Built with Aira Studio: ${project.title}');
  }
}