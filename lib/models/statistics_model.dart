// lib/models/statistics_model.dart
class StatisticsModel {
  final double totalIncome;
  final double totalExpense;
  final double balance;
  final List<CategoryStatistic> categories;
  final List<MonthlyStatistic> monthlyTrend;

  StatisticsModel({
    required this.totalIncome,
    required this.totalExpense,
    required this.balance,
    required this.categories,
    required this.monthlyTrend,
  });

  factory StatisticsModel.fromJson(Map<String, dynamic> json) {
    return StatisticsModel(
      totalIncome: _parseToDouble(json['total_income']),
      totalExpense: _parseToDouble(json['total_expense']),
      balance: _parseToDouble(json['balance']),
      categories:
          (json['categories'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .map((c) => CategoryStatistic.fromJson(c))
              .toList() ??
          [],
      monthlyTrend:
          (json['monthly_trend'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .map((m) => MonthlyStatistic.fromJson(m))
              .toList() ??
          [],
    );
  }

  static double _parseToDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }
}

class CategoryStatistic {
  final int categoryId;
  final String categoryName;
  final String categoryType;
  final double amount;
  final double percentage;

  CategoryStatistic({
    required this.categoryId,
    required this.categoryName,
    required this.categoryType,
    required this.amount,
    required this.percentage,
  });

  factory CategoryStatistic.fromJson(Map<String, dynamic> json) {
    return CategoryStatistic(
      categoryId: json['category_id'] ?? 0,
      categoryName: json['category_name'] ?? 'Lainnya',
      categoryType: json['category_type'] ?? 'expense',
      amount: _parseToDouble(json['amount']),
      percentage: _parseToDouble(json['percentage']),
    );
  }

  static double _parseToDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }
}

class MonthlyStatistic {
  final String month;
  final double income;
  final double expense;

  MonthlyStatistic({
    required this.month,
    required this.income,
    required this.expense,
  });

  factory MonthlyStatistic.fromJson(Map<String, dynamic> json) {
    return MonthlyStatistic(
      month: json['month'] ?? '',
      income: _parseToDouble(json['income']),
      expense: _parseToDouble(json['expense']),
    );
  }

  static double _parseToDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }
}
