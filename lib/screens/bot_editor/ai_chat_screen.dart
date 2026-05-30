import 'package:flutter/material.dart';
import '../../services/gemini_service.dart';

class AIChatScreen extends StatefulWidget {
  final String currentPrompt;

  const AIChatScreen({
    super.key,
    required this.currentPrompt,
  });

  @override
  State<AIChatScreen> createState() => _AIChatScreenState();
}

class _AIChatScreenState extends State<AIChatScreen> {
  final _gemini = GeminiService.instance;
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();

  final List<ChatMessage> _messages = [];
  bool _isTyping = false;
  String _currentPromptVersion = '';

  @override
  void initState() {
    super.initState();
    _currentPromptVersion = widget.currentPrompt;
    _addWelcomeMessage();
  }

  void _addWelcomeMessage() {
    setState(() {
      _messages.add(ChatMessage(
        text: '''👋 Привет! Я твой AI-помощник по настройке бота.

Я вижу текущий промпт. Как хочешь его улучшить? Например:
• "Сделай более дружелюбным"
• "Добавь упоминание скидок по пятницам"
• "Перепиши на более деловой тон"
• "Добавь правило про вежливое прощание"

Напиши что угодно — я помогу! 🚀''',
        isUser: false,
        timestamp: DateTime.now(),
      ));
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    _messageController.clear();

    setState(() {
      _messages.add(ChatMessage(
        text: text,
        isUser: true,
        timestamp: DateTime.now(),
      ));
      _isTyping = true;
    });
    _scrollToBottom();

    try {
      final response = await _gemini.chatAboutPrompt(
        currentPrompt: _currentPromptVersion,
        history: _messages.sublist(0, _messages.length - 1),
        userMessage: text,
      );

      // Проверяем, предложил ли AI новый промпт
      final newPrompt = _gemini.extractPromptFromResponse(response);
      if (newPrompt != null) {
        _currentPromptVersion = newPrompt;
      }

      // Разбираем ответ: всё до [ПРОМПТ] — это текст для чата
      String chatText = response;
      final markerIndex = response.indexOf('[ПРОМПТ]');
      if (markerIndex != -1) {
        chatText = response.substring(0, markerIndex).trim();
      }

      setState(() {
        _messages.add(ChatMessage(
          text: chatText.isEmpty ? 'Готово! ✅' : chatText,
          isUser: false,
          timestamp: DateTime.now(),
          hasPromptUpdate: newPrompt != null,
        ));
        _isTyping = false;
      });
      _scrollToBottom();
    } catch (e) {
      setState(() {
        _messages.add(ChatMessage(
          text: '❌ Ошибка: $e\n\nПопробуй ещё раз.',
          isUser: false,
          timestamp: DateTime.now(),
        ));
        _isTyping = false;
      });
    }
  }

  void _applyAndReturn() {
    Navigator.of(context).pop(_currentPromptVersion);
  }

  bool get _hasPromptChanges => _currentPromptVersion != widget.currentPrompt;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.auto_awesome, color: Color(0xFFEC4899)),
            SizedBox(width: 8),
            Text('AI-помощник'),
          ],
        ),
        actions: [
          if (_hasPromptChanges)
            Padding(
              padding: const EdgeInsets.all(8),
              child: ElevatedButton.icon(
                onPressed: _applyAndReturn,
                icon: const Icon(Icons.check, size: 18),
                label: const Text('Применить'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          if (_hasPromptChanges)
            Container(
              padding: const EdgeInsets.all(12),
              color: const Color(0xFFEC4899).withValues(alpha: 0.1),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, color: Color(0xFFEC4899), size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Есть новая версия промпта. Нажми "Применить"',
                      style: TextStyle(color: Color(0xFFEC4899)),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length + (_isTyping ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == _messages.length) {
                  return _buildTypingIndicator();
                }
                return _buildMessage(_messages[index]);
              },
            ),
          ),
          _buildInputBar(),
        ],
      ),
    );
  }

  Widget _buildMessage(ChatMessage message) {
    final isUser = message.isUser;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[
            const CircleAvatar(
              radius: 16,
              backgroundColor: Color(0xFFEC4899),
              child: Icon(Icons.auto_awesome, color: Colors.white, size: 16),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isUser
                    ? const Color(0xFF6366F1)
                    : const Color(0xFF252530),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message.text,
                    style: const TextStyle(fontSize: 14, height: 1.4),
                  ),
                  if (message.hasPromptUpdate) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_circle,
                              size: 12, color: Color(0xFF10B981)),
                          SizedBox(width: 4),
                          Text(
                            'Новая версия промпта готова',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF10B981),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 16,
            backgroundColor: Color(0xFFEC4899),
            child: Icon(Icons.auto_awesome, color: Colors.white, size: 16),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF252530),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation(Color(0xFFEC4899)),
                  ),
                ),
                SizedBox(width: 8),
                Text('AI думает...', style: TextStyle(color: Colors.white54)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A21),
        border: Border(
          top: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              enabled: !_isTyping,
              maxLines: null,
              decoration: const InputDecoration(
                hintText: 'Опиши что изменить...',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _sendMessage(),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            onPressed: _isTyping ? null : _sendMessage,
            icon: const Icon(Icons.send),
          ),
        ],
      ),
    );
  }
}
