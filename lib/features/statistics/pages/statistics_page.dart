// lib/features/statistics/pages/statistics_page.dart
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../../../models/budget_model.dart';
import '../../../models/category_model.dart';
import '../../../services/api_service.dart';
import '../../../models/statistics_model.dart';
import '../widgets/budget_manager_card.dart';

class StatisticsPage extends StatefulWidget {
  const StatisticsPage({super.key});

  @override
  State<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends State<StatisticsPage>
    with SingleTickerProviderStateMixin {
  final ApiService _apiService = ApiService();

  StatisticsModel? statistics;
  List<BudgetCheckModel> budgetChecks = [];
  List<BudgetModel> budgets = [];
  List<CategoryModel> categories = [];
  bool isLoading = true;
  bool isBudgetSaving = false;
  String selectedPeriod = 'month';
  int selectedTab = 0;

  late TabController _tabController;

  final List<Color> chartColors = [
    const Color(0xFF2962FF),
    const Color(0xFF00BFA5),
    const Color(0xFFFF6B6B),
    const Color(0xFFFF9800),
    const Color(0xFF6C63FF),
    const Color(0xFFE91E63),
    const Color(0xFF9C27B0),
    const Color(0xFF4CAF50),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      setState(() => selectedTab = _tabController.index);
    });
    _loadStatistics();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadStatistics() async {
    setState(() => isLoading = true);
    try {
      final results = await Future.wait([
        _apiService.getStatistics(period: selectedPeriod),
        _apiService.checkBudgets(),
        _apiService.getBudgets(),
        _apiService.getCategories(),
      ]);
      final data = results[0] as StatisticsModel?;
      final budgets = results[1] as List<BudgetCheckModel>;
      final budgetItems = results[2] as List<BudgetModel>;
      final categoryItems = results[3] as List<CategoryModel>;
      if (mounted) {
        setState(() {
          statistics = data;
          budgetChecks = budgets;
          this.budgets = budgetItems;
          categories = categoryItems;
          isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  String _formatCurrency(double amount) {
    final formatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    return formatter.format(amount);
  }

  String _formatCompact(double value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}jt';
    } else if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(0)}rb';
    }
    return value.toStringAsFixed(0);
  }

  Color _panelColor(BuildContext context) => Theme.of(context).cardColor;

  Color _titleColor(BuildContext context) =>
      Theme.of(context).colorScheme.onSurface;

  Color _mutedColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFFAAB4CC)
      : const Color(0xFF757575);

