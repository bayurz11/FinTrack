class BudgetModel {
  final int id;
  final int userId;
  final int categoryId;
  final String amount;
  final int month;
  final int year;
  final String createdAt;
  final String updatedAt;

  BudgetModel({
    required this.id,
    required this.userId,
    required this.categoryId,
    required this.amount,
    required this.month,
    required this.year,
    required this.createdAt,
    required this.updatedAt,
  });

  factory BudgetModel.fromJson(Map<String, dynamic> json) {
    return BudgetModel(
      id: _parseToInt(json['id']),
      userId: _parseToInt(json['user_id']),
      categoryId: _parseToInt(json['category_id']),
      amount: json['amount']?.toString() ?? '0',
      month: _parseToInt(json['month']),
      year: _parseToInt(json['year']),
      createdAt: json['created_at']?.toString() ?? '',
      updatedAt: json['updated_at']?.toString() ?? '',
    );
  }
}

class BudgetCheckModel {
  final String categoryId;
  final String categoryName;
  final double budget;
  final double used;
  final double remaining;
  final String month;
  final String year;

  BudgetCheckModel({
    required this.categoryId,
    required this.categoryName,
    required this.budget,
    required this.used,
    required this.remaining,
    required this.month,
    required this.year,
  });

  factory BudgetCheckModel.fromJson(Map<String, dynamic> json) {
    return BudgetCheckModel(
      categoryId: json['category_id']?.toString() ?? '',
      categoryName: json['category_name']?.toString() ?? '',
      budget: _parseToDouble(json['budget']),
      used: _parseToDouble(json['used']),
      remaining: _parseToDouble(json['remaining']),
      month: json['month']?.toString() ?? '',
      year: json['year']?.toString() ?? '',
    );
  }
}

double _parseToDouble(dynamic value) {
  if (value == null) return 0;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? 0;
  return 0;
}

int _parseToInt(dynamic value) {
  if (value == null) return 0;
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}
