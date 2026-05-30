/// Версия промпта бота.
///
/// Каждое изменение промпта создаёт новую версию — это позволяет:
/// - Откатываться на предыдущие версии
/// - Видеть историю изменений
/// - Сравнивать, что поменялось
class PromptVersion {
  final String id;
  final String businessId;

  /// Порядковый номер версии (1, 2, 3, ...)
  final int versionNumber;

  /// Сам текст промпта
  final String content;

  /// Комментарий/описание изменений (опционально)
  /// Например: "Сделал более дружелюбным"
  final String? changeNote;

  /// Источник изменения: manual (ручной) / ai (AI-правка)
  final String source; // 'manual' | 'ai'

  /// Это активная версия?
  final bool isActive;

  /// ID родительской версии (на основе которой создана)
  final String? parentVersionId;

  final DateTime createdAt;

  const PromptVersion({
    required this.id,
    required this.businessId,
    required this.versionNumber,
    required this.content,
    this.changeNote,
    this.source = 'manual',
    this.isActive = false,
    this.parentVersionId,
    required this.createdAt,
  });

  bool get isAiGenerated => source == 'ai';

  factory PromptVersion.fromJson(Map<String, dynamic> json) {
    return PromptVersion(
      id: json['id'] as String,
      businessId: json['business_id'] as String,
      versionNumber: json['version_number'] as int,
      content: json['content'] as String,
      changeNote: json['change_note'] as String?,
      source: json['source'] as String? ?? 'manual',
      isActive: json['is_active'] as bool? ?? false,
      parentVersionId: json['parent_version_id'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'business_id': businessId,
        'version_number': versionNumber,
        'content': content,
        'change_note': changeNote,
        'source': source,
        'is_active': isActive,
        'parent_version_id': parentVersionId,
        'created_at': createdAt.toIso8601String(),
      };
}