  Color _softSurfaceColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF121A2B)
      : const Color(0xFFF8F9FE);

  List<BoxShadow> _panelShadow(BuildContext context) => [
    BoxShadow(
      color: Colors.black.withOpacity(
        Theme.of(context).brightness == Brightness.dark ? 0.22 : 0.05,
      ),
      blurRadius: 10,
      offset: const Offset(0, 4),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        title: Text(
          'Statistik',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 22,
            color: _titleColor(context),
          ),
        ),
        centerTitle: true,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: isLoading ? null : () => _showBudgetForm(),
        backgroundColor: const Color(0xFF2962FF),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_chart),
        label: const Text('Budget'),
      ),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF2962FF)),
            )
          : RefreshIndicator(
              onRefresh: _loadStatistics,
              color: const Color(0xFF2962FF),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildPeriodSelector(),
                    const SizedBox(height: 20),
                    _buildSummaryCards(),
                    const SizedBox(height: 24),
                    _buildTabBar(),
                    const SizedBox(height: 20),
                    _buildPieChart(),
                    const SizedBox(height: 24),
                    _buildCategoryList(),
                    const SizedBox(height: 24),
                    _buildBudgetHealth(),
                    const SizedBox(height: 24),
                    _buildBudgetManager(),
                    const SizedBox(height: 24),
                    _buildMonthlyTrendChart(),
                    const SizedBox(height: 24),
                    _buildMonthlyTrendList(),
                    // ✅ TAMBAHKAN JARAK AGAR TIDAK TERTUTUP BOTTOM NAVIGATION
                    const SizedBox(height: 80),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildPeriodSelector() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _panelColor(context),
        borderRadius: BorderRadius.circular(30),
        boxShadow: _panelShadow(context),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _periodButton('Mingguan', 'week'),
          _periodButton('Bulanan', 'month'),
          _periodButton('Tahunan', 'year'),
        ],
      ),
    );
  }

  Widget _periodButton(String label, String period) {
    final isSelected = selectedPeriod == period;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() => selectedPeriod = period);
          _loadStatistics();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF2962FF) : Colors.transparent,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isSelected ? Colors.white : _mutedColor(context),
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCards() {
    return Row(
      children: [
        Expanded(
          child: _summaryCard(
            'Pemasukan',
            _formatCurrency(statistics?.totalIncome ?? 0),
            Icons.arrow_downward,
            Colors.green,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _summaryCard(
            'Pengeluaran',
            _formatCurrency(statistics?.totalExpense ?? 0),
            Icons.arrow_upward,
            Colors.red,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _summaryCard(
            'Saldo',
            _formatCurrency(statistics?.balance ?? 0),
            Icons.account_balance_wallet,
            const Color(0xFF2962FF),
          ),
        ),
      ],
    );
  }

  Widget _summaryCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _panelColor(context),
        borderRadius: BorderRadius.circular(16),
        boxShadow: _panelShadow(context),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(fontSize: 10, color: _mutedColor(context)),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: _titleColor(context),
            ),
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      decoration: BoxDecoration(
        color: _panelColor(context),
        borderRadius: BorderRadius.circular(16),
        boxShadow: _panelShadow(context),
      ),
      child: TabBar(
        controller: _tabController,
        dividerColor: Colors.transparent,
        indicator: BoxDecoration(
          color: const Color(0xFF2962FF),
          borderRadius: BorderRadius.circular(16),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        labelColor: Colors.white,
        unselectedLabelColor: _mutedColor(context),
        labelStyle: const TextStyle(fontWeight: FontWeight.w600),
        tabs: const [
          Tab(text: 'Pengeluaran'),
          Tab(text: 'Pemasukan'),
        ],
      ),
    );
  }

  Widget _buildPieChart() {
    final categories = _getFilteredCategories();

    if (categories.isEmpty) {
      return Container(
        height: 250,
        decoration: BoxDecoration(
          color: _panelColor(context),
          borderRadius: BorderRadius.circular(20),
          boxShadow: _panelShadow(context),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.pie_chart_outline,
                size: 48,
                color: _mutedColor(context),
              ),
              const SizedBox(height: 12),
              Text(
                'Belum ada data ${selectedTab == 0 ? 'pengeluaran' : 'pemasukan'}',
                style: TextStyle(color: _mutedColor(context)),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      height: 250,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _panelColor(context),
        borderRadius: BorderRadius.circular(20),
        boxShadow: _panelShadow(context),
      ),
      child: PieChart(
        PieChartData(
          sections: categories.asMap().entries.map((entry) {
            final index = entry.key;
            final category = entry.value;
            return PieChartSectionData(
              value: category.percentage,
              title: category.percentage >= 5
                  ? '${category.percentage.toStringAsFixed(1)}%'
                  : '',
              color: chartColors[index % chartColors.length],
              radius: 80,
              titleStyle: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            );
          }).toList(),
          centerSpaceRadius: 35,
          sectionsSpace: 2,
        ),
      ),
    );
  }

  List<CategoryStatistic> _getFilteredCategories() {
    if (statistics == null) return [];
    final type = selectedTab == 0 ? 'expense' : 'income';
    return statistics!.categories.where((c) => c.categoryType == type).toList();
  }

  Widget _buildCategoryList() {
    final categories = _getFilteredCategories();

    if (categories.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _panelColor(context),
        borderRadius: BorderRadius.circular(20),
        boxShadow: _panelShadow(context),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            selectedTab == 0 ? 'Breakdown Pengeluaran' : 'Breakdown Pemasukan',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: _titleColor(context),
            ),
          ),
          const SizedBox(height: 16),
          ...categories.asMap().entries.map((entry) {
            final index = entry.key;
            final category = entry.value;
            return _buildCategoryItem(
              category.categoryName,
              category.amount,
              category.percentage,
              chartColors[index % chartColors.length],
            );
          }),
        ],
      ),
    );
  }

  Widget _buildCategoryItem(
    String name,
    double amount,
    double percentage,
    Color color,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: _titleColor(context),
                  ),
                ),
                const SizedBox(height: 4),
                LinearProgressIndicator(
                  value: percentage / 100,
                  backgroundColor: _softSurfaceColor(context),
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(3),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _formatCurrency(amount),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: _titleColor(context),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${percentage.toStringAsFixed(1)}%',
                style: TextStyle(fontSize: 11, color: _mutedColor(context)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBudgetHealth() {
    if (budgetChecks.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _panelColor(context),
        borderRadius: BorderRadius.circular(20),
        boxShadow: _panelShadow(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Status Budget',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: _titleColor(context),
            ),
          ),
          const SizedBox(height: 16),
          ...budgetChecks.map((item) {
            final progress = item.budget <= 0
                ? 0.0
                : (item.used / item.budget).clamp(0.0, 1.0);
            final isOverBudget = item.remaining < 0;
            final accentColor = isOverBudget
                ? Colors.red
                : progress >= 0.8
                ? Colors.orange
                : Colors.green;

            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.categoryName.isNotEmpty
                              ? item.categoryName
                              : 'Kategori ${item.categoryId}',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: _titleColor(context),
                          ),
                        ),
                      ),
                      Text(
                        '${item.month}/${item.year}',
                        style: TextStyle(
                          fontSize: 12,
                          color: _mutedColor(context),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4),
                    backgroundColor: _softSurfaceColor(context),
                    valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Budget: ${_formatCurrency(item.budget)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: _mutedColor(context),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'Terpakai: ${_formatCurrency(item.used)}',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: _mutedColor(context),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '${isOverBudget ? 'Selisih' : 'Sisa'}: ${_formatCurrency(item.remaining.abs())}',
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: accentColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildBudgetManager() {
    final expenseCategories = categories
        .where((item) => item.type.toLowerCase() == 'expense')
        .toList();

    return BudgetManagerCard(
      budgets: budgets,
      expenseCategories: expenseCategories,
      panelColor: _panelColor(context),
      softSurfaceColor: _softSurfaceColor(context),
      titleColor: _titleColor(context),
      mutedColor: _mutedColor(context),
      panelShadow: _panelShadow(context),
      formatCurrency: _formatCurrency,
      monthName: _monthName,
      categoryName: _getCategoryName,
      onAdd: _showBudgetForm,
      onEdit: (budget) => _showBudgetForm(budget: budget),
      onDelete: _confirmDeleteBudget,
    );
  }

  Widget _buildMonthlyTrendChart() {
    final trend = statistics?.monthlyTrend ?? [];

    if (trend.isEmpty) {
      return const SizedBox.shrink();
    }

    final maxValue = trend
        .map((t) => t.income > t.expense ? t.income : t.expense)
        .reduce((a, b) => a > b ? a : b);
    final maxY = maxValue == 0 ? 1.0 : maxValue * 1.2;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tren Bulanan',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: _titleColor(context),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 200,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: maxY,
                barTouchData: BarTouchData(
                  enabled: true,
                  touchTooltipData: BarTouchTooltipData(
                    tooltipRoundedRadius: 8,
                    tooltipPadding: const EdgeInsets.all(8),
                    getTooltipColor: (_) =>
                        Theme.of(context).brightness == Brightness.dark
                        ? const Color(0xFF24304A)
                        : const Color(0xFF1A237E),
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      return BarTooltipItem(
                        _formatCurrency(rod.toY),
                        const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  show: true,
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        if (value.toInt() >= 0 &&
                            value.toInt() < trend.length) {
                          return Text(
                            trend[value.toInt()].month,
                            style: TextStyle(
                              fontSize: 11,
                              color: _mutedColor(context),
                            ),
                          );
                        }
                        return const Text('');
                      },
                      reservedSize: 30,
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 50,
                      getTitlesWidget: (value, meta) {
                        return Text(
                          _formatCompact(value),
                          style: TextStyle(
                            fontSize: 11,
                            color: _mutedColor(context),
                          ),
                        );
                      },
                    ),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: maxY / 5,
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: _mutedColor(context).withOpacity(0.25),
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
                barGroups: trend.asMap().entries.map((entry) {
                  final index = entry.key;
                  final data = entry.value;
                  return BarChartGroupData(
                    x: index,
                    barRods: [
                      BarChartRodData(
                        toY: data.income,
                        color: Colors.green,
                        width: 12,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      BarChartRodData(
                        toY: data.expense,
                        color: Colors.red,
                        width: 12,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _legendItem('Pemasukan', Colors.green),
              const SizedBox(width: 24),
              _legendItem('Pengeluaran', Colors.red),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legendItem(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: _mutedColor(context)),
        ),
      ],
    );
  }

  Widget _buildMonthlyTrendList() {
    final trend = statistics?.monthlyTrend ?? [];

    if (trend.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _panelColor(context),
        borderRadius: BorderRadius.circular(20),
        boxShadow: _panelShadow(context),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Detail Bulanan',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: _titleColor(context),
            ),
          ),
          const SizedBox(height: 16),
          ...trend.map((data) => _buildTrendItem(data)),
        ],
      ),
    );
  }

  Widget _buildTrendItem(MonthlyStatistic data) {
    final balance = data.income - data.expense;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              data.month,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: _titleColor(context),
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _formatCurrency(data.income),
                  style: const TextStyle(
                    color: Colors.green,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  _formatCurrency(data.expense),
                  style: const TextStyle(
                    color: Colors.red,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: balance >= 0
                  ? Colors.green.withOpacity(0.1)
                  : Colors.red.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              balance >= 0
                  ? '+${_formatCurrency(balance)}'
                  : _formatCurrency(balance),
              style: TextStyle(
                color: balance >= 0 ? Colors.green : Colors.red,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getCategoryName(int categoryId) {
    for (final item in categories) {
      if (item.id == categoryId) {
        return item.name.isEmpty ? 'Kategori $categoryId' : item.name;
      }
    }
    return 'Kategori $categoryId';
  }

  String _monthName(int month) {
    if (month < 1 || month > 12) {
      return 'Bulan $month';
    }
    return DateFormat('MMMM', 'id_ID').format(DateTime(2026, month));
  }

  double? _parseAmountInput(String rawValue) {
    final cleaned = rawValue.replaceAll(RegExp(r'[^0-9,.\-]'), '');
    if (cleaned.isEmpty) {
      return null;
    }

    var normalized = cleaned;
    final lastComma = normalized.lastIndexOf(',');
    final lastDot = normalized.lastIndexOf('.');

    if (lastComma != -1 && lastDot != -1) {
      if (lastComma > lastDot) {
        normalized = normalized.replaceAll('.', '');
        normalized = normalized.replaceAll(',', '.');
      } else {
        normalized = normalized.replaceAll(',', '');
      }
    } else if (lastComma != -1) {
      normalized = normalized.replaceAll('.', '');
      normalized = normalized.replaceAll(',', '.');
    } else if (lastDot != -1) {
      final decimalDigits = normalized.length - lastDot - 1;
      if (decimalDigits == 3) {
        normalized = normalized.replaceAll('.', '');
      }
    }

    return double.tryParse(normalized);
  }

  Future<void> _showBudgetForm({BudgetModel? budget}) async {
    if (budget != null && budget.id <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Budget ini belum punya ID valid. Muat ulang data dulu.',
          ),
        ),
      );
      await _loadStatistics();
      return;
    }

    final expenseCategories = categories
        .where((item) => item.type.toLowerCase() == 'expense')
        .toList();
    if (expenseCategories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kategori pengeluaran belum tersedia')),
      );
      return;
    }

    final amountController = TextEditingController(text: budget?.amount ?? '');
    int selectedCategoryId = budget?.categoryId ?? expenseCategories.first.id;
    int selectedMonth = budget != null && budget.month > 0
        ? budget.month
        : DateTime.now().month;
    int selectedYear = budget != null && budget.year > 0
        ? budget.year
        : DateTime.now().year;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) => SafeArea(
            top: false,
            child: Container(
              decoration: BoxDecoration(
                color: _panelColor(context),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: _mutedColor(context),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      budget == null ? 'Tambah Budget' : 'Edit Budget',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: _titleColor(context),
                      ),
                    ),
                    const SizedBox(height: 20),
                    DropdownButtonFormField<int>(
                      initialValue:
                          expenseCategories.any(
                            (item) => item.id == selectedCategoryId,
                          )
                          ? selectedCategoryId
                          : expenseCategories.first.id,
                      decoration: const InputDecoration(
                        labelText: 'Kategori',
                        border: OutlineInputBorder(),
                      ),
                      items: expenseCategories
                          .map(
                            (item) => DropdownMenuItem<int>(
                              value: item.id,
                              child: Text(item.name),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setModalState(() => selectedCategoryId = value);
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: amountController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Nominal Budget',
                        hintText: '500000',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: selectedMonth,
                            decoration: const InputDecoration(
                              labelText: 'Bulan',
                              border: OutlineInputBorder(),
                            ),
                            items: List.generate(
                              12,
                              (index) => DropdownMenuItem<int>(
                                value: index + 1,
                                child: Text(_monthName(index + 1)),
                              ),
                            ),
                            onChanged: (value) {
                              if (value != null) {
                                setModalState(() => selectedMonth = value);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: selectedYear,
                            decoration: const InputDecoration(
                              labelText: 'Tahun',
                              border: OutlineInputBorder(),
                            ),
                            items: List.generate(6, (index) {
                              final year = DateTime.now().year - 2 + index;
                              return DropdownMenuItem<int>(
                                value: year,
                                child: Text(year.toString()),
                              );
                            }),
                            onChanged: (value) {
                              if (value != null) {
                                setModalState(() => selectedYear = value);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: isBudgetSaving
                            ? null
                            : () async {
                                final amount = _parseAmountInput(
                                  amountController.text.trim(),
                                );
                                if (amount == null || amount <= 0) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Nominal budget tidak valid',
                                      ),
                                    ),
                                  );
                                  return;
                                }

                                setState(() => isBudgetSaving = true);
                                BudgetModel? saved;
                                if (budget == null) {
                                  saved = await _apiService.saveBudget(
                                    categoryId: selectedCategoryId,
                                    amount: amount,
                                    month: selectedMonth,
                                    year: selectedYear,
                                  );
                                } else {
                                  saved = await _apiService.updateBudget(
                                    id: budget.id,
                                    categoryId: selectedCategoryId,
                                    amount: amount,
                                    month: selectedMonth,
                                    year: selectedYear,
                                  );
                                }

                                if (!mounted) {
                                  return;
                                }

                                setState(() => isBudgetSaving = false);
                                if (saved == null) {
                                  ScaffoldMessenger.of(
                                    this.context,
                                  ).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        _apiService.lastErrorMessage ??
                                            (budget == null
                                                ? 'Gagal menyimpan budget'
                                                : 'Gagal memperbarui budget'),
                                      ),
                                    ),
                                  );
                                  return;
                                }

                                if (sheetContext.mounted) {
                                  Navigator.pop(sheetContext);
                                }
                                if (!mounted) {
                                  return;
                                }
                                setState(() {
                                  if (budget == null) {
                                    budgets = [
                                      ...budgets.where(
                                        (item) =>
                                            !(item.categoryId ==
                                                    saved!.categoryId &&
                                                item.month == saved.month &&
                                                item.year == saved.year),
                                      ),
                                      saved!,
                                    ];
                                  } else {
                                    budgets = budgets
                                        .map(
                                          (item) => item.id == budget.id
                                              ? saved!
                                              : item,
                                        )
                                        .toList();
                                  }
                                  budgets.sort((a, b) {
                                    final yearCompare = b.year.compareTo(
                                      a.year,
                                    );
                                    if (yearCompare != 0) {
                                      return yearCompare;
                                    }
                                    final monthCompare = b.month.compareTo(
                                      a.month,
                                    );
                                    if (monthCompare != 0) {
                                      return monthCompare;
                                    }
                                    return a.categoryId.compareTo(b.categoryId);
                                  });
                                });
                                await _loadStatistics();
                                if (!mounted) {
                                  return;
                                }
                                ScaffoldMessenger.of(this.context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      budget == null
                                          ? 'Budget berhasil ditambahkan'
                                          : 'Budget berhasil diperbarui',
                                    ),
                                  ),
                                );
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2962FF),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: Text(
                          isBudgetSaving
                              ? 'Menyimpan...'
                              : budget == null
                              ? 'Simpan Budget'
                              : 'Update Budget',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmDeleteBudget(BudgetModel budget) async {
    if (budget.id <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Budget ini belum punya ID valid. Muat ulang data dulu.',
          ),
        ),
      );
      await _loadStatistics();
      return;
    }

    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Budget'),
        content: Text(
          'Hapus budget ${_getCategoryName(budget.categoryId)} untuk ${_monthName(budget.month)} ${budget.year}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (shouldDelete != true) {
      return;
    }

    final success = await _apiService.deleteBudget(budget.id);
    if (!mounted) {
      return;
    }

    if (success) {
      setState(() {
        budgets.removeWhere((item) => item.id == budget.id);
      });
      await _loadStatistics();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Budget berhasil dihapus')));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_apiService.lastErrorMessage ?? 'Budget gagal dihapus'),
        ),
      );
    }
  }
}
