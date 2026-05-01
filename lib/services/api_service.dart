import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../models/budget_model.dart';
import '../models/category_model.dart';
import '../models/chart_model.dart';
import '../models/ocr_status_model.dart';
import '../models/receipt_scan_model.dart';
import '../models/statistics_model.dart';
import '../models/summary_model.dart';
import '../models/transaction_model.dart';
import '../utils/session_manager.dart';

class ApiService {
  static const String baseUrl = 'https://api-app.bayurez.com/api';
  static const String _baseOrigin = 'https://api-app.bayurez.com';
  final storage = const FlutterSecureStorage();
  String? _lastErrorMessage;

  String? get lastErrorMessage => _lastErrorMessage;

  void _log(String message) {
    if (kDebugMode) {
      debugPrint(message);
    }
  }

  void _setError(String? message) {
    _lastErrorMessage = message;
    if (message != null && message.isNotEmpty) {
      _log(message);
    }
  }

  String? _extractErrorMessage(String body) {
    try {
      final data = json.decode(body);
      if (data is Map<String, dynamic>) {
        final message = data['message'] ?? data['error'];
        if (message != null && message.toString().trim().isNotEmpty) {
          return message.toString();
        }
        final errors = data['errors'];
        if (errors is Map && errors.isNotEmpty) {
          final firstValue = errors.values.first;
          if (firstValue is List && firstValue.isNotEmpty) {
            return firstValue.first.toString();
          }
          return firstValue.toString();
        }
      }
    } catch (_) {
      // Ignore invalid error payloads.
    }
    return null;
  }

  Future<BudgetModel?> _findBudgetSnapshot({
    required int categoryId,
    required int month,
    required int year,
  }) async {
    final items = await getBudgets();
    for (final item in items) {
      if (item.categoryId == categoryId &&
          item.month == month &&
          item.year == year) {
        return item;
      }
    }
    return null;
  }

