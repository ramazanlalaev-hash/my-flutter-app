import 'package:url_launcher/url_launcher.dart';
import 'package:logger/logger.dart';
import 'device_service.dart';

class OAuthService {
  static final _logger = Logger();
  
  static const String _fbAppId = '981350267950957';
  
  static const String _redirectUri = 
    'https://kqbsmrneqsuiokxpogvg.supabase.co/functions/v1/instagram-oauth-callback';
  
  static const List<String> _scopes = [
    'instagram_basic',
    'instagram_manage_messages',
    'pages_show_list',
    'pages_messaging',
    'pages_read_engagement',
    'business_management',
  ];

  /// Построить OAuth URL для Facebook
  static Future<String> buildOAuthUrl() async {
    final deviceId = await DeviceService.getDeviceId();
    
    final params = {
      'client_id': _fbAppId,
      'redirect_uri': _redirectUri,
      'scope': _scopes.join(','),
      'state': deviceId,
      'response_type': 'code',
    };
    
    final query = params.entries
        .map((e) => '${e.key}=${Uri.encodeComponent(e.value)}')
        .join('&');
    
    final url = 'https://www.facebook.com/v21.0/dialog/oauth?$query';
    _logger.i('Built OAuth URL for device: $deviceId');
    return url;
  }

  /// Открыть OAuth flow во внешнем браузере
  static Future<bool> startOAuthFlow() async {
    try {
      final url = await buildOAuthUrl();
      _logger.i('Opening OAuth URL...');
      
      final uri = Uri.parse(url);
      final canLaunch = await canLaunchUrl(uri);
      
      if (!canLaunch) {
        _logger.e('Cannot launch URL: $url');
        return false;
      }
      
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      
      _logger.i(launched ? '✅ OAuth opened' : '❌ Failed to open OAuth');
      return launched;
    } catch (e) {
      _logger.e('OAuth error: $e');
      return false;
    }
  }
}
