import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';
import '../../services/device_service.dart';
import '../../services/dialogues_service.dart';
import 'dialog_screen.dart';

class DialoguesScreen extends StatefulWidget {
  const DialoguesScreen({super.key});

  @override
  State<DialoguesScreen> createState() => _DialoguesScreenState();
}

class _DialoguesScreenState extends State<DialoguesScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _dialogues = [];
  RealtimeChannel? _channel;
  String? _userId;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  @override
  void dispose() {
    _channel?.unsubscribe();
    super.dispose();
  }

  Future<void> _initialize() async {
    final deviceId = await DeviceService.getDeviceId();
    final supabase = Supabase.instance.client;

    final user = await supabase
        .from('users')
        .select('id')
        .eq('device_id', deviceId)
        .maybeSingle();

    if (user == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    _userId = user['id'];
    await _loadDialogues();
    _subscribeToRealtime();
  }

  Future<void> _loadDialogues() async {
    if (_userId == null) return;

    setState(() => _isLoading = true);
    final dialogues = await DialoguesService.getDialoguesForUser(_userId!);

    if (mounted) {
      setState(() {
        _dialogues = dialogues;
        _isLoading = false;
      });
    }
  }

  Future<void> _subscribeToRealtime() async {
    if (_userId == null) return;

    final supabase = Supabase.instance.client;
    final businesses = await supabase
        .from('businesses')
        .select('id')
        .eq('user_id', _userId!);

    final businessIds = (businesses as List).map((b) => b['id'] as String).toList();

    _channel = DialoguesService.subscribeToConversations(
      businessIds: businessIds,
      onUpdate: () => _loadDialogues(),
    );
  }

  String _formatTime(String? timestamp) {
    if (timestamp == null) return '';
    try {
      final dt = DateTime.parse(timestamp).toLocal();
      final now = DateTime.now();
      final diff = now.difference(dt);

      if (diff.inMinutes < 1) return 'только что';
      if (diff.inMinutes < 60) return '${diff.inMinutes} мин';
      if (diff.inHours < 24) return '${diff.inHours} ч';
      if (diff.inDays < 7) return '${diff.inDays} д';
      return DateFormat('dd.MM').format(dt);
    } catch (e) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Диалоги',
          style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 24),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadDialogues,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _dialogues.isEmpty
              ? _buildEmpty(isDark)
              : RefreshIndicator(
                  onRefresh: _loadDialogues,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: _dialogues.length,
                    separatorBuilder: (_, __) => Divider(
                      height: 1,
                      color: isDark ? Colors.white12 : Colors.black12,
                      indent: 80,
                    ),
                    itemBuilder: (context, index) {
                      final dialog = _dialogues[index];
                      return _buildDialogTile(dialog, isDark, index);
                    },
                  ),
                ),
    );
  }

  Widget _buildEmpty(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.chat_bubble_outline,
              size: 80, color: isDark ? Colors.white24 : Colors.black26),
          const SizedBox(height: 16),
          Text(
            'Пока нет диалогов',
            style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            'Когда клиенты напишут в Instagram —\nдиалоги появятся здесь',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: isDark ? Colors.white60 : Colors.black54,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildDialogTile(Map<String, dynamic> dialog, bool isDark, int index) {
    final username = dialog['ig_user_name'] as String? ?? 'Клиент';
    final pictureUrl = dialog['ig_user_profile_pic'] as String?;
    final lastMessage = dialog['last_message_text'] as String? ?? '...';
    final time = _formatTime(dialog['last_message_at'] as String?);
    final unreadCount = dialog['unread_count'] as int? ?? 0;
    final isBotPaused = dialog['is_bot_paused'] == true;
    final businessUsername = dialog['business_username'] as String?;
    final igUserId = dialog['ig_user_id'] as String;
    final displayName = username.isNotEmpty ? username : 'IG_${igUserId.substring(0, 8)}';

    return InkWell(
      onTap: () async {
        // Отметить прочитанным
        await DialoguesService.markAsRead(dialog['id']);
        if (!mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => DialogScreen(
              conversationId: dialog['id'],
              clientName: displayName,
              clientPicture: pictureUrl,
              isBotPaused: isBotPaused,
            ),
          ),
        );
        _loadDialogues();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            // Аватарка
            Stack(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [Color(0xFF833AB4), Color(0xFFE1306C)],
                    ),
                  ),
                  child: ClipOval(
                    child: pictureUrl != null
                        ? CachedNetworkImage(
                            imageUrl: pictureUrl,
                            fit: BoxFit.cover,
                            errorWidget: (_, __, ___) => _buildAvatarFallback(displayName),
                          )
                        : _buildAvatarFallback(displayName),
                  ),
                ),
                // Бейджик паузы бота
                if (isBotPaused)
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: Colors.orange,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isDark ? const Color(0xFF1F2937) : Colors.white,
                          width: 2,
                        ),
                      ),
                      child: const Icon(Icons.pause, size: 10, color: Colors.white),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),

            // Текст
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          displayName,
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        time,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: unreadCount > 0
                              ? Colors.blue
                              : (isDark ? Colors.white54 : Colors.black54),
                          fontWeight: unreadCount > 0 ? FontWeight.w600 : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (businessUsername != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.purple.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '@$businessUsername',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Colors.purple,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          lastMessage,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            color: isDark ? Colors.white70 : Colors.black54,
                            fontWeight: unreadCount > 0
                                ? FontWeight.w500
                                : FontWeight.normal,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (unreadCount > 0) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.blue,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$unreadCount',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(delay: (index * 50).ms).slideX(begin: 0.1);
  }

  Widget _buildAvatarFallback(String name) {
    return Center(
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : '?',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 24,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
