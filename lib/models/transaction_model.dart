class TransactionModel {
  final int id;
  final int accountId;
  final String title;
  final String type;
  final String amount;
  final String date;
  final String? note;
  final String createdAt;
  final String updatedAt;
  final int categoryId;

  TransactionModel({
    required this.id,
    required this.accountId,
    required this.title,
    required this.type,
    required this.amount,
    required this.date,
    this.note,
    required this.createdAt,
    required this.updatedAt,
    required this.categoryId,
  });

  factory TransactionModel.fromJson(Map<String, dynamic> json) {
    return TransactionModel(
      id: _parseToInt(json['id']),
      accountId: _parseToInt(json['account_id']),
      title: json['title']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      amount: json['amount']?.toString() ?? '0',
      date: json['date']?.toString() ?? '',
      note: json['note']?.toString(),
      createdAt: json['created_at']?.toString() ?? '',
      updatedAt: json['updated_at']?.toString() ?? '',
      categoryId: _parseToInt(json['category_id']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'type': type,
      'amount': amount,
      'date': date,
      'note': note,
      'category_id': categoryId,
    };
  }

  double get amountAsDouble {
    return _parseToDouble(amount);
  }
}

// Helper functions
int _parseToInt(dynamic value) {
  if (value == null) return 0;
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

double _parseToDouble(dynamic value) {
  if (value == null) return 0;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) {
    var normalized = value.trim().replaceAll(RegExp(r'[^0-9,.\-]'), '');
    if (normalized.isEmpty) return 0;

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
      final decimalDigits = normalized.length - lastComma - 1;
      if (decimalDigits == 3) {
        normalized = normalized.replaceAll(',', '');
      } else {
        normalized = normalized.replaceAll(',', '.');
      }
    } else if (lastDot != -1) {
      final decimalDigits = normalized.length - lastDot - 1;
      if (decimalDigits == 3) {
        normalized = normalized.replaceAll('.', '');
      }
    }

    return double.tryParse(normalized) ?? 0;
  }
  return 0;
}
