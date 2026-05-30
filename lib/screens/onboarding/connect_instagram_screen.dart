import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../services/oauth_service.dart';
import '../../services/device_service.dart';
import '../home/home_screen.dart';

class ConnectInstagramScreen extends StatefulWidget {
  const ConnectInstagramScreen({super.key});

  @override
  State<ConnectInstagramScreen> createState() => _ConnectInstagramScreenState();
}

class _ConnectInstagramScreenState extends State<ConnectInstagramScreen> 
    with WidgetsBindingObserver {
  bool _isLoading = false;
  bool _isCheckingConnection = true;
  List<Map<String, dynamic>> _connectedAccounts = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadConnectedAccounts();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Когда юзер возвращается из браузера — обновляем список
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadConnectedAccounts();
    }
  }

  Future<void> _loadConnectedAccounts() async {
    if (mounted) setState(() => _isCheckingConnection = true);
    
    try {
      final deviceId = await DeviceService.getDeviceId();
      final supabase = Supabase.instance.client;
      
      final users = await supabase
          .from('users')
          .select('id')
          .eq('device_id', deviceId)
          .maybeSingle();
      
      if (users != null) {
        final businesses = await supabase
            .from('businesses')
            .select('id, instagram_username, profile_picture_url, is_active, auto_reply_enabled, oauth_completed_at')
            .eq('user_id', users['id'])
            .order('oauth_completed_at', ascending: false);
        
        if (mounted) {
          setState(() {
            _connectedAccounts = List<Map<String, dynamic>>.from(businesses);
          });
        }
      }
    } catch (e) {
      debugPrint('❌ Load accounts error: $e');
    } finally {
      if (mounted) {
        setState(() => _isCheckingConnection = false);
      }
    }
  }

  Future<void> _connectInstagram() async {
    setState(() => _isLoading = true);
    
    try {
      final success = await OAuthService.startOAuthFlow();
      
      if (!success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Не удалось открыть Facebook. Проверьте интернет.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _continueToApp() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 40),
              
              _buildHeroIcon(),
              
              const SizedBox(height: 32),
              
              Text(
                _connectedAccounts.isEmpty 
                    ? 'Подключите Instagram'
                    : 'Ваши аккаунты',
                style: GoogleFonts.inter(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.3),
              
              const SizedBox(height: 12),
              
              Text(
                _connectedAccounts.isEmpty
                    ? 'Подключите Business аккаунт чтобы\nAI бот начал отвечать клиентам'
                    : 'Подключено ${_connectedAccounts.length} аккаунт(ов)',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  color: isDark ? Colors.white70 : const Color(0xFF6B7280),
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ).animate().fadeIn(delay: 400.ms),
              
              const SizedBox(height: 40),
              
              if (_isCheckingConnection)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_connectedAccounts.isNotEmpty)
                ..._connectedAccounts.asMap().entries.map((entry) {
                  return _buildAccountCard(entry.value, isDark)
                      .animate()
                      .fadeIn(delay: (500 + entry.key * 100).ms)
                      .slideY(begin: 0.2);
                }),
              
              if (_connectedAccounts.isNotEmpty)
                const SizedBox(height: 24),
              
              _buildConnectButton(),
              
              if (_connectedAccounts.isNotEmpty) ...[
                const SizedBox(height: 12),
                _buildContinueButton(),
              ],
              
              const SizedBox(height: 32),
              
              if (_connectedAccounts.isEmpty) _buildRequirements(isDark),
              
              const SizedBox(height: 24),
              
              if (_connectedAccounts.isNotEmpty)
                Center(
                  child: TextButton.icon(
                    onPressed: _loadConnectedAccounts,
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Обновить'),
                  ),
                ),
              
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroIcon() {
    return Container(
      width: 120,
      height: 120,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF833AB4), Color(0xFFE1306C), Color(0xFFFFC837)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFE1306C).withOpacity(0.3),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: const Icon(
        Icons.camera_alt_outlined,
        color: Colors.white,
        size: 60,
      ),
    ).animate().scale(delay: 100.ms, duration: 500.ms, curve: Curves.easeOutBack);
  }

  Widget _buildAccountCard(Map<String, dynamic> account, bool isDark) {
    final username = account['instagram_username'] ?? 'Unknown';
    final pictureUrl = account['profile_picture_url'] as String?;
    final autoReplyEnabled = account['auto_reply_enabled'] == true;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1F2937) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF374151) : const Color(0xFFE5E7EB),
        ),
      ),
      child: Row(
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
                      errorWidget: (_, __, ___) => Center(
                        child: Text(
                          username.isNotEmpty ? username[0].toUpperCase() : '?',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    )
                  : Center(
                      child: Text(
                        username.isNotEmpty ? username[0].toUpperCase() : '?',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '@$username',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: autoReplyEnabled ? Colors.green : Colors.grey,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      autoReplyEnabled ? 'Бот включён' : 'Бот выключен',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: isDark ? Colors.white70 : const Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          
          Icon(
            Icons.check_circle, 
            color: Colors.green.shade400,
          ),
        ],
      ),
    );
  }

  Widget _buildConnectButton() {
    return SizedBox(
      height: 56,
      child: ElevatedButton.icon(
        onPressed: _isLoading ? null : _connectInstagram,
        icon: _isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
              )
            : const Icon(Icons.facebook, size: 24),
        label: Text(
          _isLoading
              ? 'Открываем Facebook...'
              : _connectedAccounts.isEmpty
                  ? 'Войти через Facebook'
                  : 'Добавить ещё аккаунт',
          style: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF1877F2),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          elevation: 0,
        ),
      ),
    ).animate().fadeIn(delay: 600.ms).slideY(begin: 0.3);
  }

  Widget _buildContinueButton() {
    return SizedBox(
      height: 56,
      child: OutlinedButton.icon(
        onPressed: _continueToApp,
        icon: const Icon(Icons.arrow_forward),
        label: Text(
          'Продолжить в приложение',
          style: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    ).animate().fadeIn(delay: 700.ms);
  }

  Widget _buildRequirements(bool isDark) {
    final requirements = [
      'Instagram Business аккаунт',
      'Связан с Facebook Page',
      'Минимум 1 follower',
    ];
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1F2937) : const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Что нужно для подключения:',
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          ...requirements.map((req) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                const Icon(Icons.check_circle, color: Color(0xFF10B981), size: 20),
                const SizedBox(width: 12),
                Text(
                  req,
                  style: GoogleFonts.inter(fontSize: 14),
                ),
              ],
            ),
          )),
        ],
      ),
    ).animate().fadeIn(delay: 800.ms);
  }
}
