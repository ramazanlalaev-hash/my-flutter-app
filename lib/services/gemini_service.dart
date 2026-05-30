import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

/// Сервис для работы с Google Gemini AI
/// С автоматическим retry, фолбэком и дружелюбными ошибками
class GeminiService {
  GeminiService._();
  static final GeminiService instance = GeminiService._();

  // ========================================
  // 🎯 МОДЕЛИ — от быстрой к мощной
  // ========================================
  
  /// Основная модель (быстрая)
  static const String primaryModelName = 'gemini-2.5-flash';
  
  /// Фолбэк при перегрузке Flash
  static const String fallbackModelName = 'gemini-2.5-pro';

  GenerativeModel? _primaryModel;
  GenerativeModel? _fallbackModel;

  /// Получить API-ключ из .env
  String get _apiKey {
    final key = dotenv.env['GEMINI_API_KEY'];
    if (key == null || key.isEmpty) {
      throw Exception('GEMINI_API_KEY не найден в .env');
    }
    return key;
  }

  /// Основная модель (ленивая инициализация)
  GenerativeModel get primaryModel {
    _primaryModel ??= GenerativeModel(
      model: primaryModelName,
      apiKey: _apiKey,
      generationConfig: GenerationConfig(
        temperature: 0.7,
        topK: 40,
        topP: 0.95,
        maxOutputTokens: 2048,
      ),
    );
    return _primaryModel!;
  }

  /// Фолбэк-модель
  GenerativeModel get fallbackModel {
    _fallbackModel ??= GenerativeModel(
      model: fallbackModelName,
      apiKey: _apiKey,
      generationConfig: GenerationConfig(
        temperature: 0.7,
        topK: 40,
        topP: 0.95,
        maxOutputTokens: 2048,
      ),
    );
    return _fallbackModel!;
  }

  /// Умный вызов Gemini с retry и фолбэком
  /// 
  /// Порядок попыток:
  /// 1. gemini-2.5-flash (попытка 1)
  /// 2. gemini-2.5-flash (попытка 2 через 2 сек)
  /// 3. gemini-2.5-flash (попытка 3 через 4 сек)
  /// 4. gemini-2.5-pro (фолбэк)
  Future<String> _generateWithRetry(List<Content> contents) async {
    int flashAttempts = 0;
    const maxFlashAttempts = 3;

    // Пробуем Flash с retry
    while (flashAttempts < maxFlashAttempts) {
      try {
        flashAttempts++;
        if (kDebugMode) {
          debugPrint('🤖 Gemini Flash попытка $flashAttempts/$maxFlashAttempts');
        }
        
        final response = await primaryModel.generateContent(contents);
        final text = response.text;
        
        if (text == null || text.trim().isEmpty) {
          throw Exception('Пустой ответ от Gemini');
        }
        
        if (kDebugMode) {
          debugPrint('✅ Gemini Flash ответил (${text.length} символов)');
        }
        return text;
        
      } catch (e) {
        final errorStr = e.toString();
        final isOverloaded = errorStr.contains('503') || 
                             errorStr.contains('UNAVAILABLE') ||
                             errorStr.contains('high demand');
        
        if (kDebugMode) {
          debugPrint('⚠️ Gemini Flash ошибка (попытка $flashAttempts): ${errorStr.substring(0, 100)}');
        }
        
        // Если это НЕ 503 — пробрасываем сразу
        if (!isOverloaded) {
          rethrow;
        }
        
        // Если попытки Flash кончились — пробуем Pro
        if (flashAttempts >= maxFlashAttempts) break;
        
        // Ждём с экспоненциальной задержкой: 2s, 4s
        final delay = Duration(seconds: 2 * flashAttempts);
        if (kDebugMode) {
          debugPrint('⏳ Ждём ${delay.inSeconds} сек перед повтором...');
        }
        await Future.delayed(delay);
      }
    }

    // Все попытки Flash не удались — пробуем Pro
    if (kDebugMode) {
      debugPrint('🔄 Переключаюсь на Gemini Pro (фолбэк)');
    }
    
    try {
      final response = await fallbackModel.generateContent(contents);
      final text = response.text;
      
      if (text == null || text.trim().isEmpty) {
        throw Exception('Пустой ответ от Gemini Pro');
      }
      
      if (kDebugMode) {
        debugPrint('✅ Gemini Pro ответил (${text.length} символов)');
      }
      return text;
      
    } catch (e) {
      final errorStr = e.toString();
      if (kDebugMode) {
        debugPrint('❌ Gemini Pro тоже упал: ${errorStr.substring(0, 100)}');
      }
      
      // Превращаем техническую ошибку в дружелюбное сообщение
      if (errorStr.contains('503') || errorStr.contains('UNAVAILABLE')) {
        throw Exception(
          'Серверы Google сейчас сильно загружены. '
          'Попробуй через 1-2 минуты 🙏',
        );
      } else if (errorStr.contains('429') || errorStr.contains('RESOURCE_EXHAUSTED')) {
        throw Exception(
          'Превышен дневной лимит запросов Gemini. '
          'Подожди до завтра или добавь billing в Google Cloud 💳',
        );
      } else if (errorStr.contains('401') || errorStr.contains('403')) {
        throw Exception(
          'API-ключ невалидный. Проверь GEMINI_API_KEY в .env 🔑',
        );
      } else {
        throw Exception('Что-то пошло не так: ${errorStr.substring(0, 100)}');
      }
    }
  }

