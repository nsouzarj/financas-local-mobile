import 'package:flutter/material.dart';
import '../../../core/controllers/data_refresh_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/skin_controller.dart';
import '../data/category_service.dart';
import '../models/category_model.dart';
import 'category_form_dialog.dart';

class CategoriesScreen extends StatefulWidget {
  final bool isEmbedded;
  final ValueChanged<String>? onTabTypeChanged;

  const CategoriesScreen({
    super.key,
    this.isEmbedded = false,
    this.onTabTypeChanged,
  });

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final CategoryService _categoryService = CategoryService();

  List<CategoryModel> _categories = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) {
        setState(() {});
        widget.onTabTypeChanged?.call(
          _tabController.index == 0 ? 'expense' : 'income',
        );
      }
    });
    DataRefreshController.instance.addListener(_onDataChanged);
    _loadCategories();
  }

  @override
  void dispose() {
    DataRefreshController.instance.removeListener(_onDataChanged);
    _tabController.dispose();
    super.dispose();
  }

  void _onDataChanged() {
    if (mounted) _loadCategories();
  }

  Future<void> _loadCategories() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final categories = await _categoryService.getCategories();
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Erro ao carregar categorias.';
        _isLoading = false;
      });
    }
  }

  Future<void> _openCategoryForm([CategoryModel? category, String? forceType]) async {
    final currentTabType = forceType ?? (_tabController.index == 0 ? 'expense' : 'income');
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => CategoryFormDialog(
        category: category,
        initialType: currentTabType,
      ),
    );

    if (result == true) {
      _loadCategories();
    }
  }

  Future<void> _confirmDelete(CategoryModel category) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: Text('Excluir Categoria?', style: TextStyle(color: AppTheme.textPrimary)),
        content: Text(
          'Deseja remover a categoria "${category.name}"?',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancelar', style: TextStyle(color: AppTheme.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.expense),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final success = await _categoryService.deleteCategory(category.id);
      if (success) {
        _loadCategories();
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível excluir a categoria.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: SkinController.instance,
      builder: (context, _) {
        final expenseCategories = _categories.where((c) => c.isExpense || c.isBoth).toList();
        final incomeCategories = _categories.where((c) => c.isIncome || c.isBoth).toList();

        final content = _isLoading
            ? Center(child: CircularProgressIndicator(color: AppTheme.primary))
            : _error != null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(_error!, style: TextStyle(color: AppTheme.textSecondary)),
                        const SizedBox(height: 12),
                        ElevatedButton(onPressed: _loadCategories, child: const Text('Tentar novamente')),
                      ],
                    ),
                  )
                : Column(
                    children: [
                      // Barra de tipo e botão nova categoria se for embutido
                      Container(
                        color: AppTheme.surface,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: TabBar(
                                controller: _tabController,
                                indicatorColor: AppTheme.primary,
                                labelColor: AppTheme.primary,
                                unselectedLabelColor: AppTheme.textSecondary,
                                tabs: [
                                  Tab(
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.arrow_upward, size: 15, color: AppTheme.expense),
                                        const SizedBox(width: 4),
                                        Text('Despesas (${expenseCategories.length})'),
                                      ],
                                    ),
                                  ),
                                  Tab(
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.arrow_downward, size: 15, color: AppTheme.income),
                                        const SizedBox(width: 4),
                                        Text('Receitas (${incomeCategories.length})'),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (widget.isEmbedded) ...[
                              const SizedBox(width: 8),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _tabController.index == 0
                                      ? AppTheme.expense
                                      : AppTheme.income,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                icon: const Icon(Icons.add, size: 16),
                                label: Text(
                                  _tabController.index == 0 ? 'Nova Despesa' : 'Nova Receita',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                                onPressed: () => _openCategoryForm(
                                  null,
                                  _tabController.index == 0 ? 'expense' : 'income',
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Expanded(
                        child: TabBarView(
                          controller: _tabController,
                          children: [
                            _buildCategoryList(
                              expenseCategories,
                              'Nenhuma categoria de despesa cadastrada.',
                              isExpense: true,
                            ),
                            _buildCategoryList(
                              incomeCategories,
                              'Nenhuma categoria de receita cadastrada.',
                              isExpense: false,
                            ),
                          ],
                        ),
                      ),
                    ],
                  );

        if (widget.isEmbedded) {
          return content;
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(
              _tabController.index == 0
                  ? 'Categorias de Despesas'
                  : 'Categorias de Receitas',
            ),
            actions: [
              IconButton(
                icon: Icon(Icons.add, color: AppTheme.primary),
                tooltip: 'Nova Categoria',
                onPressed: () => _openCategoryForm(),
              ),
            ],
            bottom: TabBar(
              controller: _tabController,
              indicatorColor: AppTheme.primary,
              labelColor: AppTheme.primary,
              unselectedLabelColor: AppTheme.textSecondary,
              tabs: [
                Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.arrow_upward, size: 16, color: AppTheme.expense),
                      const SizedBox(width: 6),
                      Text('Despesas (${expenseCategories.length})'),
                    ],
                  ),
                ),
                Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.arrow_downward, size: 16, color: AppTheme.income),
                      const SizedBox(width: 6),
                      Text('Receitas (${incomeCategories.length})'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          body: _isLoading
              ? Center(child: CircularProgressIndicator(color: AppTheme.primary))
              : _error != null
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(_error!, style: TextStyle(color: AppTheme.textSecondary)),
                          const SizedBox(height: 12),
                          ElevatedButton(onPressed: _loadCategories, child: const Text('Tentar novamente')),
                        ],
                      ),
                    )
                  : TabBarView(
                      controller: _tabController,
                      children: [
                        _buildCategoryList(
                          expenseCategories,
                          'Nenhuma categoria de despesa cadastrada.',
                          isExpense: true,
                        ),
                        _buildCategoryList(
                          incomeCategories,
                          'Nenhuma categoria de receita cadastrada.',
                          isExpense: false,
                        ),
                      ],
                    ),
        );
      },
    );
  }

  Widget _buildCategoryList(
    List<CategoryModel> list,
    String emptyMessage, {
    required bool isExpense,
  }) {
    final sectionColor = isExpense ? AppTheme.expense : AppTheme.income;
    final targetType = isExpense ? 'expense' : 'income';

    if (list.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.category_outlined, size: 48, color: AppTheme.textMuted),
              const SizedBox(height: 12),
              Text(emptyMessage, style: TextStyle(color: AppTheme.textMuted)),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: sectionColor,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => _openCategoryForm(null, targetType),
                icon: const Icon(Icons.add),
                label: Text(isExpense ? 'Criar Categoria de Despesa' : 'Criar Categoria de Receita'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppTheme.primary,
      backgroundColor: AppTheme.surface,
      onRefresh: _loadCategories,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: list.length + 1,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: sectionColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: sectionColor.withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isExpense ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                        color: sectionColor,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        isExpense
                            ? 'LISTA DE CATEGORIAS DE DESPESA (SAÍDAS)'
                            : 'LISTA DE CATEGORIAS DE RECEITA (ENTRADAS)',
                        style: TextStyle(
                          color: sectionColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: sectionColor.withOpacity(0.6), width: 1.5),
                      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      backgroundColor: sectionColor.withOpacity(0.08),
                    ),
                    icon: Icon(Icons.add_circle, color: sectionColor, size: 20),
                    label: Text(
                      isExpense ? '+ Cadastrar Categoria de Despesa' : '+ Cadastrar Categoria de Receita',
                      style: TextStyle(
                        color: sectionColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    onPressed: () => _openCategoryForm(null, targetType),
                  ),
                ),
              ],
            );
          }

          final cat = list[index - 1];
          int colorInt;
          try {
            colorInt = int.parse(cat.color.replaceFirst('#', '0xFF'));
          } catch (_) {
            colorInt = 0xFF38BDF8;
          }
          final catColor = Color(colorInt);

          return Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _openCategoryForm(cat),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.border.withOpacity(0.5)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: catColor.withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: catColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            cat.name,
                            style: TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            cat.isBoth
                                ? 'RECEITA & DESPESA'
                                : (isExpense ? 'DESPESA' : 'RECEITA'),
                            style: TextStyle(
                              color: sectionColor,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.edit_outlined, color: AppTheme.textSecondary, size: 18),
                      tooltip: 'Editar Categoria',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () => _openCategoryForm(cat),
                    ),
                    const SizedBox(width: 8),
                    PopupMenuButton<String>(
                      icon: Icon(Icons.more_vert, color: AppTheme.textMuted, size: 20),
                      color: AppTheme.surfaceLight,
                      onSelected: (val) {
                        if (val == 'edit') _openCategoryForm(cat);
                        if (val == 'delete') _confirmDelete(cat);
                      },
                      itemBuilder: (ctx) => [
                        const PopupMenuItem(value: 'edit', child: Text('Editar')),
                        PopupMenuItem(value: 'delete', child: Text('Excluir', style: TextStyle(color: AppTheme.expense))),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

