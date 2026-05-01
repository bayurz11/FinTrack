import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/services.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../auth/pages/login_page.dart';
import '../../profile/pages/profile_page.dart';
import '../../../services/api_service.dart';
import '../../../models/chart_model.dart';
import '../../../models/transaction_model.dart';
import '../../../models/summary_model.dart';
import '../../../models/category_model.dart';
import '../../../models/ocr_status_model.dart';
import '../../../models/receipt_scan_model.dart';
import '../../../utils/app_settings.dart';
import '../../../utils/session_manager.dart';
import '../../statistics/pages/statistics_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final _scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();
  final storage = const FlutterSecureStorage();
  final ApiService _apiService = ApiService();

  // Filter variables
  String _chartPeriod = 'week';
  DateTime? _customStartDate;
  DateTime? _customEndDate;

  String name = "";
  String email = "";
  bool isLoading = true;
  bool isLoadingSummary = false;
  bool isLoadingTransactions = false;
  bool _isSubmitting = false;
  int _selectedIndex = 0;
  late PageController _pageController;

  SummaryModel? summary;
  List<TransactionModel> recentTransactions = [];
  List<ChartPointModel> chartPoints = [];
  List<CategoryModel> categories = [];
  ChartMetaTotals _chartTotals = const ChartMetaTotals(
    income: 0,
    expense: 0,
    balance: 0,
  );

  int _accountId = 0;
  bool _showBalance = true;
  bool _notificationsEnabled = true;

  final _amountController = TextEditingController();
  final _titleController = TextEditingController();
  final _noteController = TextEditingController();
  CategoryModel? _selectedCategory;
  String _selectedType = 'expense';
  DateTime _selectedDate = DateTime.now();

  final _categoryNameController = TextEditingController();
  String _categoryType = 'expense';

  final _currencyFormatter = NumberFormat('#,##0', 'id_ID');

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

  Color _fieldFillColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF162238)
      : Colors.grey.shade50;

  Color _fieldBorderColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF25324A)
      : Colors.grey.shade300;

  List<BoxShadow> _panelShadow(BuildContext context) => [
    BoxShadow(
      color: Colors.black.withOpacity(
        Theme.of(context).brightness == Brightness.dark ? 0.22 : 0.05,
      ),
      blurRadius: 10,
      offset: const Offset(0, 4),
    ),
  ];

  InputDecoration _sheetInputDecoration(
    BuildContext context, {
    required String labelText,
    String? hintText,
    String? prefixText,
    Widget? prefixIcon,
  }) {
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      prefixText: prefixText,
      prefixIcon: prefixIcon,
      filled: true,
      fillColor: _fieldFillColor(context),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: _fieldBorderColor(context)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: _fieldBorderColor(context)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF2962FF), width: 2),
      ),
    );
  }

  void _log(String message) {
    if (kDebugMode) {
      debugPrint(message);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppSettings.instance.addListener(_handleAppSettingsChanged);
    _pageController = PageController(initialPage: _selectedIndex);

    // Set default custom date untuk month
    final now = DateTime.now();
    _customStartDate = now.subtract(const Duration(days: 29));
    _customEndDate = now;

    _initializeSecureSession();
    _setSystemUIOverlay();
    _amountController.addListener(_formatAmountInput);
    _notificationsEnabled = AppSettings.instance.notificationsEnabled;
  }

  @override
  void dispose() {
    AppSettings.instance.removeListener(_handleAppSettingsChanged);
    _amountController.removeListener(_formatAmountInput);
    _amountController.dispose();
    _titleController.dispose();
    _noteController.dispose();
    _categoryNameController.dispose();
    _pageController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _handleAppSettingsChanged() {
    if (!mounted) {
      return;
    }
    setState(() {
      _notificationsEnabled = AppSettings.instance.notificationsEnabled;
    });
  }

  Future<void> _initializeSecureSession() async {
    final isSessionValid = await SessionManager.isSessionValid();
    if (!mounted) {
      return;
    }

    if (!isSessionValid) {
      await _redirectToLogin();
      return;
    }

    await SessionManager.updateLastActivity();
    await _loadAllData();
  }

  Future<void> _redirectToLogin() async {
    await SessionManager.clearSession();
    if (!mounted) {
      return;
    }

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _validateSessionOnResume();
    }
  }

  Future<void> _validateSessionOnResume() async {
    await SessionManager.logoutIfExpired(context);
    if (!mounted) {
      return;
    }
    final serverSessionValid = await _apiService.validateCurrentSession();
    if (!mounted) {
      return;
    }
    if (!serverSessionValid) {
      await _redirectToLogin();
    }
  }

  // ✅ PERBAIKAN: Format amount input dengan benar (FIXED)
  void _formatAmountInput() {
    // Hapus listener sementara untuk menghindari infinite loop
    _amountController.removeListener(_formatAmountInput);

    String text = _amountController.text.replaceAll('.', '');
    if (text.isEmpty) {
      _amountController.addListener(_formatAmountInput);
      return;
    }

    // Parse sebagai integer
    final value = int.tryParse(text);
    if (value != null) {
      // Format dengan pemisah ribuan
      final formatted = _currencyFormatter.format(value);

      // Hanya update jika berbeda
      if (_amountController.text != formatted) {
        final selection = TextSelection.collapsed(offset: formatted.length);
        _amountController.value = TextEditingValue(
          text: formatted,
          selection: selection,
        );
      }
    }

    // Kembalikan listener
    _amountController.addListener(_formatAmountInput);
  }

  // ✅ PERBAIKAN: Parse amount dengan benar (FIXED)
  double? _parseAmount(String formatted) {
    if (formatted.isEmpty) return null;
    // Hapus SEMUA karakter non-digit (termasuk titik, koma, dan spasi)
    final cleaned = formatted.replaceAll(RegExp(r'[^\d]'), '');
    if (cleaned.isEmpty) return null;
    // Parse sebagai integer
    final amount = int.tryParse(cleaned);
    if (amount == null || amount <= 0) return null;
    // Kembalikan sebagai double
    return amount.toDouble();
  }

  Future<ImageSource?> _pickReceiptImageSource() async {
    return showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: _panelColor(context),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: _fieldBorderColor(context),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Scan Struk',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: _titleColor(context),
              ),
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(
                'Pilih dari Galeri',
                style: TextStyle(color: _titleColor(context)),
              ),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(
                'Ambil dari Kamera',
                style: TextStyle(color: _titleColor(context)),
              ),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
  }

  void _applyReceiptDraft(ReceiptScanResult result) {
    final draft = result.transaction ?? result.draft;
    final normalizedType = draft.type.toLowerCase() == 'income'
        ? 'income'
        : 'expense';

    _selectedType = normalizedType;

    final categoryById = draft.categoryId == null
        ? null
        : categories.where((item) => item.id == draft.categoryId).firstOrNull;
    final categoryByName = draft.categoryName.trim().isEmpty
        ? null
        : categories
              .where((item) => item.type == normalizedType)
              .where(
                (item) =>
                    item.name.toLowerCase() ==
                    draft.categoryName.trim().toLowerCase(),
              )
              .firstOrNull;
    _selectedCategory = categoryById ?? categoryByName;

    if (draft.title.trim().isNotEmpty) {
      _titleController.text = draft.title.trim();
    } else if (result.receipt.merchantName.trim().isNotEmpty) {
      _titleController.text = 'Belanja ${result.receipt.merchantName.trim()}';
    }

    final scannedAmount = draft.amount > 0
        ? draft.amount
        : result.receipt.totalAmount;
    if (scannedAmount > 0) {
      _amountController.text = _currencyFormatter.format(scannedAmount.round());
    }

    if (draft.note.trim().isNotEmpty) {
      _noteController.text = draft.note.trim();
    } else if (result.receipt.rawText.trim().isNotEmpty) {
      _noteController.text = result.receipt.rawText.trim();
    }

    final scannedDate = draft.date.trim().isNotEmpty
        ? draft.date.trim()
        : result.receipt.transactionDate.trim();
    if (scannedDate.isNotEmpty) {
      final parsedDate = DateTime.tryParse(scannedDate);
      if (parsedDate != null) {
        _selectedDate = parsedDate;
      }
    }
  }

  String _formatOcrMode(String mode) {
    switch (mode.trim().toLowerCase()) {
      case 'openai':
        return 'OpenAI OCR';
      case 'local':
        return 'OCR Lokal';
      default:
        return mode.isEmpty ? 'Tidak diketahui' : mode;
    }
  }

  String _sanitizeInput(String input) {
    return input
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#x27;')
        .replaceAll('/', '&#x2F;')
        .trim();
  }

  Future<void> _loadAllData() async {
    await SessionManager.updateLastActivity();
    await loadUser();
    await _loadAccountId();
    await Future.wait([
      _loadSummary(),
      _loadChartData(),
      _loadRecentTransactions(),
      _loadCategories(),
    ]);
    if (mounted) setState(() {});
  }

  Future<void> _refreshTransactionData() async {
    await Future.wait([
      _loadSummary(),
      _loadChartData(),
      _loadRecentTransactions(),
    ]);
    if (mounted) {
      setState(() {});
    }
  }

  void _applyTransactionLocally(TransactionModel transaction) {
    final amount = transaction.amountAsDouble;
    final currentSummary = summary;

    setState(() {
      if (currentSummary != null) {
        final currentIncome = currentSummary.income ?? 0;
        final currentExpense = currentSummary.expense ?? 0;
        final isIncome = transaction.type.toLowerCase() == 'income';

        summary = SummaryModel(
          income: isIncome ? currentIncome + amount : currentIncome,
          expense: isIncome ? currentExpense : currentExpense + amount,
          balance: isIncome
              ? currentSummary.balance + amount
              : currentSummary.balance - amount,
        );
      }

      recentTransactions = [
        transaction,
        ...recentTransactions.where((item) => item.id != transaction.id),
      ].take(5).toList();
    });
  }

  void _removeTransactionLocally(TransactionModel transaction) {
    final amount = transaction.amountAsDouble;
    final currentSummary = summary;

    setState(() {
      if (currentSummary != null) {
        final currentIncome = currentSummary.income ?? 0;
        final currentExpense = currentSummary.expense ?? 0;
        final isIncome = transaction.type.toLowerCase() == 'income';

        summary = SummaryModel(
          income: isIncome
              ? (currentIncome - amount).clamp(0, double.infinity)
              : currentIncome,
          expense: isIncome
              ? currentExpense
              : (currentExpense - amount).clamp(0, double.infinity),
          balance: isIncome
              ? currentSummary.balance - amount
              : currentSummary.balance + amount,
        );
      }

      recentTransactions.removeWhere((item) => item.id == transaction.id);
    });
  }

  Future<void> _loadAccountId() async {
    try {
      String? storedAccountId = await storage.read(key: "account_id");
      if (storedAccountId != null && storedAccountId.isNotEmpty) {
        _accountId = int.tryParse(storedAccountId) ?? 0;
      }

      final accounts = await _apiService.getUserAccounts();
      if (accounts != null && accounts.isNotEmpty) {
        _accountId = accounts.first['id'];
        await storage.write(key: 'account_id', value: _accountId.toString());
      } else {
        _accountId = 0;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _showCreateAccountDialog();
        });
      }
    } catch (e) {
      _accountId = 0;
    }
  }

  Future<void> _loadSummary() async {
    setState(() => isLoadingSummary = true);
    try {
      final results = await Future.wait([
        _apiService.getSummary(),
        _apiService.getAccountsOverview(),
      ]);
      final data = results[0] as SummaryModel?;
      final accountsOverview = results[1] as Map<String, dynamic>?;
      final totalBalance = (accountsOverview?['total_balance'] as num?)
          ?.toDouble();

      setState(() {
        summary = data != null
            ? SummaryModel(
                income: data.income,
                expense: data.expense,
                balance: totalBalance ?? data.balance,
              )
            : SummaryModel(
                income: null,
                expense: null,
                balance: totalBalance ?? 0,
              );
        isLoadingSummary = false;
        isLoading = false;
      });
    } catch (e) {
      setState(() {
        isLoadingSummary = false;
        isLoading = false;
      });
      _showSnackBar('Gagal memuat data summary', isError: true);
    }
  }

  Future<void> _loadChartData() async {
    try {
      final now = DateTime.now();
      DateTime? startDate;
      DateTime? endDate;

      switch (_chartPeriod) {
        case 'day':
          startDate = DateTime(now.year, now.month, now.day);
          endDate = startDate;
          break;
        case 'week':
          startDate = DateTime(
            now.year,
            now.month,
            now.day,
          ).subtract(const Duration(days: 6));
          endDate = DateTime(now.year, now.month, now.day);
          break;
        case 'month':
          startDate = DateTime(
            now.year,
            now.month,
            now.day,
          ).subtract(const Duration(days: 29));
          endDate = DateTime(now.year, now.month, now.day);
          break;
        case 'custom':
          startDate = _customStartDate;
          endDate = _customEndDate;
          break;
      }

      final chartResponse = await _apiService.getChartData(
        period: _chartPeriod,
        startDate: startDate == null
            ? null
            : DateFormat('yyyy-MM-dd').format(startDate),
        endDate: endDate == null
            ? null
            : DateFormat('yyyy-MM-dd').format(endDate),
      );

      _log(
        'Loaded ${chartResponse?.data.length ?? 0} chart points for $_chartPeriod',
      );
      setState(() {
        chartPoints = chartResponse?.data ?? [];
        _chartTotals =
            chartResponse?.totals ??
            const ChartMetaTotals(income: 0, expense: 0, balance: 0);
      });
    } catch (e) {
      _log('Error loading chart: $e');
      setState(() {
        chartPoints = [];
        _chartTotals = const ChartMetaTotals(income: 0, expense: 0, balance: 0);
      });
    }
  }

  Future<void> _loadRecentTransactions() async {
    setState(() => isLoadingTransactions = true);
    try {
      final data = await _apiService.getTransactions();
      setState(() {
        recentTransactions = data.take(5).toList();
        isLoadingTransactions = false;
      });
    } catch (e) {
      setState(() => isLoadingTransactions = false);
    }
  }

  Future<void> _loadCategories() async {
    try {
      final data = await _apiService.getCategories();
      setState(() => categories = data);
    } catch (e) {}
  }

  void _setSystemUIOverlay() {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
    );
  }

  Future<void> loadUser() async {
    try {
      String? storedName = await storage.read(key: "name");
      String? storedEmail = await storage.read(key: "email");
      setState(() {
        name = storedName ?? "User";
        email = storedEmail ?? "-";
      });

      final userData = await _apiService.getUser();
      if (userData != null) {
        if (userData['name'] != null) {
          await storage.write(key: 'name', value: userData['name']);
          setState(() => name = userData['name']);
        }
        if (userData['email'] != null) {
          await storage.write(key: 'email', value: userData['email']);
          setState(() => email = userData['email']);
        }
      } else {
        await _redirectToLogin();
      }
    } catch (e) {
      setState(() {
        name = "User";
        email = "-";
      });
    }
  }

  Future<void> handleLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Konfirmasi Logout',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const Text('Apakah Anda yakin ingin keluar?'),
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
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Logout',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );

    if (shouldLogout == true && mounted) {
      await SessionManager.clearSession();
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
        (route) => false,
      );
    }
  }

  void _onNavBarTap(int index) {
    SessionManager.updateLastActivity();
    setState(() => _selectedIndex = index);
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  String _formatCurrency(double? amount) {
    if (amount == null) return 'Rp 0';
    final formatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    return formatter.format(amount);
  }

  String _getDisplayBalance() {
    if (summary == null) return 'Rp 0';
    if (_showBalance) return _formatCurrency(summary!.balance);
    return 'Rp •••••••';
  }

  String _getDisplayAmount(double? amount) {
    if (!_showBalance) return 'Rp •••••••';
    return _formatCurrency(amount);
  }

  String _formatCompact(double value) {
    if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(1)}jt';
    if (value >= 1000) return '${(value / 1000).toStringAsFixed(0)}rb';
    return value.toStringAsFixed(0);
  }

  String _formatDate(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterday = today.subtract(const Duration(days: 1));
      final dateOnly = DateTime(date.year, date.month, date.day);
      if (dateOnly == today) return 'Hari ini';
      if (dateOnly == yesterday) return 'Kemarin';
      try {
        return DateFormat('dd MMM yyyy', 'id_ID').format(date);
      } catch (e) {
        return '${date.day}/${date.month}/${date.year}';
      }
    } catch (e) {
      return dateStr;
    }
  }

  Widget _buildHomeContent() {
    return RefreshIndicator(
      onRefresh: _loadAllData,
      color: const Color(0xFF2962FF),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Balance Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF2962FF), Color(0xFF5C8DFF)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF2962FF).withOpacity(0.3),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Total Balance",
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            isLoadingSummary ? "..." : _getDisplayBalance(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      GestureDetector(
                        onTap: () =>
                            setState(() => _showBalance = !_showBalance),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            _showBalance
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: _summaryCard(
                          "Pemasukan",
                          _getDisplayAmount(summary?.income),
                          Icons.arrow_downward,
                          Colors.green,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _summaryCard(
                          "Pengeluaran",
                          _getDisplayAmount(summary?.expense),
                          Icons.arrow_upward,
                          Colors.red,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Quick Actions
            Text(
              "Aksi Cepat",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: _titleColor(context),
              ),
            ),
            const SizedBox(height: 16),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _quickAction(
                    Icons.add_circle_outline,
                    "Tambah",
                    const Color(0xFF2962FF),
                    onTap: _showAddTransactionDialog,
                  ),
                  const SizedBox(width: 8),
                  _quickAction(
                    Icons.category_outlined,
                    "Kategori",
                    const Color(0xFF6C63FF),
                    onTap: _showAddCategoryDialog,
                  ),
                  const SizedBox(width: 8),
                  _quickAction(
                    Icons.send_outlined,
                    "Transfer",
                    const Color(0xFF00BFA5),
                    onTap: () =>
                        _showSnackBar('Fitur Transfer akan segera hadir'),
                  ),
                  const SizedBox(width: 8),
                  _quickAction(
                    Icons.qr_code_scanner,
                    "Scan QR",
                    const Color(0xFFFF6B6B),
                    onTap: () =>
                        _showSnackBar('Fitur Scan QR akan segera hadir'),
                  ),
                  const SizedBox(width: 8),
                  _quickAction(
                    Icons.receipt_outlined,
                    "Tagihan",
                    const Color(0xFFFF9800),
                    onTap: () =>
                        _showSnackBar('Fitur Tagihan akan segera hadir'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Chart Container
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _panelColor(context),
                borderRadius: BorderRadius.circular(20),
                boxShadow: _panelShadow(context),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "Analisis Keuangan",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: _titleColor(context),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.refresh,
                          size: 20,
                          color: Color(0xFF2962FF),
                        ),
                        onPressed: () async {
                          await _loadChartData();
                          _showSnackBar('Data diperbarui');
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildChart(),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Recent Transactions
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Transaksi Terbaru",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: _titleColor(context),
                  ),
                ),
                TextButton(
                  onPressed: () => _onNavBarTap(2),
                  child: const Text(
                    "Lihat Semua",
                    style: TextStyle(
                      color: Color(0xFF2962FF),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (isLoadingTransactions)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(color: Color(0xFF2962FF)),
                ),
              )
            else if (recentTransactions.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Icon(
                        Icons.receipt_long,
                        size: 48,
                        color: _mutedColor(context),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Belum ada transaksi',
                        style: TextStyle(
                          color: _mutedColor(context),
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _showAddTransactionDialog,
                        child: const Text(
                          'Tambah Transaksi',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              ..._buildRecentTransactions(),
            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }

  // ==================== CHART WIDGETS ====================

  Widget _buildChartPeriodSelector() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _softSurfaceColor(context),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Wrap(
        spacing: 4,
        children: [
          _periodChip('Harian', 'day', Icons.today),
          _periodChip('Mingguan', 'week', Icons.calendar_view_week),
          _periodChip('Bulanan', 'month', Icons.calendar_month),
          _periodChip('Custom', 'custom', Icons.date_range),
        ],
      ),
    );
  }

  Widget _periodChip(String label, String period, IconData icon) {
    final isSelected = _chartPeriod == period;
    return GestureDetector(
      onTap: () async {
        if (period == 'custom') {
          await _showDateRangePicker();
        } else {
          setState(() {
            _chartPeriod = period;
            _customStartDate = null;
            _customEndDate = null;
          });
          await _loadChartData();
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF2962FF) : Colors.transparent,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? Colors.white : _mutedColor(context),
            ),
            if (isSelected) ...[
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? Colors.white : _mutedColor(context),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _showDateRangePicker() async {
    final now = DateTime.now();
    final initialStart =
        _customStartDate ?? now.subtract(const Duration(days: 29));
    final initialEnd = _customEndDate ?? now;

    final result = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now,
      initialDateRange: DateTimeRange(start: initialStart, end: initialEnd),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(primary: Color(0xFF2962FF)),
          ),
          child: child!,
        );
      },
    );

    if (result != null) {
      setState(() {
        _chartPeriod = 'custom';
        _customStartDate = result.start;
        _customEndDate = result.end;
      });
      await _loadChartData();
      _showSnackBar(
        'Filter diterapkan: ${DateFormat('dd MMM').format(result.start)} - ${DateFormat('dd MMM').format(result.end)}',
      );
    }
  }

  Widget _buildDateRangeDisplay() {
    if (_customStartDate == null || _customEndDate == null) {
      return const SizedBox.shrink();
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF2962FF).withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.date_range, size: 16, color: Color(0xFF2962FF)),
          const SizedBox(width: 8),
          Text(
            '${DateFormat('dd MMM yyyy').format(_customStartDate!)} - ${DateFormat('dd MMM yyyy').format(_customEndDate!)}',
            style: const TextStyle(
              color: Color(0xFF2962FF),
              fontWeight: FontWeight.w500,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChartSummary(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: _mutedColor(context)),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildChart() {
    if (chartPoints.isEmpty) {
      return SizedBox(
        height: 200,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.show_chart, size: 48, color: _mutedColor(context)),
              const SizedBox(height: 12),
              Text(
                'Belum ada data chart',
                style: TextStyle(color: _mutedColor(context)),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _showAddTransactionDialog,
                child: const Text('Tambah Transaksi'),
              ),
            ],
          ),
        ),
      );
    }

    final dateLabels = chartPoints
        .map((point) => point.date.isNotEmpty ? point.date : point.label)
        .toList();
    final incomeData = chartPoints.map((point) => point.income).toList();
    final expenseData = chartPoints.map((point) => point.expense).toList();

    final allValues = <double>[...incomeData, ...expenseData];
    double maxValue = allValues.isNotEmpty
        ? allValues.reduce((a, b) => a > b ? a : b)
        : 1.0;
    final maxY = maxValue == 0 ? 1.0 : maxValue * 1.2;

    final totalIncome = _chartTotals.income;
    final totalExpense = _chartTotals.expense;
    final selisih = _chartTotals.balance;

    return Column(
      children: [
        _buildChartPeriodSelector(),
        const SizedBox(height: 16),
        if (_chartPeriod == 'custom') _buildDateRangeDisplay(),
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
                        fontSize: 12,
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
                    reservedSize: 40,
                    getTitlesWidget: (value, meta) {
                      final index = value.toInt();
                      if (index >= 0 && index < dateLabels.length) {
                        final date = DateTime.tryParse(dateLabels[index]);
                        return Text(
                          date != null
                              ? DateFormat('d/M').format(date)
                              : chartPoints[index].label,
                          style: TextStyle(
                            color: _mutedColor(context),
                            fontSize: 10,
                          ),
                        );
                      }
                      return const Text('');
                    },
                  ),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 50,
                    interval: maxY / 5,
                    getTitlesWidget: (value, meta) => Text(
                      _formatCompact(value),
                      style: TextStyle(
                        color: _mutedColor(context),
                        fontSize: 11,
                      ),
                    ),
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
              barGroups: List.generate(dateLabels.length, (index) {
                return BarChartGroupData(
                  x: index,
                  barRods: [
                    BarChartRodData(
                      toY: incomeData[index],
                      color: const Color(0xFF00BFA5),
                      width: _chartPeriod == 'day' || _chartPeriod == 'custom'
                          ? 6
                          : 10,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(4),
                        topRight: Radius.circular(4),
                      ),
                    ),
                    BarChartRodData(
                      toY: expenseData[index],
                      color: const Color(0xFFFF6B6B),
                      width: _chartPeriod == 'day' || _chartPeriod == 'custom'
                          ? 6
                          : 10,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(4),
                        topRight: Radius.circular(4),
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _buildChartSummary(
              'Total Masuk',
              _formatCurrency(totalIncome),
              Colors.green,
            ),
            _buildChartSummary(
              'Total Keluar',
              _formatCurrency(totalExpense),
              Colors.red,
            ),
            _buildChartSummary(
              'Selisih',
              _formatCurrency(selisih),
              const Color(0xFF2962FF),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _legendItem("Pemasukan", const Color(0xFF00BFA5)),
            const SizedBox(width: 24),
            _legendItem("Pengeluaran", const Color(0xFFFF6B6B)),
          ],
        ),
      ],
    );
  }

  // ==================== RECENT TRANSACTIONS ====================

  List<Widget> _buildRecentTransactions() {
    return recentTransactions.map((transaction) {
      final isIncome = transaction.type.toLowerCase() == 'income';
      final category = categories.firstWhere(
        (c) => c.id == transaction.categoryId,
        orElse: () => CategoryModel(
          id: 0,
          userId: 0,
          name: 'Lainnya',
          type: transaction.type,
          createdAt: '',
          updatedAt: '',
        ),
      );

      IconData getCategoryIcon() {
        final name = category.name.toLowerCase();
        if (name.contains('makan')) return Icons.restaurant_outlined;
        if (name.contains('belanja')) return Icons.shopping_bag_outlined;
        if (name.contains('transport')) return Icons.directions_car_outlined;
        if (name.contains('gaji')) return Icons.payments_outlined;
        return isIncome ? Icons.trending_up : Icons.trending_down;
      }

      Color getCategoryColor() {
        if (isIncome) return Colors.green;
        final name = category.name.toLowerCase();
        if (name.contains('makan')) return Colors.orange;
        if (name.contains('belanja')) return Colors.purple;
        if (name.contains('transport')) return Colors.blue;
        return Colors.grey;
      }

      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _panelColor(context),
          borderRadius: BorderRadius.circular(16),
          boxShadow: _panelShadow(context),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: getCategoryColor().withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                getCategoryIcon(),
                color: getCategoryColor(),
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    transaction.title,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: _titleColor(context),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _formatDate(transaction.date),
                    style: TextStyle(fontSize: 12, color: _mutedColor(context)),
                  ),
                ],
              ),
            ),
            Text(
              _showBalance
                  ? '${isIncome ? '+' : '-'}${_formatCurrency(transaction.amountAsDouble)}'
                  : '••••••',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: isIncome ? Colors.green : Colors.red,
                fontSize: 15,
              ),
            ),
          ],
        ),
      );
    }).toList();
  }

  // ==================== DIALOGS ====================

  void _showAddCategoryDialog() {
    _categoryNameController.clear();
    _categoryType = 'expense';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          decoration: BoxDecoration(
            color: _panelColor(context),
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: _fieldBorderColor(context),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Tambah Kategori',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: _titleColor(context),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _typeButton(
                        'Pengeluaran',
                        _categoryType == 'expense',
                        Colors.red,
                        () => setModalState(() => _categoryType = 'expense'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _typeButton(
                        'Pemasukan',
                        _categoryType == 'income',
                        Colors.green,
                        () => setModalState(() => _categoryType = 'income'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _categoryNameController,
                  style: TextStyle(color: _titleColor(context)),
                  decoration: _sheetInputDecoration(
                    context,
                    labelText: 'Nama Kategori',
                    hintText: 'Contoh: Makanan, Transportasi',
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () async {
                      if (_categoryNameController.text.trim().isEmpty) {
                        _showSnackBar(
                          'Nama kategori tidak boleh kosong',
                          isError: true,
                        );
                        return;
                      }
                      Navigator.of(context).pop();
                      final category = CategoryModel(
                        id: 0,
                        userId: 0,
                        name: _sanitizeInput(_categoryNameController.text),
                        type: _categoryType,
                        createdAt: '',
                        updatedAt: '',
                      );
                      final result = await _apiService.createCategory(category);
                      result != null
                          ? _showSnackBar('Kategori berhasil ditambahkan')
                          : _showSnackBar(
                              'Gagal menambahkan kategori',
                              isError: true,
                            );
                      if (result != null) await _loadCategories();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2962FF),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Simpan Kategori',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showCreateAccountDialog() {
    final accountNameController = TextEditingController();
    bool isCreating = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      enableDrag: true,
      builder: (bottomSheetContext) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          decoration: BoxDecoration(
            color: _panelColor(context),
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _fieldBorderColor(context),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Buat Akun',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: _titleColor(context),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Anda belum memiliki akun. Silakan buat akun terlebih dahulu.',
                style: TextStyle(fontSize: 14, color: _mutedColor(context)),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: accountNameController,
                enabled: !isCreating,
                style: TextStyle(color: _titleColor(context)),
                decoration: _sheetInputDecoration(
                  context,
                  labelText: 'Nama Akun',
                  hintText: 'Contoh: Akun Utama, BCA, Cash',
                  prefixIcon: const Icon(
                    Icons.account_balance_wallet,
                    color: Color(0xFF2962FF),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: isCreating
                      ? null
                      : () async {
                          if (accountNameController.text.trim().isEmpty) {
                            _showSnackBar(
                              'Nama akun tidak boleh kosong',
                              isError: true,
                            );
                            return;
                          }
                          setModalState(() => isCreating = true);
                          final accountName = accountNameController.text.trim();
                          Navigator.of(bottomSheetContext).pop();
                          if (!mounted) {
                            setModalState(() => isCreating = false);
                            return;
                          }

                          showDialog(
                            context: context,
                            barrierDismissible: false,
                            builder: (dialogContext) => const Center(
                              child: CircularProgressIndicator(
                                color: Color(0xFF2962FF),
                              ),
                            ),
                          );

                          try {
                            final newAccount = await _apiService.createAccount(
                              _sanitizeInput(accountName),
                            );
                            if (mounted) Navigator.of(context).pop();

                            if (newAccount != null &&
                                newAccount['id'] != null) {
                              _accountId = newAccount['id'];
                              await storage.write(
                                key: 'account_id',
                                value: _accountId.toString(),
                              );
                              _showSnackBar('Akun berhasil dibuat');
                              await _loadAllData();
                            } else {
                              _showSnackBar(
                                'Gagal membuat akun',
                                isError: true,
                              );
                            }
                          } catch (e) {
                            if (mounted) Navigator.of(context).pop();
                            _showSnackBar('Gagal membuat akun', isError: true);
                          } finally {
                            setModalState(() => isCreating = false);
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2962FF),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: isCreating
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'Buat Akun',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  // ✅ PERBAIKAN: Method _showAddTransactionDialog (FIXED - Loading tidak berhenti)
  void _showAddTransactionDialog() {
    _amountController.clear();
    _titleController.clear();
    _noteController.clear();
    _selectedType = 'expense';
    _selectedCategory = categories
        .where((c) => c.type == 'expense')
        .firstOrNull;
    _selectedDate = DateTime.now();

    // Reset state submitting
    _isSubmitting = false;
    bool isScanningReceipt = false;
    bool isCheckingOcrStatus = true;
    String? scanReviewMessage;
    String? scanSummary;
    List<String> scanMissingFields = [];
    OcrStatusModel? ocrStatus;
    String? ocrStatusError;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      enableDrag: true,
      builder: (bottomSheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            if (isCheckingOcrStatus) {
              isCheckingOcrStatus = false;
              WidgetsBinding.instance.addPostFrameCallback((_) async {
                final status = await _apiService.getOcrStatus();
                if (!mounted) {
                  return;
                }
                setModalState(() {
                  ocrStatus = status;
                  ocrStatusError = status == null
                      ? _apiService.lastErrorMessage ??
                            'Status OCR tidak tersedia'
                      : null;
                });
              });
            }

            Future<void> handleReceiptScan() async {
              if (ocrStatus?.available == false) {
                _showSnackBar(
                  'OCR belum tersedia. Periksa konfigurasi server OCR.',
                  isError: true,
                );
                return;
              }

              final source = await _pickReceiptImageSource();
              if (source == null || !mounted) {
                return;
              }

              final picker = ImagePicker();
              final file = await picker.pickImage(
                source: source,
                imageQuality: 85,
                maxWidth: 1800,
              );

              if (file == null || !mounted) {
                return;
              }

              setModalState(() => isScanningReceipt = true);
              final result = await _apiService.scanReceipt(file.path);
              if (!mounted) {
                return;
              }

              setModalState(() => isScanningReceipt = false);

              if (result == null) {
                _showSnackBar(
                  _apiService.lastErrorMessage ?? 'Gagal memindai struk',
                  isError: true,
                );
                return;
              }

              setModalState(() {
                _applyReceiptDraft(result);
                scanReviewMessage = result.needsReview
                    ? 'Hasil scan perlu ditinjau sebelum disimpan.'
                    : (result.validation.canSubmit
                          ? 'Hasil scan siap disimpan.'
                          : 'Lengkapi data hasil scan sebelum disimpan.');
                scanMissingFields = result.missingFields;
                final merchant = result.receipt.merchantName.trim();
                final confidence = (result.receipt.confidence * 100).clamp(
                  0,
                  100,
                );
                final transactionAmount = result.transaction?.amount ?? 0;
                final amount = transactionAmount > 0
                    ? transactionAmount
                    : (result.draft.amount > 0
                          ? result.draft.amount
                          : result.receipt.totalAmount);
                final amountText = amount > 0 ? _formatCurrency(amount) : null;
                scanSummary = merchant.isEmpty
                    ? 'Struk dipindai'
                    : amountText == null
                    ? '$merchant • ${confidence.toStringAsFixed(0)}%'
                    : '$merchant • $amountText • ${confidence.toStringAsFixed(0)}%';
              });

              _showSnackBar(result.message);
            }

            return DraggableScrollableSheet(
              initialChildSize: 0.85,
              minChildSize: 0.5,
              maxChildSize: 0.95,
              builder: (context, scrollController) {
                return Container(
                  decoration: BoxDecoration(
                    color: _panelColor(context),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(20),
                    ),
                  ),
                  child: SingleChildScrollView(
                    controller: scrollController,
                    padding: EdgeInsets.only(
                      left: 20,
                      right: 20,
                      top: 20,
                      bottom: MediaQuery.of(context).viewInsets.bottom + 20,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: _fieldBorderColor(context),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Tambah Transaksi',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: _titleColor(context),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: _softSurfaceColor(context),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _fieldBorderColor(context),
                            ),
                          ),
                          child: ocrStatus == null
                              ? Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Status OCR',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: _titleColor(context),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      ocrStatusError ?? 'Memuat status OCR...',
                                      style: TextStyle(
                                        color: _mutedColor(context),
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                )
                              : Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            'Status OCR',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              color: _titleColor(context),
                                            ),
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: ocrStatus!.available
                                                ? Colors.green.withOpacity(0.12)
                                                : Colors.red.withOpacity(0.12),
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                          ),
                                          child: Text(
                                            ocrStatus!.available
                                                ? 'Tersedia'
                                                : 'Tidak aktif',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: ocrStatus!.available
                                                  ? Colors.green
                                                  : Colors.red,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Mode: ${_formatOcrMode(ocrStatus!.mode)}',
                                      style: TextStyle(
                                        color: _mutedColor(context),
                                        fontSize: 13,
                                      ),
                                    ),
                                    if (ocrStatus!.mode.toLowerCase() ==
                                        'openai')
                                      Text(
                                        'Model: ${ocrStatus!.openai.model.isEmpty ? '-' : ocrStatus!.openai.model}',
                                        style: TextStyle(
                                          color: _mutedColor(context),
                                          fontSize: 13,
                                        ),
                                      ),
                                    if (ocrStatus!.mode.toLowerCase() ==
                                        'local')
                                      Text(
                                        'Runner: ${ocrStatus!.local.runnerAvailable ? 'Siap' : 'Tidak siap'}',
                                        style: TextStyle(
                                          color: _mutedColor(context),
                                          fontSize: 13,
                                        ),
                                      ),
                                  ],
                                ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed:
                                isScanningReceipt ||
                                    ocrStatus == null ||
                                    ocrStatus?.available == false
                                ? null
                                : handleReceiptScan,
                            icon: isScanningReceipt
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.receipt_long_outlined),
                            label: Text(
                              isScanningReceipt
                                  ? 'Memindai Struk...'
                                  : 'Scan Struk',
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF2962FF),
                              side: const BorderSide(color: Color(0xFF2962FF)),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        if (scanSummary != null ||
                            scanReviewMessage != null ||
                            scanMissingFields.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: _softSurfaceColor(context),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _fieldBorderColor(context),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (scanSummary != null)
                                  Text(
                                    scanSummary!,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: _titleColor(context),
                                    ),
                                  ),
                                if (scanReviewMessage != null) ...[
                                  if (scanSummary != null)
                                    const SizedBox(height: 6),
                                  Text(
                                    scanReviewMessage!,
                                    style: TextStyle(
                                      color: _mutedColor(context),
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                                if (scanMissingFields.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    'Perlu dicek: ${scanMissingFields.join(', ')}',
                                    style: const TextStyle(
                                      color: Colors.orange,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: _typeButton(
                                'Pengeluaran',
                                _selectedType == 'expense',
                                Colors.red,
                                () {
                                  setModalState(() {
                                    _selectedType = 'expense';
                                    _selectedCategory = categories
                                        .where((c) => c.type == 'expense')
                                        .firstOrNull;
                                  });
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _typeButton(
                                'Pemasukan',
                                _selectedType == 'income',
                                Colors.green,
                                () {
                                  setModalState(() {
                                    _selectedType = 'income';
                                    _selectedCategory = categories
                                        .where((c) => c.type == 'income')
                                        .firstOrNull;
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        TextField(
                          controller: _amountController,
                          style: TextStyle(color: _titleColor(context)),
                          decoration: _sheetInputDecoration(
                            context,
                            labelText: 'Jumlah',
                            hintText: 'Contoh: 100000',
                            prefixText: 'Rp ',
                          ),
                          keyboardType: TextInputType.number,
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _titleController,
                          style: TextStyle(color: _titleColor(context)),
                          decoration: _sheetInputDecoration(
                            context,
                            labelText: 'Judul',
                            hintText: 'Contoh: Belanja Bulanan',
                          ),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: _fieldBorderColor(context),
                            ),
                            borderRadius: BorderRadius.circular(12),
                            color: _fieldFillColor(context),
                          ),
                          child: DropdownButtonFormField<CategoryModel>(
                            initialValue: _selectedCategory,
                            decoration: const InputDecoration(
                              labelText: 'Kategori',
                              border: InputBorder.none,
                            ),
                            items: categories
                                .where((c) => c.type == _selectedType)
                                .map(
                                  (category) => DropdownMenuItem(
                                    value: category,
                                    child: Text(category.name),
                                  ),
                                )
                                .toList(),
                            onChanged: categories.isEmpty
                                ? null
                                : (value) => setModalState(
                                    () => _selectedCategory = value,
                                  ),
                            hint: const Text('Pilih Kategori'),
                          ),
                        ),
                        if (categories
                            .where((c) => c.type == _selectedType)
                            .isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8, left: 12),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  size: 16,
                                  color: Colors.orange.shade700,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Belum ada kategori. Tambah kategori dulu ya!',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.orange.shade700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 16),
                        InkWell(
                          onTap: () async {
                            final date = await showDatePicker(
                              context: context,
                              initialDate: _selectedDate,
                              firstDate: DateTime(2000),
                              lastDate: DateTime.now(),
                            );
                            if (date != null) {
                              setModalState(() => _selectedDate = date);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 16,
                            ),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: _fieldBorderColor(context),
                              ),
                              borderRadius: BorderRadius.circular(12),
                              color: _fieldFillColor(context),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Tanggal',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: _mutedColor(context),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      DateFormat(
                                        'dd MMMM yyyy',
                                        'id_ID',
                                      ).format(_selectedDate),
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w500,
                                        color: _titleColor(context),
                                      ),
                                    ),
                                  ],
                                ),
                                Icon(
                                  Icons.calendar_today,
                                  color: _mutedColor(context),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _noteController,
                          style: TextStyle(color: _titleColor(context)),
                          decoration: _sheetInputDecoration(
                            context,
                            labelText: 'Catatan (Opsional)',
                            hintText: 'Tambahkan catatan',
                          ),
                          maxLines: 2,
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _isSubmitting
                                ? null
                                : () async {
                                    // Validasi input
                                    if (_amountController.text.isEmpty) {
                                      _showSnackBar(
                                        'Jumlah harus diisi',
                                        isError: true,
                                      );
                                      return;
                                    }
                                    if (_titleController.text.trim().isEmpty) {
                                      _showSnackBar(
                                        'Judul harus diisi',
                                        isError: true,
                                      );
                                      return;
                                    }
                                    if (_selectedCategory == null) {
                                      _showSnackBar(
                                        'Pilih kategori terlebih dahulu',
                                        isError: true,
                                      );
                                      return;
                                    }

                                    if (_accountId <= 0) {
                                      await _loadAccountId();
                                      if (_accountId <= 0) {
                                        _showSnackBar(
                                          'Akun belum siap. Buat atau muat ulang akun terlebih dahulu.',
                                          isError: true,
                                        );
                                        return;
                                      }
                                    }

                                    // Parse amount dengan benar
                                    final amount = _parseAmount(
                                      _amountController.text,
                                    );

                                    _log(
                                      'Transaction amount parsed: ${amount != null}',
                                    );

                                    if (amount == null || amount <= 0) {
                                      _showSnackBar(
                                        'Jumlah tidak valid',
                                        isError: true,
                                      );
                                      return;
                                    }

                                    // Validasi saldo untuk expense
                                    if (_selectedType == 'expense') {
                                      final currentBalance =
                                          (summary?.balance ?? 0)
                                              .roundToDouble();
                                      final requestedAmount = amount
                                          .roundToDouble();
                                      if (requestedAmount > currentBalance) {
                                        _showSnackBar(
                                          'Saldo tidak mencukupi! Saldo saat ini: ${_formatCurrency(currentBalance)}',
                                          isError: true,
                                        );
                                        return;
                                      }
                                    }

                                    try {
                                      setModalState(() => _isSubmitting = true);

                                      final transaction = TransactionModel(
                                        id: 0,
                                        accountId: _accountId,
                                        title: _sanitizeInput(
                                          _titleController.text,
                                        ),
                                        type: _selectedType,
                                        amount: amount.toInt().toString(),
                                        date: DateFormat(
                                          'yyyy-MM-dd',
                                        ).format(_selectedDate),
                                        note:
                                            _noteController.text
                                                .trim()
                                                .isNotEmpty
                                            ? _sanitizeInput(
                                                _noteController.text,
                                              )
                                            : null,
                                        createdAt: '',
                                        updatedAt: '',
                                        categoryId: _selectedCategory!.id,
                                      );

                                      _log('Submitting transaction request');

                                      final result = await _apiService
                                          .createTransaction(transaction);

                                      if (result != null) {
                                        _applyTransactionLocally(result);
                                        if (Navigator.canPop(
                                          bottomSheetContext,
                                        )) {
                                          Navigator.pop(bottomSheetContext);
                                        }
                                        _showSnackBar(
                                          'Transaksi berhasil ditambahkan',
                                        );
                                        _refreshTransactionData();
                                      } else {
                                        _showSnackBar(
                                          _apiService.lastErrorMessage ??
                                              'Gagal menambahkan transaksi. Silakan coba lagi.',
                                          isError: true,
                                        );
                                      }
                                    } finally {
                                      if (mounted) {
                                        setModalState(
                                          () => _isSubmitting = false,
                                        );
                                      }
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2962FF),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: _isSubmitting
                                ? const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text(
                                    'Simpan Transaksi',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  // ==================== HELPER WIDGETS ====================

  Widget _typeButton(
    String label,
    bool isSelected,
    Color color,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.1) : Colors.transparent,
          border: Border.all(
            color: isSelected ? color : Theme.of(context).dividerColor,
            width: 1.5,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? color : _mutedColor(context),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _summaryCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.1), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 6),
              Text(
                title,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _quickAction(
    IconData icon,
    String label,
    Color color, {
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 75,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: color.withOpacity(0.3), width: 1),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: _mutedColor(context),
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _legendItem(String label, Color color) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: color.withOpacity(0.5), width: 1),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: _mutedColor(context)),
        ),
      ],
    );
  }

  Widget _buildStatisticsPage() => const StatisticsPage();

  Widget _buildHistoryPage() {
    return FutureBuilder<List<TransactionModel>>(
      future: _apiService.getTransactions(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFF2962FF)),
          );
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 80,
                  color: Colors.grey.shade400,
                ),
                const SizedBox(height: 16),
                Text(
                  'Gagal memuat data',
                  style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => setState(() {}),
                  child: const Text(
                    'Coba Lagi',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          );
        }
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.history_outlined,
                  size: 80,
                  color: Colors.grey.shade400,
                ),
                const SizedBox(height: 16),
                Text(
                  'Belum ada riwayat transaksi',
                  style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
                ),
              ],
            ),
          );
        }

        final transactions = snapshot.data!;
        final groupedTransactions = <String, List<TransactionModel>>{};
        for (var t in transactions) {
          try {
            groupedTransactions
                .putIfAbsent(
                  DateFormat(
                    'EEEE, dd MMMM yyyy',
                    'id_ID',
                  ).format(DateTime.parse(t.date)),
                  () => [],
                )
                .add(t);
          } catch (e) {
            groupedTransactions.putIfAbsent(t.date, () => []).add(t);
          }
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: groupedTransactions.keys.length,
          itemBuilder: (context, index) {
            final date = groupedTransactions.keys.elementAt(index);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    date,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1A237E),
                    ),
                  ),
                ),
                ...groupedTransactions[date]!.map(
                  (t) => _buildTransactionTile(t),
                ),
                const SizedBox(height: 8),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildTransactionTile(TransactionModel transaction) {
    final isIncome = transaction.type.toLowerCase() == 'income';
    return Dismissible(
      key: Key(transaction.id.toString()),
      background: Container(
        color: Colors.red,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      direction: DismissDirection.endToStart,
      confirmDismiss: (direction) async => await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text('Konfirmasi'),
          content: const Text('Hapus transaksi ini?'),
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
              child: const Text(
                'Hapus',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
      onDismissed: (direction) async {
        if (await _apiService.deleteTransaction(transaction.id)) {
          _removeTransactionLocally(transaction);
          _showSnackBar('Transaksi dihapus');
          _refreshTransactionData();
        } else {
          _showSnackBar('Gagal menghapus transaksi', isError: true);
          setState(() {});
        }
      },
      child: Card(
        margin: const EdgeInsets.only(bottom: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.grey.shade200, width: 1),
        ),
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: isIncome
                ? Colors.green.withOpacity(0.1)
                : Colors.red.withOpacity(0.1),
            child: Icon(
              isIncome ? Icons.arrow_downward : Icons.arrow_upward,
              color: isIncome ? Colors.green : Colors.red,
            ),
          ),
          title: Text(
            transaction.title,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(transaction.note ?? '-'),
          trailing: Text(
            _showBalance
                ? '${isIncome ? '+' : '-'}${_formatCurrency(transaction.amountAsDouble)}'
                : '••••••',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: isIncome ? Colors.green : Colors.red,
            ),
          ),
          onTap: () => _showTransactionDetail(transaction),
        ),
      ),
    );
  }

  void _showTransactionDetail(TransactionModel transaction) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.5,
        minChildSize: 0.3,
        maxChildSize: 0.8,
        builder: (context, scrollController) => Container(
          decoration: BoxDecoration(
            color: _panelColor(context),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SingleChildScrollView(
            controller: scrollController,
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: _fieldBorderColor(context),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Detail Transaksi',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: _titleColor(context),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                Divider(color: _fieldBorderColor(context)),
                _detailRow('Judul', transaction.title),
                _detailRow(
                  'Jumlah',
                  _formatCurrency(transaction.amountAsDouble),
                ),
                _detailRow(
                  'Tipe',
                  transaction.type.toLowerCase() == 'income'
                      ? 'Pemasukan'
                      : 'Pengeluaran',
                ),
                _detailRow('Tanggal', _formatDate(transaction.date)),
                if (transaction.note != null && transaction.note!.isNotEmpty)
                  _detailRow('Catatan', transaction.note!),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          _showSnackBar('Fitur edit akan segera hadir');
                        },
                        icon: const Icon(Icons.edit),
                        label: const Text('Edit'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF2962FF),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          side: const BorderSide(color: Color(0xFF2962FF)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          Navigator.pop(context);
                          final shouldDelete = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              backgroundColor: _panelColor(context),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              title: Text(
                                'Konfirmasi',
                                style: TextStyle(color: _titleColor(context)),
                              ),
                              content: Text(
                                'Hapus transaksi ini?',
                                style: TextStyle(color: _mutedColor(context)),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, false),
                                  child: const Text('Batal'),
                                ),
                                ElevatedButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.red,
                                    foregroundColor: Colors.white,
                                  ),
                                  child: const Text(
                                    'Hapus',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                          if (shouldDelete == true &&
                              await _apiService.deleteTransaction(
                                transaction.id,
                              )) {
                            _removeTransactionLocally(transaction);
                            _showSnackBar('Transaksi dihapus');
                            _refreshTransactionData();
                          }
                        },
                        icon: const Icon(Icons.delete),
                        label: const Text('Hapus'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 100,
          child: Text(label, style: TextStyle(color: _mutedColor(context))),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w500,
              color: _titleColor(context),
            ),
          ),
        ),
      ],
    ),
  );

  void _showSnackBar(String message, {bool isError = false}) {
    _scaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? Colors.red : const Color(0xFF2962FF),
        content: Text(
          message,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w500,
          ),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showNotificationsDialog() {
    if (!_notificationsEnabled) {
      _showSnackBar('Notifikasi sedang dimatikan');
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Notifikasi',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.payment, color: Colors.green),
              title: Text('Pembayaran Diterima'),
              subtitle: Text('Gaji bulanan telah masuk'),
            ),
            ListTile(
              leading: Icon(Icons.receipt, color: Colors.orange),
              title: Text('Tagihan Baru'),
              subtitle: Text('Tagihan listrik bulan ini'),
            ),
            ListTile(
              leading: Icon(Icons.star, color: Colors.blue),
              title: Text('Tips Keuangan'),
              subtitle: Text('Cara mengatur budget mingguan'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Tutup',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        systemNavigationBarColor:
            Theme.of(context).bottomNavigationBarTheme.backgroundColor ??
            Theme.of(context).scaffoldBackgroundColor,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness:
            Theme.of(context).brightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Theme.of(context).brightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
        statusBarBrightness: Theme.of(context).brightness,
      ),
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => SessionManager.updateLastActivity(),
        child: ScaffoldMessenger(
          key: _scaffoldMessengerKey,
          child: Scaffold(
            extendBody: true,
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            appBar: _selectedIndex == 3
                ? null
                : AppBar(
                    elevation: 0,
                    backgroundColor: Colors.transparent,
                    title: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.asset(
                            'assets/images/app_logo.png',
                            width: 32,
                            height: 32,
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) =>
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFF2962FF),
                                        Color(0xFF5C8DFF),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(
                                    Icons.account_balance,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          "FinTrack",
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontWeight: FontWeight.bold,
                            fontSize: 22,
                          ),
                        ),
                      ],
                    ),
                    actions: [
                      Stack(
                        children: [
                          IconButton(
                            icon: Icon(
                              Icons.notifications_outlined,
                              color: _notificationsEnabled
                                  ? Theme.of(context).colorScheme.onSurface
                                  : Colors.grey,
                            ),
                            onPressed: _showNotificationsDialog,
                          ),
                          if (_notificationsEnabled)
                            Positioned(
                              right: 8,
                              top: 8,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                ),
                                child: const Text(
                                  '3',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      IconButton(
                        icon: CircleAvatar(
                          radius: 16,
                          backgroundColor: const Color(0xFFE3F2FD),
                          child: Text(
                            name.isNotEmpty ? name[0].toUpperCase() : 'U',
                            style: const TextStyle(
                              color: Color(0xFF2962FF),
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        onPressed: () => _onNavBarTap(3),
                      ),
                    ],
                  ),
            body: isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF2962FF)),
                  )
                : PageView(
                    controller: _pageController,
                    onPageChanged: (index) =>
                        setState(() => _selectedIndex = index),
                    children: [
                      _buildHomeContent(),
                      _buildStatisticsPage(),
                      _buildHistoryPage(),
                      const ProfilePage(),
                    ],
                  ),
            bottomNavigationBar: Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(24),
                  topRight: Radius.circular(24),
                ),
                child: BottomNavigationBar(
                  currentIndex: _selectedIndex,
                  onTap: _onNavBarTap,
                  type: BottomNavigationBarType.fixed,
                  backgroundColor:
                      Theme.of(
                        context,
                      ).bottomNavigationBarTheme.backgroundColor ??
                      Theme.of(context).scaffoldBackgroundColor,
                  selectedItemColor: const Color(0xFF2962FF),
                  unselectedItemColor: Colors.grey,
                  showSelectedLabels: true,
                  showUnselectedLabels: true,
                  elevation: 0,
                  items: const [
                    BottomNavigationBarItem(
                      icon: Icon(Icons.home_outlined),
                      activeIcon: Icon(Icons.home),
                      label: 'Beranda',
                    ),
                    BottomNavigationBarItem(
                      icon: Icon(Icons.pie_chart_outline),
                      activeIcon: Icon(Icons.pie_chart),
                      label: 'Statistik',
                    ),
                    BottomNavigationBarItem(
                      icon: Icon(Icons.history_outlined),
                      activeIcon: Icon(Icons.history),
                      label: 'Riwayat',
                    ),
                    BottomNavigationBarItem(
                      icon: Icon(Icons.person_outlined),
                      activeIcon: Icon(Icons.person),
                      label: 'Profil',
                    ),
                  ],
                ),
              ),
            ),
            floatingActionButton: _selectedIndex != 3
                ? Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: FloatingActionButton(
                      onPressed: _showAddTransactionDialog,
                      backgroundColor: const Color(0xFF2962FF),
                      elevation: 8,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        Icons.add,
                        size: 28,
                        color: Colors.white,
                      ),
                    ),
                  )
                : null,
            floatingActionButtonLocation:
                FloatingActionButtonLocation.centerDocked,
          ),
        ),
      ),
    );
  }
}

extension ListExtension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