  // ========================================
  // 📝 ГЕНЕРАЦИЯ И ПРАВКА ПРОМПТОВ
  // ========================================

  /// Создать первичный промпт по описанию бизнеса
  Future<String> generateInitialPrompt({
    required String businessName,
    required String niche,
    String? description,
  }) async {
    final systemInstruction = '''
Ты эксперт по созданию промптов для AI-ботов в Instagram Direct.
Твоя задача — написать системный промпт для бота-продавца.

Требования:
- На русском языке
- Дружелюбный, но профессиональный тон
- Бот знает товары из переменной {products}
- Бот может упоминать товары по номеру: "товар №5"
- Длина 300-500 слов
- Используй плейсхолдеры: {business_name}, {niche}, {products}

Выдай ТОЛЬКО сам промпт. Без вступлений и комментариев.
''';

    final prompt = '''
Создай системный промпт для Instagram-бота-консультанта.

Бизнес: $businessName
Ниша: $niche
${description != null ? "Описание: $description" : ""}
''';

    return _generateWithRetry([
      Content.text(systemInstruction),
      Content.text(prompt),
    ]);
  }

  /// Отредактировать существующий промпт по запросу пользователя
  Future<String> editPrompt({
    required String currentPrompt,
    required String userRequest,
  }) async {
    final systemInstruction = '''
Ты эксперт по промпт-инженерии для AI-ботов.
Тебе дан текущий промпт для Instagram-бота и запрос на его изменение.
Твоя задача — вернуть НОВУЮ, отредактированную версию промпта.

Правила:
- Сохрани структуру промпта
- Учти запрос пользователя
- Не добавляй комментариев и объяснений
- Выдай ТОЛЬКО новую версию промпта
''';

    final userMessage = '''
ТЕКУЩИЙ ПРОМПТ:
$currentPrompt

ЗАПРОС ПОЛЬЗОВАТЕЛЯ:
$userRequest

Выдай новую версию промпта.
''';

    return _generateWithRetry([
      Content.text(systemInstruction),
      Content.text(userMessage),
    ]);
  }

  /// Чат с AI для обсуждения промпта (многоходовый диалог)
  Future<String> chatAboutPrompt({
    required String currentPrompt,
    required List<ChatMessage> history,
    required String userMessage,
  }) async {
    final systemInstruction = '''
Ты — AI-помощник по настройке Instagram-бота. 
Ты общаешься с владельцем магазина на русском языке.

ТЕКУЩИЙ ПРОМПТ БОТА:
---
$currentPrompt
---

Помогай пользователю улучшать промпт:
- Предлагай правки
- Объясняй что изменится
- Задавай уточняющие вопросы
- Предлагай альтернативы

ВАЖНО: Когда пользователь просит "сделай", "измени", "перепиши", "добавь" — 
ОБЯЗАТЕЛЬНО выдай НОВУЮ полную версию промпта после маркера [ПРОМПТ]

Формат ответа когда есть правки:
"<короткое описание что изменил>

[ПРОМПТ]
<новая полная версия промпта>"

Формат ответа когда просто общение:
"<обычный ответ без маркера>"

Отвечай КОРОТКО — максимум 3-4 предложения описания + сам промпт.
''';

    // Собираем историю для Gemini
    final contents = <Content>[Content.text(systemInstruction)];
    
    for (final msg in history) {
      contents.add(
        msg.isUser 
          ? Content.text('Пользователь: ${msg.text}')
          : Content.text('AI: ${msg.text}'),
      );
    }
    contents.add(Content.text('Пользователь: $userMessage'));

    return _generateWithRetry(contents);
  }

  /// Извлечь новый промпт из ответа AI (если он был)
  /// Возвращает null, если AI не предложил новый промпт
  String? extractPromptFromResponse(String aiResponse) {
    const marker = '[ПРОМПТ]';
    final index = aiResponse.indexOf(marker);
    if (index == -1) return null;
    
    final promptText = aiResponse.substring(index + marker.length).trim();
    
    // Защита: промпт должен быть минимум 50 символов
    if (promptText.length < 50) return null;
    
    return promptText;
  }

  /// Проверка что API-ключ работает
  Future<bool> testConnection() async {
    try {
      final response = await primaryModel.generateContent([
        Content.text('Ответь одним словом: "работает"'),
      ]);
      return response.text?.toLowerCase().contains('работает') ?? false;
    } catch (e) {
      if (kDebugMode) debugPrint('❌ Gemini тест не прошёл: $e');
      return false;
    }
  }
}

/// Модель сообщения для чата
class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final bool hasPromptUpdate;

  const ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.hasPromptUpdate = false,
  });
}
