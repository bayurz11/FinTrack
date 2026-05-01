class SummaryModel {
  final double? income;
  final double? expense;
  final double balance;

  SummaryModel({this.income, this.expense, required this.balance});

  factory SummaryModel.fromJson(Map<String, dynamic> json) {
    return SummaryModel(
      income: _parseCurrencyToDouble(json['income']),
      expense: _parseCurrencyToDouble(json['expense']),
      balance: _parseCurrencyToDouble(json['balance']) ?? 0,
    );
  }
}

double? _parseCurrencyToDouble(dynamic value) {
  if (value == null) {
    return null;
  }
  if (value is num) {
    return value.toDouble();
  }
  if (value is! String) {
    return null;
  }

  var normalized = value.trim();
  if (normalized.isEmpty) {
    return null;
  }

  normalized = normalized.replaceAll(RegExp(r'[^0-9,.\-]'), '');
  if (normalized.isEmpty) {
    return null;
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

  return double.tryParse(normalized);
}
