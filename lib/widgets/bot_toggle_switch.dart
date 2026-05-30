import 'package:flutter/material.dart';
import '../services/supabase_service.dart';

/// Переключатель вкл/выкл бота в AppBar
/// Меняет businesses.auto_reply_enabled в Supabase
/// Edge Function на сервере читает этот флаг и решает отвечать или нет
class BotToggleSwitch extends StatefulWidget {
  final VoidCallback? onChanged;
  
  const BotToggleSwitch({super.key, this.onChanged});

  @override
  State<BotToggleSwitch> createState() => _BotToggleSwitchState();
}

class _BotToggleSwitchState extends State<BotToggleSwitch> {
  final _supabase = SupabaseService.instance;
  bool _isEnabled = false;
  bool _isLoading = true;
  bool _isUpdating = false;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  Future<void> _loadStatus() async {
    try {
      final response = await _supabase.client
          .from('businesses')
          .select('auto_reply_enabled')
          .eq('id', SupabaseService.devBusinessId)
          .single();

      if (mounted) {
        setState(() {
          _isEnabled = (response['auto_reply_enabled'] as bool?) ?? false;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ Ошибка загрузки: $e')),
        );
      }
    }
  }

  Future<void> _toggleBot(bool value) async {
    setState(() => _isUpdating = true);
    try {
      await _supabase.client
          .from('businesses')
          .update({
            'auto_reply_enabled': value,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', SupabaseService.devBusinessId);

      if (mounted) {
        setState(() => _isEnabled = value);
        widget.onChanged?.call();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              value
                  ? '✅ Бот включён • работает 24/7 на сервере'
                  : '⏸ Бот выключен • сообщения сохраняются, ответы не идут',
            ),
            backgroundColor: value
                ? const Color(0xFF10B981)
                : const Color(0xFFF59E0B),
            duration: const Duration(seconds: 2),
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
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Маленький индикатор
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _isEnabled
                  ? const Color(0xFF10B981)
                  : Colors.grey,
              boxShadow: _isEnabled
                  ? [
                      BoxShadow(
                        color: const Color(0xFF10B981).withValues(alpha: 0.6),
                        blurRadius: 6,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _isEnabled ? 'ON' : 'OFF',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: _isEnabled
                  ? const Color(0xFF10B981)
                  : Colors.grey,
            ),
          ),
          const SizedBox(width: 4),
          _isUpdating
              ? const SizedBox(
                  width: 40,
                  height: 24,
                  child: Center(
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              : Transform.scale(
                  scale: 0.85,
                  child: Switch(
                    value: _isEnabled,
                    onChanged: _toggleBot,
                    activeColor: const Color(0xFF10B981),
                  ),
                ),
        ],
      ),
    );
  }
}
