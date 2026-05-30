import 'package:supabase_flutter/supabase_flutter.dart';

/// Singleton для работы с Supabase
class SupabaseService {
  SupabaseService._();
  static final SupabaseService instance = SupabaseService._();

  /// Клиент Supabase
  SupabaseClient get client => Supabase.instance.client;

  /// Текущий пользователь
  User? get currentUser => client.auth.currentUser;
  bool get isAuthenticated => currentUser != null;

  /// DEV-режим — фиксированный business_id для разработки
  /// (Пока без авторизации используем тестовый бизнес)
 static const String devBusinessId = '00000000-0000-0000-0000-000000000002';


  // ========================================
  // 📘 BUSINESSES
  // ========================================

  /// Получить бизнес по ID
  Future<Map<String, dynamic>?> getBusiness(String businessId) async {
    final response = await client
        .from('businesses')
        .select()
        .eq('id', businessId)
        .maybeSingle();
    return response;
  }

  /// Получить тестовый бизнес (для dev)
  Future<Map<String, dynamic>?> getDevBusiness() async {
    return getBusiness(devBusinessId);
  }

  // ========================================
  // 📦 PRODUCTS
  // ========================================

  /// Все товары бизнеса (отсортированы по номеру)
  Future<List<Map<String, dynamic>>> getProducts(String businessId) async {
    final response = await client
        .from('products')
        .select()
        .eq('business_id', businessId)
        .eq('is_active', true)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  /// Создать товар
  Future<Map<String, dynamic>> createProduct({
    required String businessId,
    required String productNumber,
    required String name,
    String? description,
    int priceTiyin = 0,
    int stockQty = -1,
    String? category,
    List<String> tags = const [],
    List<String> photoUrls = const [],
  }) async {
    final response = await client
        .from('products')
        .insert({
          'business_id': businessId,
          'product_number': productNumber,
          'name': name,
          'description': description,
          'price_tiyin': priceTiyin,
          'stock_qty': stockQty,
          'category': category,
          'tags': tags,
          'photo_urls': photoUrls,
        })
        .select()
        .single();
    return response;
  }

  /// Обновить товар
  Future<Map<String, dynamic>> updateProduct(
    String productId,
    Map<String, dynamic> data,
  ) async {
    final response = await client
        .from('products')
        .update(data)
        .eq('id', productId)
        .select()
        .single();
    return response;
  }

  /// Удалить товар (soft delete — is_active = false)
  Future<void> deleteProduct(String productId) async {
    await client
        .from('products')
        .update({'is_active': false})
        .eq('id', productId);
  }

  /// Полностью удалить товар (hard delete)
  Future<void> hardDeleteProduct(String productId) async {
    await client.from('products').delete().eq('id', productId);
  }

  /// Получить следующий номер товара для бизнеса
  Future<String> getNextProductNumber(String businessId) async {
    final response = await client
        .from('products')
        .select('product_number')
        .eq('business_id', businessId)
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    
    if (response == null) return '1';
    
    // Попробуем парсить последний номер как число
    final lastNumber = response['product_number'] as String;
    final parsed = int.tryParse(lastNumber);
    if (parsed != null) {
      return (parsed + 1).toString();
    }
    // Если номер не число (типа "A-12"), просто показываем +1
    return '${lastNumber}_new';
  }

  // ========================================
  // 🧪 Тесты
  // ========================================

  Future<bool> testConnection() async {
    try {
      await client.from('businesses').select('count').limit(1);
      return true;
    } catch (e) {
      return false;
    }
  }
}
