/// Модель бизнеса — один Instagram Business-аккаунт в системе.
///
/// В SaaS-версии каждый пользователь может подключить несколько бизнесов,
/// у каждого — свой токен, свой промпт, свой склад товаров.
class Business {
  /// Уникальный ID в нашей БД (Supabase)
  final String id;

  /// ID пользователя-владельца
  final String userId;

  /// ID Facebook Page (связь: FB Page → Instagram Business)
  final String fbPageId;

  /// ID Instagram Business Account (главный ID для Graph API)
  final String igBusinessId;

  /// @username в Instagram (например, "lr._parfum1")
  final String username;

  /// Отображаемое имя (например, "LR Parfum")
  final String name;

  /// URL аватарки Instagram-профиля
  final String? profilePictureUrl;

  /// Короткое описание ниши для AI
  final String? niche;

  /// Включен ли автоответ
  final bool autoReplyEnabled;

  /// Дата создания
  final DateTime createdAt;

  /// Дата последнего обновления
  final DateTime updatedAt;

  const Business({
    required this.id,
    required this.userId,
    required this.fbPageId,
    required this.igBusinessId,
    required this.username,
    required this.name,
    this.profilePictureUrl,
    this.niche,
    this.autoReplyEnabled = true,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Создание из JSON (Supabase)
  factory Business.fromJson(Map<String, dynamic> json) {
    return Business(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      fbPageId: json['fb_page_id'] as String,
      igBusinessId: json['ig_business_id'] as String,
      username: json['username'] as String,
      name: json['name'] as String,
      profilePictureUrl: json['profile_picture_url'] as String?,
      niche: json['niche'] as String?,
      autoReplyEnabled: json['auto_reply_enabled'] as bool? ?? true,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  /// Сериализация в JSON
  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'fb_page_id': fbPageId,
        'ig_business_id': igBusinessId,
        'username': username,
        'name': name,
        'profile_picture_url': profilePictureUrl,
        'niche': niche,
        'auto_reply_enabled': autoReplyEnabled,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  /// Копия с изменениями
  Business copyWith({
    String? id,
    String? userId,
    String? fbPageId,
    String? igBusinessId,
    String? username,
    String? name,
    String? profilePictureUrl,
    String? niche,
    bool? autoReplyEnabled,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Business(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      fbPageId: fbPageId ?? this.fbPageId,
      igBusinessId: igBusinessId ?? this.igBusinessId,
      username: username ?? this.username,
      name: name ?? this.name,
      profilePictureUrl: profilePictureUrl ?? this.profilePictureUrl,
      niche: niche ?? this.niche,
      autoReplyEnabled: autoReplyEnabled ?? this.autoReplyEnabled,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
