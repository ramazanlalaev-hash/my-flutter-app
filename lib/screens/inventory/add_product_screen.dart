import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/supabase_service.dart';

class AddProductScreen extends StatefulWidget {
  final String businessId;
  
  const AddProductScreen({
    super.key,
    required this.businessId,
  });

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final _formKey = GlobalKey<FormState>();
  final _supabase = SupabaseService.instance;

  // Контроллеры для полей
  final _numberController = TextEditingController();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _categoryController = TextEditingController();
  final _tagsController = TextEditingController();
  final _stockController = TextEditingController(text: '-1');

  bool _isLoading = false;
  bool _isInitialLoading = true;

  @override
  void initState() {
    super.initState();
    _loadNextNumber();
  }

  /// Автоматически подставляем следующий номер товара
  Future<void> _loadNextNumber() async {
    try {
      final nextNumber = await _supabase.getNextProductNumber(widget.businessId);
      if (mounted) {
        setState(() {
          _numberController.text = nextNumber;
          _isInitialLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _numberController.text = '1';
          _isInitialLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _numberController.dispose();
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _categoryController.dispose();
    _tagsController.dispose();
    _stockController.dispose();
    super.dispose();
  }

  Future<void> _saveProduct() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      // Парсим цену (вводится в тенге, храним в тийинах)
      final priceKzt = int.tryParse(_priceController.text.trim()) ?? 0;
      final priceTiyin = priceKzt * 100;

      // Парсим остаток
      final stockQty = int.tryParse(_stockController.text.trim()) ?? -1;

      // Парсим теги (через запятую)
      final tags = _tagsController.text.trim().isEmpty
          ? <String>[]
          : _tagsController.text
              .split(',')
              .map((t) => t.trim())
              .where((t) => t.isNotEmpty)
              .toList();

      await _supabase.createProduct(
        businessId: widget.businessId,
        productNumber: _numberController.text.trim(),
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim(),
        priceTiyin: priceTiyin,
        stockQty: stockQty,
        category: _categoryController.text.trim().isEmpty 
            ? null 
            : _categoryController.text.trim(),
        tags: tags,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Товар сохранён'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
        Navigator.of(context).pop(true); // возвращаем true = обновить список
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Ошибка: $e'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Новый товар'),
        actions: [
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            TextButton(
              onPressed: _saveProduct,
              child: const Text(
                'Сохранить',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
      body: _isInitialLoading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _buildSectionTitle('Основная информация'),
                  const SizedBox(height: 12),
                  
                  // Номер товара
                  TextFormField(
                    controller: _numberController,
                    decoration: const InputDecoration(
                      labelText: 'Номер товара *',
                      hintText: 'Например: 1, A-12, LAPTOP-001',
                      prefixIcon: Icon(Icons.tag),
                    ),
                    validator: (v) => v?.trim().isEmpty ?? true 
                        ? 'Введите номер товара' 
                        : null,
                  ),
                  const SizedBox(height: 12),
                  
                  // Название
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Название *',
                      hintText: 'Например: Парфюм LR Elegance',
                      prefixIcon: Icon(Icons.label),
                    ),
                    validator: (v) => v?.trim().isEmpty ?? true 
                        ? 'Введите название' 
                        : null,
                  ),
                  const SizedBox(height: 12),
                  
                  // Описание
                  TextFormField(
                    controller: _descriptionController,
                    decoration: const InputDecoration(
                      labelText: 'Описание',
                      hintText: 'Подробности о товаре...',
                      prefixIcon: Icon(Icons.description),
                    ),
                    maxLines: 4,
                    minLines: 2,
                  ),
                  
                  const SizedBox(height: 24),
                  _buildSectionTitle('Цена и остаток'),
                  const SizedBox(height: 12),
                  
                  // Цена
                  TextFormField(
                    controller: _priceController,
                    decoration: const InputDecoration(
                      labelText: 'Цена (тенге) *',
                      hintText: '280000',
                      prefixIcon: Icon(Icons.attach_money),
                      suffixText: '₸',
                    ),
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: (v) {
                      if (v?.trim().isEmpty ?? true) return 'Введите цену';
                      if (int.tryParse(v!) == null) return 'Неверный формат';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  
                  // Остаток
                  TextFormField(
                    controller: _stockController,
                    decoration: const InputDecoration(
                      labelText: 'Остаток',
                      hintText: '-1 = под заказ, 0 = нет, 5 = 5 шт',
                      prefixIcon: Icon(Icons.inventory_2),
                    ),
                    keyboardType: const TextInputType.numberWithOptions(signed: true),
                  ),
                  
                  const SizedBox(height: 24),
                  _buildSectionTitle('Категоризация'),
                  const SizedBox(height: 12),
                  
                  // Категория
                  TextFormField(
                    controller: _categoryController,
                    decoration: const InputDecoration(
                      labelText: 'Категория',
                      hintText: 'Парфюмерия, Косметика...',
                      prefixIcon: Icon(Icons.category),
                    ),
                  ),
                  const SizedBox(height: 12),
                  
                  // Теги
                  TextFormField(
                    controller: _tagsController,
                    decoration: const InputDecoration(
                      labelText: 'Теги (через запятую)',
                      hintText: 'женский, цветочный, стойкий',
                      prefixIcon: Icon(Icons.tag_faces),
                    ),
                  ),
                  
                  const SizedBox(height: 32),
                  
                  // Кнопка сохранить (большая)
                  ElevatedButton.icon(
                    onPressed: _isLoading ? null : _saveProduct,
                    icon: const Icon(Icons.save),
                    label: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        _isLoading ? 'Сохранение...' : 'Сохранить товар',
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title.toUpperCase(),
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
        color: Colors.white.withValues(alpha: 0.5),
      ),
    );
  }
}
