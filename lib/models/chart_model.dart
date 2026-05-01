class ChartPointModel {
  final String date;
  final String label;
  final double income;
  final double expense;
  final double balance;

  const ChartPointModel({
    required this.date,
    required this.label,
    required this.income,
    required this.expense,
    required this.balance,
  });

  factory ChartPointModel.fromJson(Map<String, dynamic> json) {
    return ChartPointModel(
      date: json['date']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      income: _toDouble(json['income']),
      expense: _toDouble(json['expense']),
      balance: _toDouble(json['balance']),
    );
  }
}

class ChartMetaTotals {
  final double income;
  final double expense;
  final double balance;

  const ChartMetaTotals({
    required this.income,
    required this.expense,
    required this.balance,
  });

  factory ChartMetaTotals.fromJson(Map<String, dynamic> json) {
    return ChartMetaTotals(
      income: _toDouble(json['income']),
      expense: _toDouble(json['expense']),
      balance: _toDouble(json['balance']),
    );
  }
}

class ChartResponseModel {
  final List<ChartPointModel> data;
  final String period;
  final String groupBy;
  final String startDate;
  final String endDate;
  final ChartMetaTotals totals;

  const ChartResponseModel({
    required this.data,
    required this.period,
    required this.groupBy,
    required this.startDate,
    required this.endDate,
    required this.totals,
  });

  factory ChartResponseModel.fromJson(Map<String, dynamic> json) {
    final meta = json['meta'] is Map<String, dynamic>
        ? Map<String, dynamic>.from(json['meta'])
        : <String, dynamic>{};
    return ChartResponseModel(
      data: (json['data'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ChartPointModel.fromJson)
          .toList(),
      period: meta['period']?.toString() ?? '',
      groupBy: meta['group_by']?.toString() ?? '',
      startDate: meta['start_date']?.toString() ?? '',
      endDate: meta['end_date']?.toString() ?? '',
      totals: ChartMetaTotals.fromJson(
        meta['totals'] is Map<String, dynamic>
            ? Map<String, dynamic>.from(meta['totals'])
            : <String, dynamic>{},
      ),
    );
  }
}

double _toDouble(dynamic value) {
  if (value == null) {
    return 0;
  }
  if (value is num) {
    return value.toDouble();
  }
  if (value is! String) {
    return 0;
  }

  var normalized = value.trim().replaceAll(RegExp(r'[^0-9,.\-]'), '');
  if (normalized.isEmpty) {
    return 0;
  }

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