  double? _parseCurrency(dynamic value) {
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

  String _normalizeAvatarUrl(dynamic avatarUrl, dynamic avatarPath) {
    final directUrl = avatarUrl?.toString().trim() ?? '';
    if (directUrl.isNotEmpty) {
      if (directUrl.startsWith('http://') || directUrl.startsWith('https://')) {
        final publicUploadsIndex = directUrl.indexOf('/public/uploads/');
        if (publicUploadsIndex != -1) {
          final publicPath = directUrl.substring(publicUploadsIndex + 7);
          return '$_baseOrigin$publicPath';
        }
        return directUrl;
      }
      if (directUrl.contains('public/uploads/')) {
        final publicPath = directUrl.substring(
          directUrl.indexOf('public/uploads/') + 6,
        );
        return '$_baseOrigin/$publicPath';
      }
      if (directUrl.startsWith('/')) {
        return '$_baseOrigin$directUrl';
      }
      return '$_baseOrigin/$directUrl';
    }

    final rawPath = avatarPath?.toString().trim() ?? '';
    if (rawPath.isEmpty) {
      return '';
    }
    if (rawPath.startsWith('http://') || rawPath.startsWith('https://')) {
      final publicUploadsIndex = rawPath.indexOf('/public/uploads/');
      if (publicUploadsIndex != -1) {
        final publicPath = rawPath.substring(publicUploadsIndex + 7);
        return '$_baseOrigin$publicPath';
      }
      return rawPath;
    }
    if (rawPath.contains('public/uploads/')) {
      final publicPath = rawPath.substring(
        rawPath.indexOf('public/uploads/') + 6,
      );
      return '$_baseOrigin/$publicPath';
    }
    if (rawPath.startsWith('/uploads/')) {
      return '$_baseOrigin$rawPath';
    }
    if (rawPath.startsWith('uploads/')) {
      return '$_baseOrigin/$rawPath';
    }
    if (rawPath.startsWith('/')) {
      return '$_baseOrigin$rawPath';
    }
    return '$_baseOrigin/uploads/avatars/$rawPath';
  }

  Map<String, dynamic> _normalizeProfilePayload(Map<String, dynamic> data) {
    final normalized = Map<String, dynamic>.from(data);
    final avatarUrl = _normalizeAvatarUrl(
      normalized['avatar_url'],
      normalized['avatar'],
    );
    normalized['avatar_url'] = avatarUrl;
    normalized['avatar'] = avatarUrl;
    return normalized;
  }

  Future<void> _registerActivity() async {
    await SessionManager.updateLastActivity();
  }

  Future<void> _handleUnauthorized(http.Response response) async {
    if (response.statusCode == 401) {
      await SessionManager.clearSession();
    }
  }

  Future<Map<String, String>> _getHeaders() async {
    final token = await storage.read(key: 'token');
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  Future<Map<String, dynamic>?> getUser() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/user'),
        headers: await _getHeaders(),
      );
      await _handleUnauthorized(response);
      _log('GET /user -> ${response.statusCode}');

      if (response.statusCode == 200) {
        await _registerActivity();
        final data = json.decode(response.body);
        if (data['status'] == true && data['data'] != null) {
          return data['data'];
        }
      }
    } catch (e) {
      _log('Error getUser: $e');
    }
    return null;
  }

  Future<bool> validateCurrentSession() async {
    final user = await getUser();
    return user != null;
  }

  Future<List<Map<String, dynamic>>?> getUserAccounts() async {
    final overview = await getAccountsOverview();
    if (overview == null) {
      return null;
    }
    final accounts = overview['accounts'];
    if (accounts is List<Map<String, dynamic>>) {
      return accounts;
    }
    return null;
  }

  Future<Map<String, dynamic>?> getAccountsOverview() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/accounts'), headers: await _getHeaders())
          .timeout(const Duration(seconds: 15));
      await _handleUnauthorized(response);
      _log('GET /accounts -> ${response.statusCode}');

      if (response.statusCode == 200) {
        await _registerActivity();
        final data = json.decode(response.body);
        if (data['status'] == true && data['data'] != null) {
          if (data['data'] is Map<String, dynamic>) {
            final payload = Map<String, dynamic>.from(data['data']);
            final rawAccounts = payload['accounts'];
            final accounts = rawAccounts is List
                ? List<Map<String, dynamic>>.from(rawAccounts)
                : <Map<String, dynamic>>[];

            return {
              'accounts': accounts,
              'total_balance': _parseCurrency(payload['total_balance']) ?? 0,
            };
          }
          if (data['data'] is List) {
            return {
              'accounts': List<Map<String, dynamic>>.from(data['data']),
              'total_balance': 0.0,
            };
          }
        }
      }
    } catch (e) {
      _log('Error getAccountsOverview: $e');
    }
    return null;
  }

  Future<Map<String, dynamic>?> createAccount(String name) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/accounts'),
            headers: await _getHeaders(),
            body: json.encode({'name': name}),
          )
          .timeout(const Duration(seconds: 30));
      await _handleUnauthorized(response);
      _log('POST /accounts -> ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        await _registerActivity();
        final data = json.decode(response.body);
        if (data['status'] == true && data['data'] != null) {
          if (data['data']['account'] != null) {
            return data['data']['account'];
          }
          if (data['data']['id'] != null) {
            return data['data'];
          }
        }
      }
    } catch (e) {
      _log('Error createAccount: $e');
    }
    return null;
  }

  Future<Map<String, dynamic>?> getAccountDetail(int id) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/accounts/$id'),
        headers: await _getHeaders(),
      );
      await _handleUnauthorized(response);
      _log('GET /accounts/$id -> ${response.statusCode}');

      if (response.statusCode == 200) {
        await _registerActivity();
        final data = json.decode(response.body);
        if (data['status'] == true && data['data'] != null) {
          if (data['data'] is Map<String, dynamic>) {
            return Map<String, dynamic>.from(data['data']);
          }
        }
      }
    } catch (e) {
      _log('Error getAccountDetail: $e');
    }
    return null;
  }

  Future<Map<String, dynamic>?> updateAccount(
    int id, {
    String? name,
    double? balance,
  }) async {
    try {
      final body = <String, dynamic>{};
      if (name != null) {
        body['name'] = name;
      }
      if (balance != null) {
        body['balance'] = balance;
      }

      final response = await http.put(
        Uri.parse('$baseUrl/accounts/$id'),
        headers: await _getHeaders(),
        body: json.encode(body),
      );
      await _handleUnauthorized(response);
      _log('PUT /accounts/$id -> ${response.statusCode}');

      if (response.statusCode == 200) {
        await _registerActivity();
        final data = json.decode(response.body);
        if (data['status'] == true && data['data'] is Map<String, dynamic>) {
          return _normalizeProfilePayload(
            Map<String, dynamic>.from(data['data']),
          );
        }
      }
    } catch (e) {
      _log('Error updateAccount: $e');
    }
    return null;
  }

  Future<bool> deleteAccount(int id) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/accounts/$id'),
        headers: await _getHeaders(),
      );
      await _handleUnauthorized(response);
      _log('DELETE /accounts/$id -> ${response.statusCode}');

      if (response.statusCode == 200) {
        await _registerActivity();
        final data = json.decode(response.body);
        return data['status'] == true;
      }
    } catch (e) {
      _log('Error deleteAccount: $e');
    }
    return false;
  }

  Future<int?> getFirstAccountId() async {
    try {
      final accounts = await getUserAccounts();
      if (accounts != null && accounts.isNotEmpty) {
        return accounts.first['id'];
      }
    } catch (e) {
      _log('Error getFirstAccountId: $e');
    }
    return null;
  }

  Future<int?> getAccountId() async {
    try {
      final accountId = await getFirstAccountId();
      if (accountId != null) {
        return accountId;
      }

      final userData = await getUser();
      if (userData != null && userData['id'] != null) {
        return userData['id'];
      }
    } catch (e) {
      _log('Error getAccountId: $e');
    }
    return null;
  }

  Future<TransactionModel?> createTransaction(
    TransactionModel transaction,
  ) async {
    _setError(null);
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/transactions'),
            headers: await _getHeaders(),
            body: json.encode({
              'title': transaction.title,
              'type': transaction.type,
              'amount': transaction.amount,
              'date': transaction.date,
              'note': transaction.note,
              'category_id': transaction.categoryId,
              'account_id': transaction.accountId,
            }),
          )
          .timeout(const Duration(seconds: 30));
      await _handleUnauthorized(response);
      _log('POST /transactions -> ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        await _registerActivity();
        final data = json.decode(response.body);
        if (data['status'] == true) {
          final payload =
              data['data']?['transaction'] ??
              data['data'] ??
              data['transaction'];
          if (payload is Map<String, dynamic>) {
            return TransactionModel.fromJson(payload);
          }
          return transaction;
        }
      }
      _setError(
        _extractErrorMessage(response.body) ??
            'Gagal menyimpan transaksi (${response.statusCode})',
      );
    } on TimeoutException {
      _setError('Permintaan simpan transaksi timeout. Coba lagi.');
    } catch (e) {
      _setError('Error createTransaction: $e');
    }
    return null;
  }

  Future<ReceiptScanResult?> scanReceipt(String filePath) async {
    _setError(null);
    try {
      final result =
          await _scanReceiptWithField(filePath, 'receipt') ??
          await _scanReceiptWithField(filePath, 'image') ??
          await _scanReceiptWithField(filePath, 'file');
      if (result != null) {
        await _registerActivity();
      }
      return result;
    } on TimeoutException {
      _setError('Pemindaian struk timeout. Coba lagi.');
    } on FileSystemException catch (e) {
      _setError('File struk tidak dapat dibaca: $e');
    } catch (e) {
      _setError('Error scanReceipt: $e');
    }
    return null;
  }

  Future<OcrStatusModel?> getOcrStatus() async {
    _setError(null);
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/system/ocr-status'),
            headers: await _getHeaders(),
          )
          .timeout(const Duration(seconds: 15));
      await _handleUnauthorized(response);
      _log('GET /system/ocr-status -> ${response.statusCode}');

      if (response.statusCode == 200) {
        await _registerActivity();
        final data = json.decode(response.body);
        if (data['status'] == true) {
          return OcrStatusModel.fromJson(Map<String, dynamic>.from(data));
        }
      }

      _setError(
        _extractErrorMessage(response.body) ??
            'Gagal memuat status OCR (${response.statusCode})',
      );
    } on TimeoutException {
      _setError('Permintaan status OCR timeout. Coba lagi.');
    } catch (e) {
      _setError('Error getOcrStatus: $e');
    }
    return null;
  }

  Future<ReceiptScanResult?> _scanReceiptWithField(
    String filePath,
    String fieldName,
  ) async {
    final token = await storage.read(key: 'token');
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/transactions/scan-receipt'),
    );

    request.headers.addAll({
      'Accept': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    });
    request.files.add(await http.MultipartFile.fromPath(fieldName, filePath));

    final streamed = await request.send().timeout(const Duration(seconds: 45));
    final response = await http.Response.fromStream(streamed);
    await _handleUnauthorized(response);
    _log(
      'POST /transactions/scan-receipt [$fieldName] -> ${response.statusCode}',
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      final data = json.decode(response.body);
      if (data['status'] == true) {
        return ReceiptScanResult.fromJson(Map<String, dynamic>.from(data));
      }
    }

    final extractedError = _extractErrorMessage(response.body);
    if (response.statusCode == 422 &&
        extractedError != null &&
        (extractedError.toLowerCase().contains(fieldName) ||
            extractedError.toLowerCase().contains('image') ||
            extractedError.toLowerCase().contains('file') ||
            extractedError.toLowerCase().contains('receipt'))) {
      return null;
    }

    _setError(
      extractedError ??
          'Gagal memindai struk (${response.statusCode}) dengan field $fieldName',
    );
    return null;
  }

  Future<List<TransactionModel>> getTransactions() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/transactions'),
        headers: await _getHeaders(),
      );
      await _handleUnauthorized(response);

      if (response.statusCode == 200) {
        await _registerActivity();
        final data = json.decode(response.body);
        if (data['status'] == true && data['data'] != null) {
          return (data['data'] as List)
              .map((item) => TransactionModel.fromJson(item))
              .toList();
        }
      }
    } catch (e) {
      _log('Error getTransactions: $e');
    }
    return [];
  }

  Future<bool> deleteTransaction(int id) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/transactions/$id'),
        headers: await _getHeaders(),
      );
      await _handleUnauthorized(response);

      if (response.statusCode == 200) {
        await _registerActivity();
        final data = json.decode(response.body);
        return data['status'] == true;
      }
    } catch (e) {
      _log('Error deleteTransaction: $e');
    }
    return false;
  }

  Future<SummaryModel?> getSummary() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/summary'),
        headers: await _getHeaders(),
      );
      await _handleUnauthorized(response);
      _log('GET /summary -> ${response.statusCode}');

      if (response.statusCode == 200) {
        await _registerActivity();
        final data = json.decode(response.body);
        if (data['status'] == true && data['data'] != null) {
          return SummaryModel.fromJson(data['data']);
        }
      }
    } catch (e) {
      _log('Error getSummary: $e');
    }
    return null;
  }

  Future<ChartResponseModel?> getChartData({
    String? period,
    String? startDate,
    String? endDate,
  }) async {
    try {
      final query = <String, String>{
        if (period != null && period.isNotEmpty) 'period': period,
        if (startDate != null && startDate.isNotEmpty) 'start_date': startDate,
        if (endDate != null && endDate.isNotEmpty) 'end_date': endDate,
      };
      final uri = Uri.parse(
        '$baseUrl/chart',
      ).replace(queryParameters: query.isEmpty ? null : query);

      final response = await http
          .get(uri, headers: await _getHeaders())
          .timeout(const Duration(seconds: 15));
      await _handleUnauthorized(response);
      _log('GET /chart -> ${response.statusCode}');

      if (response.statusCode == 200) {
        await _registerActivity();
        final data = json.decode(response.body);
        if (data['status'] == true && data['data'] != null) {
          return ChartResponseModel.fromJson(Map<String, dynamic>.from(data));
        }
      }
    } catch (e) {
      _log('Error getChartData: $e');
    }
    return null;
  }

  Future<List<CategoryModel>> getCategories() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/categories'),
        headers: await _getHeaders(),
      );
      await _handleUnauthorized(response);

      if (response.statusCode == 200) {
        await _registerActivity();
        final data = json.decode(response.body);
        if (data['status'] == true && data['data'] != null) {
          return (data['data'] as List)
              .map((item) => CategoryModel.fromJson(item))
              .toList();
        }
      }
    } catch (e) {
      _log('Error getCategories: $e');
    }
    return [];
  }

  Future<CategoryModel?> createCategory(CategoryModel category) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/categories'),
        headers: await _getHeaders(),
        body: json.encode({'name': category.name, 'type': category.type}),
      );
      await _handleUnauthorized(response);
      _log('POST /categories -> ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        await _registerActivity();
        final data = json.decode(response.body);
        if (data['status'] == true && data['data'] != null) {
          return CategoryModel.fromJson(data['data']);
        }
      }
    } catch (e) {
      _log('Error createCategory: $e');
    }
    return null;
  }

  Future<List<BudgetModel>> getBudgets() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/budgets'),
        headers: await _getHeaders(),
      );
      await _handleUnauthorized(response);

      if (response.statusCode == 200) {
        await _registerActivity();
        final data = json.decode(response.body);
        if (data is Map<String, dynamic> && data['data'] is List) {
          return (data['data'] as List)
              .whereType<Map<String, dynamic>>()
              .map((item) => BudgetModel.fromJson(item))
              .toList();
        }
        if (data is List) {
          return data
              .whereType<Map<String, dynamic>>()
              .map((item) => BudgetModel.fromJson(item))
              .toList();
        }
      }
    } catch (e) {
      _log('Error getBudgets: $e');
    }
    return [];
  }

  Future<BudgetModel?> saveBudget({
    required int categoryId,
    required double amount,
    required int month,
    required int year,
  }) async {
    _setError(null);
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/budgets'),
        headers: await _getHeaders(),
        body: json.encode({
          'category_id': categoryId,
          'amount': amount,
          'month': month,
          'year': year,
        }),
      );
      await _handleUnauthorized(response);
      _log('POST /budgets -> ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        await _registerActivity();
        final data = json.decode(response.body);
        if (data['status'] == true) {
          if (data['data'] is Map<String, dynamic>) {
            return BudgetModel.fromJson(data['data']);
          }
          return await _findBudgetSnapshot(
            categoryId: categoryId,
            month: month,
            year: year,
          );
        }
      }
      _setError(
        _extractErrorMessage(response.body) ??
            'Gagal menyimpan budget (${response.statusCode})',
      );
    } catch (e) {
      _setError('Error saveBudget: $e');
    }
    return null;
  }

  Future<BudgetModel?> updateBudget({
    required int id,
    required int categoryId,
    required double amount,
    required int month,
    required int year,
  }) async {
    _setError(null);
    try {
      final body = json.encode({
        'category_id': categoryId,
        'amount': amount,
        'month': month,
        'year': year,
      });
      var response = await http.put(
        Uri.parse('$baseUrl/budgets/$id'),
        headers: await _getHeaders(),
        body: body,
      );
      if (response.statusCode == 405) {
        response = await http.patch(
          Uri.parse('$baseUrl/budgets/$id'),
          headers: await _getHeaders(),
          body: body,
        );
      }
      if (response.statusCode == 405) {
        response = await http.post(
          Uri.parse('$baseUrl/budgets/$id'),
          headers: await _getHeaders(),
          body: json.encode({
            '_method': 'PUT',
            'category_id': categoryId,
            'amount': amount,
            'month': month,
            'year': year,
          }),
        );
      }
      await _handleUnauthorized(response);
      _log('PUT /budgets/$id -> ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        await _registerActivity();
        final data = json.decode(response.body);
        if (data['status'] == true) {
          if (data['data'] is Map<String, dynamic>) {
            return BudgetModel.fromJson(data['data']);
          }
          return BudgetModel(
            id: id,
            userId: 0,
            categoryId: categoryId,
            amount: amount.toString(),
            month: month,
            year: year,
            createdAt: '',
            updatedAt: '',
          );
        }
      }
      _setError(
        _extractErrorMessage(response.body) ??
            'Gagal memperbarui budget (${response.statusCode})',
      );
    } catch (e) {
      _setError('Error updateBudget: $e');
    }
    return null;
  }

  Future<bool> deleteBudget(int id) async {
    _setError(null);
    try {
      var response = await http.delete(
        Uri.parse('$baseUrl/budgets/$id'),
        headers: await _getHeaders(),
      );
      if (response.statusCode == 405) {
        response = await http.post(
          Uri.parse('$baseUrl/budgets/$id'),
          headers: await _getHeaders(),
          body: json.encode({'_method': 'DELETE'}),
        );
      }
      await _handleUnauthorized(response);
      _log('DELETE /budgets/$id -> ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 204) {
        await _registerActivity();
        if (response.body.trim().isEmpty) {
          return true;
        }
        final data = json.decode(response.body);
        return data['status'] == true;
      }
      _setError(
        _extractErrorMessage(response.body) ??
            'Gagal menghapus budget (${response.statusCode})',
      );
    } catch (e) {
      _setError('Error deleteBudget: $e');
    }
    return false;
  }

  Future<List<BudgetCheckModel>> checkBudgets() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/budgets/check'),
        headers: await _getHeaders(),
      );
      await _handleUnauthorized(response);
      _log('GET /budgets/check -> ${response.statusCode}');

      if (response.statusCode == 200) {
        await _registerActivity();
        final data = json.decode(response.body);
        if (data is Map<String, dynamic> && data['data'] is List) {
          return (data['data'] as List)
              .whereType<Map<String, dynamic>>()
              .map((item) => BudgetCheckModel.fromJson(item))
              .toList();
        }
      }
    } catch (e) {
      _log('Error checkBudgets: $e');
    }
    return [];
  }

  Future<StatisticsModel?> getStatistics({String? period}) async {
    try {
      var url = '$baseUrl/statistics';
      if (period != null) {
        url += '?period=$period';
      }

      final response = await http
          .get(Uri.parse(url), headers: await _getHeaders())
          .timeout(const Duration(seconds: 15));
      await _handleUnauthorized(response);
      _log('GET /statistics -> ${response.statusCode}');

      if (response.statusCode == 200) {
        await _registerActivity();
        final data = json.decode(response.body);
        if (data['status'] == true && data['data'] != null) {
          return StatisticsModel.fromJson(data['data']);
        }
      }
    } catch (e) {
      _log('Error getStatistics: $e');
    }
    return null;
  }

  Future<Map<String, dynamic>?> getProfile() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/profile'),
        headers: await _getHeaders(),
      );
      await _handleUnauthorized(response);
      _log('GET /profile -> ${response.statusCode}');

      if (response.statusCode == 200) {
        await _registerActivity();
        final data = json.decode(response.body);
        if (data['status'] == true && data['data'] is Map<String, dynamic>) {
          return _normalizeProfilePayload(
            Map<String, dynamic>.from(data['data']),
          );
        }
      }
    } catch (e) {
      _log('Error getProfile: $e');
    }
    return null;
  }

  Future<Map<String, dynamic>?> saveProfile(
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/profile'),
        headers: await _getHeaders(),
        body: json.encode(payload),
      );
      await _handleUnauthorized(response);
      _log('POST /profile -> ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        await _registerActivity();
        final data = json.decode(response.body);
        if (data['status'] == true && data['data'] is Map<String, dynamic>) {
          return _normalizeProfilePayload(
            Map<String, dynamic>.from(data['data']),
          );
        }
      }
    } catch (e) {
      _log('Error saveProfile: $e');
    }
    return null;
  }

  Future<Map<String, dynamic>?> uploadProfileAvatar(String filePath) async {
    try {
      final token = await storage.read(key: 'token');
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/profile/avatar'),
      );

      request.headers.addAll({
        'Accept': 'application/json',
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      });
      request.files.add(await http.MultipartFile.fromPath('avatar', filePath));

      final streamed = await request.send().timeout(
        const Duration(seconds: 30),
      );
      final response = await http.Response.fromStream(streamed);
      await _handleUnauthorized(response);
      _log('POST /profile/avatar -> ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        await _registerActivity();
        final data = json.decode(response.body);
        if (data['status'] == true && data['data'] is Map<String, dynamic>) {
          return _normalizeProfilePayload(
            Map<String, dynamic>.from(data['data']),
          );
        }
      }
    } on TimeoutException {
      _log('Upload avatar timeout');
    } on FileSystemException catch (e) {
      _log('Error reading avatar file: $e');
    } catch (e) {
      _log('Error uploadProfileAvatar: $e');
    }
    return null;
  }

  Future<Map<String, dynamic>?> deleteProfileAvatar() async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/profile/avatar'),
        headers: await _getHeaders(),
      );
      await _handleUnauthorized(response);
      _log('DELETE /profile/avatar -> ${response.statusCode}');

      if (response.statusCode == 200) {
        await _registerActivity();
        final data = json.decode(response.body);
        if (data['status'] == true && data['data'] is Map<String, dynamic>) {
          return _normalizeProfilePayload(
            Map<String, dynamic>.from(data['data']),
          );
        }
        if (data['status'] == true) {
          return <String, dynamic>{'avatar': '', 'avatar_url': ''};
        }
      }
    } catch (e) {
      _log('Error deleteProfileAvatar: $e');
    }
    return null;
  }
}
