/// Роль отправителя сообщения
enum ChatRole {
  user,      // пользователь (ты / клиент в IG)
  assistant, // AI (Gemini)
  system,    // системное сообщение
}

/// Универсальная модель сообщения.
///
/// Используется для:
/// - Чата с AI для правки промпта
/// - Истории диалогов с клиентами в Direct
class ChatMessage {
  final String id;
  final ChatRole role;
  final String content;

  /// Опциональное изображение (URL)
  final String? imageUrl;

  /// Метаданные (например, diff промпта, ID товара и т.д.)
  final Map<String, dynamic>? metadata;

  final DateTime createdAt;

  const ChatMessage({
    required this.id,
    required this.role,
    required this.content,
    this.imageUrl,
    this.metadata,
    required this.createdAt,
  });

  bool get isUser => role == ChatRole.user;
  bool get isAssistant => role == ChatRole.assistant;
  bool get isSystem => role == ChatRole.system;

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] as String,
      role: ChatRole.values.firstWhere(
        (r) => r.name == json['role'],
        orElse: () => ChatRole.user,
      ),
      content: json['content'] as String,
      imageUrl: json['image_url'] as String?,
      metadata: json['metadata'] as Map<String, dynamic>?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'role': role.name,
        'content': content,
        'image_url': imageUrl,
        'metadata': metadata,
        'created_at': createdAt.toIso8601String(),
      };
}
