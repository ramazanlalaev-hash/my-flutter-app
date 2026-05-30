import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';
import '../../services/dialogues_service.dart';

class DialogScreen extends StatefulWidget {
  final String conversationId;
  final String clientName;
  final String? clientPicture;
  final bool isBotPaused;

  const DialogScreen({
    super.key,
    required this.conversationId,
    required this.clientName,
    this.clientPicture,
    this.isBotPaused = false,
  });

  @override
  State<DialogScreen> createState() => _DialogScreenState();
}

class _DialogScreenState extends State<DialogScreen> {
  bool _isLoading = true;
  bool _isBotPaused = false;
  List<Map<String, dynamic>> _messages = [];
  RealtimeChannel? _channel;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _isBotPaused = widget.isBotPaused;
    _loadMessages();
    _subscribeToRealtime();
  }

  @override
  void dispose() {
    _channel?.unsubscribe();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadMessages() async {
    setState(() => _isLoading = true);
    final messages = await DialoguesService.getMessages(widget.conversationId);
    if (mounted) {
      setState(() {
        _messages = messages;
        _isLoading = false;
      });
      _scrollToBottom();
    }
  }

  void _subscribeToRealtime() {
    _channel = DialoguesService.subscribeToMessages(
      conversationId: widget.conversationId,
      onNewMessage: (newMsg) {
        if (mounted) {
          setState(() => _messages.add(newMsg));
          _scrollToBottom();
        }
      },
    );
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _toggleBotPause() async {
    final newPaused = !_isBotPaused;
    setState(() => _isBotPaused = newPaused);
    await DialoguesService.toggleBotPause(widget.conversationId, newPaused);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(newPaused
              ? '⏸ Бот приостановлен в этом диалоге'
              : '▶️ Бот снова отвечает'),
          backgroundColor: newPaused ? Colors.orange : Colors.green,
        ),
      );
    }
  }

  String _formatMessageTime(String? timestamp) {
    if (timestamp == null) return '';
    try {
      return DateFormat('HH:mm').format(DateTime.parse(timestamp).toLocal());
    } catch (e) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [Color(0xFF833AB4), Color(0xFFE1306C)],
                ),
              ),
              child: ClipOval(
                child: widget.clientPicture != null
                    ? CachedNetworkImage(
                        imageUrl: widget.clientPicture!,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => _avatarFallback(),
                      )
                    : _avatarFallback(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.clientName,
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    _isBotPaused ? '⏸ Бот на паузе' : '🤖 Бот активен',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: _isBotPaused ? Colors.orange : Colors.green,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(
              _isBotPaused ? Icons.play_arrow : Icons.pause,
              color: _isBotPaused ? Colors.green : Colors.orange,
            ),
            onPressed: _toggleBotPause,
            tooltip: _isBotPaused ? 'Возобновить бота' : 'Приостановить бота',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _messages.isEmpty
              ? Center(
                  child: Text(
                    'Сообщений пока нет',
                    style: GoogleFonts.inter(color: Colors.grey),
                  ),
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final msg = _messages[index];
                    return _buildMessageBubble(msg, isDark, index);
                  },
                ),
    );
  }

  Widget _avatarFallback() {
    return Center(
      child: Text(
        widget.clientName.isNotEmpty ? widget.clientName[0].toUpperCase() : '?',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildMessageBubble(Map<String, dynamic> msg, bool isDark, int index) {
    final role = msg['role'] as String;
    final text = msg['text'] as String? ?? '';
    final time = _formatMessageTime(msg['sent_at'] as String?);
    final isBot = role == 'assistant';
    final isUser = role == 'user';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: isBot ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (isUser) ...[
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment: isBot ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                if (isBot)
                  Padding(
                    padding: const EdgeInsets.only(right: 4, bottom: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.purple.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '🤖 Бот',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Colors.purple,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.75,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: isBot
                        ? const Color(0xFF1877F2)
                        : (isDark ? const Color(0xFF374151) : const Color(0xFFF3F4F6)),
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(16),
                      topRight: const Radius.circular(16),
                      bottomLeft: Radius.circular(isBot ? 16 : 4),
                      bottomRight: Radius.circular(isBot ? 4 : 16),
                    ),
                  ),
                  child: Text(
                    text,
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      color: isBot
                          ? Colors.white
                          : (isDark ? Colors.white : Colors.black87),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 4, right: 4),
                  child: Text(
                    time,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: isDark ? Colors.white38 : Colors.black38,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(delay: (index * 30).ms).slideY(begin: 0.2);
  }
}
