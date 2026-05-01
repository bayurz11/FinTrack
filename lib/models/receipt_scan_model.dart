class ReceiptScanDraft {
  final String title;
  final String type;
  final double amount;
  final String date;
  final String note;
  final int? categoryId;
  final String categoryName;

  ReceiptScanDraft({
    required this.title,
    required this.type,
    required this.amount,
    required this.date,
    required this.note,
    required this.categoryId,
    required this.categoryName,
  });

  factory ReceiptScanDraft.fromJson(Map<String, dynamic> json) {
    return ReceiptScanDraft(
      title: json['title']?.toString() ?? '',
      type: json['type']?.toString() ?? 'expense',
      amount: _parseToDouble(json['amount']),
      date: json['date']?.toString() ?? '',
      note: json['note']?.toString() ?? '',
      categoryId: _parseNullableInt(json['category_id']),
      categoryName: json['category_name']?.toString() ?? '',
    );
  }
}

class ReceiptMetadata {
  final String merchantName;
  final String currency;
  final double totalAmount;
  final double taxAmount;
  final String transactionDate;
  final List<dynamic> items;
  final double confidence;
  final String rawText;

  ReceiptMetadata({
    required this.merchantName,
    required this.currency,
    required this.totalAmount,
    required this.taxAmount,
    required this.transactionDate,
    required this.items,
    required this.confidence,
    required this.rawText,
  });

  factory ReceiptMetadata.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    return ReceiptMetadata(
      merchantName: json['merchant_name']?.toString() ?? '',
      currency: json['currency']?.toString() ?? 'IDR',
      totalAmount: _parseToDouble(json['total_amount']),
      taxAmount: _parseToDouble(json['tax_amount']),
      transactionDate: json['transaction_date']?.toString() ?? '',
      items: rawItems is List ? rawItems.toList() : const [],
      confidence: _parseToDouble(json['confidence']),
      rawText: json['raw_text']?.toString() ?? '',
    );
  }
}

class ReceiptValidation {
  final List<String> missingFields;
  final bool needsReview;
  final bool canSubmit;

  const ReceiptValidation({
    required this.missingFields,
    required this.needsReview,
    required this.canSubmit,
  });

  factory ReceiptValidation.fromJson(Map<String, dynamic> json) {
    return ReceiptValidation(
      missingFields:
          (json['missing_fields'] as List?)
              ?.map((item) => item.toString())
              .toList() ??
          const [],
      needsReview: _parseToBool(json['needs_review']),
      canSubmit: _parseToBool(json['can_submit']),
    );
  }
}

class ReceiptScanResult {
  final ReceiptScanDraft draft;
  final ReceiptScanDraft? transaction;
  final ReceiptMetadata receipt;
  final List<String> missingFields;
  final bool needsReview;
  final ReceiptValidation validation;
  final String message;

  ReceiptScanResult({
    required this.draft,
    required this.transaction,
    required this.receipt,
    required this.missingFields,
    required this.needsReview,
    required this.validation,
    required this.message,
  });

  factory ReceiptScanResult.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? Map<String, dynamic>.from(json['data'])
        : <String, dynamic>{};

    return ReceiptScanResult(
      draft: ReceiptScanDraft.fromJson(
        data['draft'] is Map<String, dynamic>
            ? Map<String, dynamic>.from(data['draft'])
            : <String, dynamic>{},
      ),
      transaction: data['transaction'] is Map<String, dynamic>
          ? ReceiptScanDraft.fromJson(
              Map<String, dynamic>.from(data['transaction']),
            )
          : null,
      receipt: ReceiptMetadata.fromJson(
        data['receipt'] is Map<String, dynamic>
            ? Map<String, dynamic>.from(data['receipt'])
            : <String, dynamic>{},
      ),
      missingFields: _parseMissingFields(data),
      needsReview: _parseToBool(
        data['validation'] is Map<String, dynamic>
            ? data['validation']['needs_review']
            : data['needs_review'],
      ),
      validation: ReceiptValidation.fromJson(
        data['validation'] is Map<String, dynamic>
            ? Map<String, dynamic>.from(data['validation'])
            : <String, dynamic>{},
      ),
      message: json['message']?.toString() ?? 'Struk berhasil dipindai',
    );
  }
}

List<String> _parseMissingFields(Map<String, dynamic> data) {
  final validationFields = data['validation'] is Map<String, dynamic>
      ? (data['validation']['missing_fields'] as List?)
      : null;
  final directFields = data['missing_fields'] as List?;
  final source = validationFields ?? directFields;
  return source?.map((item) => item.toString()).toList() ?? const [];
}

int? _parseNullableInt(dynamic value) {
  if (value == null) {
    return null;
  }
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value);
  }
  return null;
}

double _parseToDouble(dynamic value) {
  if (value == null) {
    return 0;
  }
  if (value is double) {
    return value;
  }
  if (value is num) {
    return value.toDouble();
  }
  if (value is String) {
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
  return 0;
}

bool _parseToBool(dynamic value) {
  if (value is bool) {
    return value;
  }
  if (value is num) {
    return value != 0;
  }
  if (value is String) {
    final normalized = value.trim().toLowerCase();
    return normalized == 'true' || normalized == '1' || normalized == 'yes';
  }
  return false;
}
