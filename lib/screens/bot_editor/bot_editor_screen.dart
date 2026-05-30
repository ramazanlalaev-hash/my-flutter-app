import 'package:flutter/material.dart';
import '../../config/prompts.dart';
import '../../services/supabase_service.dart';
import '../../widgets/bot_toggle_switch.dart';
import 'ai_chat_screen.dart';

class BotEditorScreen extends StatefulWidget {
  const BotEditorScreen({super.key});

  @override
  State<BotEditorScreen> createState() => _BotEditorScreenState();
}

class _BotEditorScreenState extends State<BotEditorScreen> {
  final _supabase = SupabaseService.instance;
  final _promptController = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;
  Map<String, dynamic>? _activePrompt;
  int _currentVersion = 0;
  bool _hasUnsavedChanges = false;
  String _originalText = '';

  @override
  void initState() {
    super.initState();
    _loadActivePrompt();
    _promptController.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    final hasChanges = _promptController.text != _originalText;
    if (hasChanges != _hasUnsavedChanges) {
      setState(() => _hasUnsavedChanges = hasChanges);
    }
  }

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  /// Загрузить активный промпт из БД (или дефолт)
  Future<void> _loadActivePrompt() async {
    setState(() => _isLoading = true);

    try {
      final response = await _supabase.client
          .from('prompt_versions')
          .select()
          .eq('business_id', SupabaseService.devBusinessId)
          .eq('is_active', true)
          .maybeSingle();

      if (response != null) {
        setState(() {
          _activePrompt = response;
          _currentVersion = response['version_number'] as int;
          _promptController.text = response['content'] as String;
          _originalText = response['content'] as String;
        });
      } else {
        setState(() {
          _promptController.text = DefaultPrompts.starter;
          _originalText = DefaultPrompts.starter;
          _currentVersion = 0;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ Ошибка: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Сохранить как новую версию
  Future<void> _saveAsNewVersion({
    String? changeNote,
    String source = 'manual',
  }) async {
    if (_promptController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('⚠️ Промпт не может быть пустым')),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      // 1. Деактивируем старые версии
      await _supabase.client
          .from('prompt_versions')
          .update({'is_active': false})
          .eq('business_id', SupabaseService.devBusinessId)
          .eq('is_active', true);

      // 2. Создаём новую активную версию
      final newVersion = _currentVersion + 1;
      final response = await _supabase.client
          .from('prompt_versions')
          .insert({
            'business_id': SupabaseService.devBusinessId,
            'version_number': newVersion,
            'content': _promptController.text,
            'change_note': changeNote,
            'source': source,
            'is_active': true,
            'parent_version_id': _activePrompt?['id'],
          })
          .select()
          .single();

      setState(() {
        _activePrompt = response;
        _currentVersion = newVersion;
        _originalText = _promptController.text;
        _hasUnsavedChanges = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Версия $newVersion сохранена'),
            backgroundColor: const Color(0xFF10B981),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ Ошибка: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  /// Показать историю версий
  Future<void> _showVersionHistory() async {
    final versions = await _supabase.client
        .from('prompt_versions')
        .select()
        .eq('business_id', SupabaseService.devBusinessId)
        .order('version_number', ascending: false);

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1A1A21),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        minChildSize: 0.4,
        expand: false,
        builder: (_, scrollController) => Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'История версий',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
            ),
            Expanded(
              child: versions.isEmpty
                  ? const Center(child: Text('История пуста'))
                  : ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.all(16),
                      itemCount: versions.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final v = versions[i];
                        final isActive = v['is_active'] as bool;
                        return Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: isActive
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFF6366F1)
                                      .withValues(alpha: 0.3),
                              child: Text('${v['version_number']}'),
                            ),
                            title: Text('Версия ${v['version_number']}'),
                            subtitle: Text(
                              '${v['change_note'] ?? "Без описания"}\n'
                              '${v['source'] == 'ai' ? "🤖 AI" : "✍️ Вручную"}',
                            ),
                            trailing: isActive
                                ? const Chip(label: Text('Активная'))
                                : TextButton(
                                    onPressed: () {
                                      Navigator.of(ctx).pop();
                                      _restoreVersion(v);
                                    },
                                    child: const Text('Откатить'),
                                  ),
                            isThreeLine: true,
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// Откатиться на версию
  Future<void> _restoreVersion(Map<String, dynamic> version) async {
    setState(() {
      _promptController.text = version['content'] as String;
    });

    await _saveAsNewVersion(
      changeNote: 'Откат на версию ${version['version_number']}',
      source: 'manual',
    );
  }

  /// Открыть AI-чат для правок
  Future<void> _openAIChat() async {
    if (_hasUnsavedChanges) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Несохранённые изменения'),
          content: const Text('Сохранить перед открытием AI-чата?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Отмена'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Сохранить'),
            ),
          ],
        ),
      );
      if (confirm == null) return;
      if (confirm) await _saveAsNewVersion(changeNote: 'Ручное сохранение');
    }

    if (!mounted) return;
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => AIChatScreen(
          currentPrompt: _promptController.text,
        ),
      ),
    );

    if (result != null && result.isNotEmpty && mounted) {
      setState(() {
        _promptController.text = result;
      });
      await _saveAsNewVersion(
        changeNote: 'Правка через AI-чат',
        source: 'ai',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Text('🤖 Бот'),
            if (_currentVersion > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFF6366F1).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'v$_currentVersion',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF6366F1),
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          // ⭐ НОВОЕ — переключатель вкл/выкл бота
          const BotToggleSwitch(),
          IconButton(
            icon: const Icon(Icons.history),
            onPressed: _showVersionHistory,
            tooltip: 'История версий',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_bot_editor',
        onPressed: _openAIChat,
        icon: const Icon(Icons.auto_awesome),
        label: const Text('AI-чат'),
        backgroundColor: const Color(0xFFEC4899),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: TextField(
                      controller: _promptController,
                      maxLines: null,
                      expands: true,
                      textAlignVertical: TextAlignVertical.top,
                      style: const TextStyle(
                        fontSize: 14,
                        fontFamily: 'monospace',
                        height: 1.5,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Промпт бота...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ),
                if (_hasUnsavedChanges)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.1),
                      border: Border(
                        top: BorderSide(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.3),
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.edit, color: Color(0xFFF59E0B)),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Есть несохранённые изменения',
                            style: TextStyle(color: Color(0xFFF59E0B)),
                          ),
                        ),
                        TextButton(
                          onPressed: _isSaving
                              ? null
                              : () async {
                                  final note = await _askChangeNote();
                                  if (note != null) {
                                    await _saveAsNewVersion(changeNote: note);
                                  }
                                },
                          child: _isSaving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Text('Сохранить'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  Future<String?> _askChangeNote() async {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Что изменилось?'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: 'Например: сделал более дружелюбным',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(
              controller.text.trim().isEmpty
                  ? 'Без описания'
                  : controller.text.trim(),
            ),
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
  }
}
