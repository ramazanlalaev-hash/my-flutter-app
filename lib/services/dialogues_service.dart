import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:logger/logger.dart';

class DialoguesService {
  static final _logger = Logger();
  static final _supabase = Supabase.instance.client;

  /// Получить список диалогов для всех бизнесов юзера
  static Future<List<Map<String, dynamic>>> getDialoguesForUser(String userId) async {
    try {
      // Сначала находим все бизнесы юзера
      final businessesRes = await _supabase
          .from('businesses')
          .select('id, instagram_username, profile_picture_url')
          .eq('user_id', userId);

      final businesses = List<Map<String, dynamic>>.from(businessesRes);
      if (businesses.isEmpty) return [];

      final businessIds = businesses.map((b) => b['id'] as String).toList();

      // Загружаем диалоги для всех бизнесов юзера
      final dialoguesRes = await _supabase
          .from('conversations')
          .select('''
            id,
            business_id,
            ig_user_id,
            ig_user_name,
            ig_user_profile_pic,
            last_message_text,
            last_message_at,
            unread_count,
            is_bot_paused,
            created_at,
            updated_at
          ''')
          .inFilter('business_id', businessIds)
          .order('last_message_at', ascending: false);

      final dialogues = List<Map<String, dynamic>>.from(dialoguesRes);

      // Добавляем info о бизнесе к каждому диалогу
      final List<Map<String, dynamic>> result = [];
      for (final dialog in dialogues) {
        final business = businesses.firstWhere(
          (b) => b['id'] == dialog['business_id'],
          orElse: () => <String, dynamic>{},
        );
        result.add(<String, dynamic>{
          ...dialog,
          'business_username': business['instagram_username'],
          'business_pic': business['profile_picture_url'],
        });
      }

      _logger.i('✅ Loaded ${result.length} dialogues');
      return result;
    } catch (e) {
      _logger.e('❌ Load dialogues error: $e');
      return [];
    }
  }

  /// Получить все сообщения конкретного диалога
  static Future<List<Map<String, dynamic>>> getMessages(String conversationId) async {
    try {
      final messages = await _supabase
          .from('messages')
          .select('id, role, text, image_url, sent_at, metadata')
          .eq('conversation_id', conversationId)
          .order('sent_at', ascending: true);

      final result = List<Map<String, dynamic>>.from(messages);
      _logger.i('✅ Loaded ${result.length} messages');
      return result;
    } catch (e) {
      _logger.e('❌ Load messages error: $e');
      return [];
    }
  }

  /// Поставить бота на паузу для конкретного диалога
  static Future<bool> toggleBotPause(String conversationId, bool paused) async {
    try {
      await _supabase
          .from('conversations')
          .update({'is_bot_paused': paused})
          .eq('id', conversationId);

      _logger.i('✅ Bot pause toggled: $paused');
      return true;
    } catch (e) {
      _logger.e('❌ Toggle pause error: $e');
      return false;
    }
  }

  /// Отметить диалог прочитанным
  static Future<void> markAsRead(String conversationId) async {
    try {
      await _supabase
          .from('conversations')
          .update({'unread_count': 0})
          .eq('id', conversationId);
    } catch (e) {
      _logger.e('❌ Mark read error: $e');
    }
  }

  /// Realtime подписка на новые диалоги
  static RealtimeChannel subscribeToConversations({
    required List<String> businessIds,
    required Function() onUpdate,
  }) {
    final channel = _supabase
        .channel('conversations_realtime')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'conversations',
          callback: (payload) {
            _logger.i('🔄 Conversation update');
            onUpdate();
          },
        )
        .subscribe();
    return channel;
  }

  /// Realtime подписка на сообщения диалога
  static RealtimeChannel subscribeToMessages({
    required String conversationId,
    required Function(Map<String, dynamic>) onNewMessage,
  }) {
    final channel = _supabase
        .channel('messages_$conversationId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'conversation_id',
            value: conversationId,
          ),
          callback: (payload) {
            _logger.i('📨 New message');
            onNewMessage(payload.newRecord);
          },
        )
        .subscribe();
    return channel;
  }
}
