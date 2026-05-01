import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../../services/api_service.dart';
import '../../../utils/session_manager.dart';
import '../../home/pages/home_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage>
    with SingleTickerProviderStateMixin {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final LocalAuthentication auth = LocalAuthentication();
  final storage = const FlutterSecureStorage();
  final ApiService _apiService = ApiService();

  bool obscurePassword = true;
  bool isLoading = false;
  bool rememberMe = true;
  bool isBiometricAvailable = false;
  bool hasStoredToken = false;
  List<BiometricType> availableBiometrics = [];
  String biometricTypeName = "Biometrik";

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  final baseUrl = "https://api-app.bayurez.com/api";

  bool get _isDarkMode => Theme.of(context).brightness == Brightness.dark;

  Color get _pageBackgroundColor =>
      _isDarkMode ? const Color(0xFF0B1220) : const Color(0xFFF8F9FE);

  Color get _surfaceColor =>
      _isDarkMode ? const Color(0xFF111A2E) : Colors.white;

  Color get _fieldFillColor =>
      _isDarkMode ? const Color(0xFF162238) : Colors.white;

  Color get _fieldBorderColor =>
      _isDarkMode ? const Color(0xFF25324A) : Colors.grey.shade200;

  Color get _titleColor =>
      _isDarkMode ? const Color(0xFFE8EEFF) : const Color(0xFF1A237E);

  Color get _mutedColor =>
      _isDarkMode ? const Color(0xFFAAB4CC) : Colors.grey.shade600;

  Color get _secondaryMutedColor =>
      _isDarkMode ? const Color(0xFF8A96B2) : Colors.grey.shade400;

  InputDecoration _sheetInputDecoration({
    required String labelText,
    String? hintText,
    Widget? prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: _isDarkMode ? const Color(0xFF162238) : Colors.grey.shade50,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: _fieldBorderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: _fieldBorderColor),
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
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOut,
    );
    _animationController.forward();

    _initializeApp();
  }

  Future<void> _initializeApp() async {
    await _checkBiometrics();
    await _checkStoredToken();
    await _loadSavedEmail();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _autoLogin();
    });
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _checkStoredToken() async {
    try {
      final token = await storage.read(key: "token");
      final hasValidSession = await SessionManager.isSessionValid();
      setState(() {
        hasStoredToken = token != null && token.isNotEmpty && hasValidSession;
      });
      if (!hasStoredToken && token != null && token.isNotEmpty) {
        await SessionManager.clearSession();
      }
    } catch (e) {
      _log('Error checking token: $e');
      setState(() => hasStoredToken = false);
    }
  }

  Future<void> _checkBiometrics() async {
    try {
      final canCheck = await auth.canCheckBiometrics;
      final isDeviceSupported = await auth.isDeviceSupported();

      if (canCheck && isDeviceSupported) {
        final biometrics = await auth.getAvailableBiometrics();

        setState(() {
          isBiometricAvailable = true;
          availableBiometrics = biometrics;

          if (biometrics.contains(BiometricType.face)) {
            biometricTypeName = "Face ID";
          } else if (biometrics.contains(BiometricType.fingerprint)) {
            biometricTypeName = "Fingerprint";
          } else if (biometrics.contains(BiometricType.iris)) {
            biometricTypeName = "Iris Scanner";
          } else if (biometrics.contains(BiometricType.weak)) {
            biometricTypeName = "Biometrik";
          } else if (biometrics.contains(BiometricType.strong)) {
            biometricTypeName = "Biometrik Kuat";
          }
        });
      } else {
        setState(() => isBiometricAvailable = false);
      }
    } on PlatformException catch (e) {
      _log('Biometric capability error: $e');
      setState(() => isBiometricAvailable = false);
    }
  }

  Future<void> _loadSavedEmail() async {
    try {
      final savedEmail = await storage.read(key: "saved_email");
      if (savedEmail != null && savedEmail.isNotEmpty) {
        emailController.text = savedEmail;
      }
    } catch (e) {
      _log('Error loading saved email: $e');
    }
  }

  // ================= LOGIN MANUAL =================
  Future<void> handleLogin() async {
    FocusScope.of(context).unfocus();
    final email = emailController.text.trim();
    final password = passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      showMessage("Email dan password wajib diisi", isError: true);
      return;
    }
    if (!_isValidEmail(email)) {
      showMessage("Format email tidak valid", isError: true);
      return;
    }

    setState(() => isLoading = true);

    try {
      _log('POST /login');

      final response = await http
          .post(
            Uri.parse("$baseUrl/login"),
            headers: {
              "Content-Type": "application/json",
              "Accept": "application/json",
            },
            body: jsonEncode({"email": email, "password": password}),
          )
          .timeout(const Duration(seconds: 30));

      _log('Response Status: ${response.statusCode}');

      setState(() => isLoading = false);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data["status"] == true || data["success"] == true) {
          String? token;
          String? userName;
          String? userEmail;
          String? accountId;

          if (data["data"] != null) {
            token = data["data"]["token"] ?? data["data"]["access_token"];
            final userData = data["data"]["user"] ?? data["data"];
            userName = userData["name"] ?? "User";
            userEmail = userData["email"] ?? email;
            accountId = (userData["id"] ?? userData["account_id"] ?? "")
                .toString();
          } else {
            token = data["token"] ?? data["access_token"];
            userName = data["name"] ?? "User";
            userEmail = data["email"] ?? email;
            accountId = (data["id"] ?? data["account_id"] ?? "").toString();
          }

          if (token == null || token.toString().isEmpty) {
            showMessage("Token tidak valid dari server", isError: true);
            return;
          }

          await _saveUserData(
            token: token,
            name: userName ?? "User",
            email: userEmail ?? email,
            accountId: accountId ?? "",
          );

          if (rememberMe) {
            await storage.write(key: "saved_email", value: email);
          } else {
            await storage.delete(key: "saved_email");
          }

          setState(() => hasStoredToken = true);

          showMessage("Login berhasil! Mengalihkan...");
          await Future.delayed(const Duration(milliseconds: 500));
          goHome();
        } else {
          final message = data["message"] ?? data["error"] ?? "Login gagal";
          showMessage(message, isError: true);
        }
      } else {
        try {
          final data = jsonDecode(response.body);
          final message =
              data["message"] ??
              data["error"] ??
              "Login gagal (${response.statusCode})";
          showMessage(message, isError: true);
        } catch (e) {
          showMessage("Login gagal (${response.statusCode})", isError: true);
        }
      }
    } on http.ClientException catch (e) {
      setState(() => isLoading = false);
      _log('ClientException: $e');
      showMessage(
        "Tidak dapat terhubung ke server. Periksa koneksi internet Anda.",
        isError: true,
      );
    } catch (e) {
      setState(() => isLoading = false);
      _log('Login error: $e');
      showMessage(
        "Terjadi kesalahan: ${e.toString().substring(0, 50)}...",
        isError: true,
      );
    }
  }

  Future<void> _saveUserData({
    required String token,
    required String name,
    required String email,
    required String accountId,
  }) async {
    try {
      await storage.write(key: "token", value: token);
      await storage.write(key: "name", value: name);
      await storage.write(key: "email", value: email);
      await storage.write(key: "biometric", value: "true");
      await storage.write(key: 'account_id', value: accountId);
      await SessionManager.saveLoginTimestamp();
      await SessionManager.updateLastActivity();
    } catch (e) {
      _log('Error saving user data: $e');
      throw Exception("Gagal menyimpan data: $e");
    }
  }

  bool _isValidEmail(String email) {
    return RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email);
  }

  // ================= AUTO LOGIN =================
  Future<void> _autoLogin() async {
    final token = await storage.read(key: "token");
    final biometric = await storage.read(key: "biometric");
    final isSessionValid = await SessionManager.isSessionValid();

    if (token == null || token.isEmpty || !isSessionValid) {
      if (!isSessionValid) {
        await SessionManager.clearSession();
        if (mounted) {
          setState(() => hasStoredToken = false);
        }
      }
      return;
    }

    if (biometric == "true" && isBiometricAvailable) {
      await Future.delayed(const Duration(milliseconds: 500));
      await _performBiometricLogin();
    }
    // ❌ HAPUS auto goHome() - biarkan user login manual
  }

  // ================= BIOMETRIC LOGIN =================
  Future<void> _performBiometricLogin() async {
    if (!isBiometricAvailable) {
      showMessage("Biometrik tidak tersedia", isError: true);
      return;
    }

    try {
      String reason = "Verifikasi identitas Anda untuk login";
      if (availableBiometrics.contains(BiometricType.face)) {
        reason = "Gunakan Face ID untuk login ke akun Anda";
      } else if (availableBiometrics.contains(BiometricType.fingerprint)) {
        reason = "Tempelkan jari Anda pada sensor fingerprint";
      }

      final didAuth = await auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
          useErrorDialogs: true,
        ),
      );

      if (didAuth) {
        final isSessionValid = await SessionManager.isSessionValid();
        final currentToken = await storage.read(key: "token");
        if (currentToken != null && currentToken.isNotEmpty && isSessionValid) {
          final serverSessionValid = await _apiService.validateCurrentSession();
          if (!serverSessionValid) {
            await SessionManager.clearSession();
            if (mounted) {
              setState(() => hasStoredToken = false);
            }
            showMessage(
              "Sesi sudah berakhir. Silakan login ulang.",
              isError: true,
            );
            return;
          }

          await SessionManager.updateLastActivity();
          showMessage("Login dengan $biometricTypeName berhasil!");
          await Future.delayed(const Duration(milliseconds: 300));
          if (mounted) goHome();
        } else {
          await SessionManager.clearSession();
          showMessage("Silakan login dengan email dan password");
          setState(() => hasStoredToken = false);
        }
      } else {
        showMessage("Autentikasi dibatalkan", isError: true);
      }
    } catch (e) {
      _log('Biometric error: $e');
      showMessage("Gagal autentikasi biometrik", isError: true);
    }
  }

  void goHome() {
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            const HomePage(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }

  void showMessage(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? Colors.red : const Color(0xFF2962FF),
        content: Text(
          msg,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w500,
          ),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: Duration(seconds: isError ? 4 : 2),
      ),
    );
  }

  // ================= UI =================
  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        extendBody: true,
        backgroundColor: _pageBackgroundColor,
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: _isDarkMode
                  ? const [Color(0xFF0B1220), Color(0xFF111A2E)]
                  : const [Color(0xFFF8F9FE), Color(0xFFE8F0FE)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: SafeArea(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: Column(
                children: [
                  _buildHeader(),
                  const SizedBox(height: 24),
                  _buildLoginForm(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
      child: Column(
        children: [
          // ✅ LOGO DARI ASSET (SAMA DENGAN SPLASH SCREEN)
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF2962FF), Color(0xFF5C8DFF)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF2962FF).withOpacity(0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Image.asset(
                'assets/images/app_logo.png',
                width: 80,
                height: 80,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  // Fallback ke icon jika gambar tidak ditemukan
                  return const Icon(
                    Icons.account_balance,
                    color: Colors.white,
                    size: 40,
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            "FinTrack",
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1A237E),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            "Login untuk mengelola keuangan Anda",
            style: TextStyle(color: _mutedColor, fontSize: 15),
          ),
        ],
      ),
    );
  }

  Widget _buildLoginForm() {
    return Expanded(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 20),
            _buildInputLabel("Email"),
            const SizedBox(height: 8),
            _buildInputField(
              controller: emailController,
              hint: "nama@email.com",
              icon: Icons.email_outlined,
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 20),
            _buildInputLabel("Password"),
            const SizedBox(height: 8),
            _buildInputField(
              controller: passwordController,
              hint: "••••••••",
              icon: Icons.lock_outline,
              isPassword: true,
            ),
            const SizedBox(height: 16),
            _buildRememberMe(),
            const SizedBox(height: 28),
            _buildLoginButton(),

            // Biometric Login Button
            if (hasStoredToken && isBiometricAvailable) ...[
              const SizedBox(height: 20),
              _buildBiometricButton(),
            ],

            const SizedBox(height: 24),
            _buildRegisterLink(),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildInputLabel(String label) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: _titleColor,
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool isPassword = false,
    TextInputType? keyboardType,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _fieldBorderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(_isDarkMode ? 0.18 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        obscureText: isPassword ? obscurePassword : false,
        keyboardType: keyboardType,
        style: TextStyle(fontSize: 15, color: _titleColor),
        onSubmitted: (_) {
          if (!isLoading) handleLogin();
        },
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: _secondaryMutedColor, fontSize: 14),
          prefixIcon: Container(
            margin: const EdgeInsets.all(8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF2962FF).withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: const Color(0xFF2962FF)),
          ),
          suffixIcon: isPassword
              ? IconButton(
                  icon: Icon(
                    obscurePassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 20,
                    color: _mutedColor,
                  ),
                  onPressed: () =>
                      setState(() => obscurePassword = !obscurePassword),
                )
              : controller.text.isNotEmpty
              ? IconButton(
                  icon: Icon(
                    Icons.clear,
                    size: 18,
                    color: _secondaryMutedColor,
                  ),
                  onPressed: () {
                    controller.clear();
                    setState(() {});
                  },
                )
              : null,
          filled: true,
          fillColor: _fieldFillColor,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFF2962FF), width: 2),
          ),
        ),
      ),
    );
  }

  Widget _buildRememberMe() {
    return Row(
      children: [
        GestureDetector(
          onTap: () => setState(() => rememberMe = !rememberMe),
          child: Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: rememberMe ? const Color(0xFF2962FF) : _surfaceColor,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: rememberMe ? const Color(0xFF2962FF) : _fieldBorderColor,
                width: 2,
              ),
            ),
            child: rememberMe
                ? const Icon(Icons.check, color: Colors.white, size: 14)
                : null,
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: () => setState(() => rememberMe = !rememberMe),
          child: Text(
            "Ingat saya",
            style: TextStyle(color: _mutedColor, fontSize: 14),
          ),
        ),
        const Spacer(),
        TextButton(
          onPressed: _showForgotPasswordSheet,
          style: TextButton.styleFrom(foregroundColor: const Color(0xFF2962FF)),
          child: const Text(
            "Lupa Password?",
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _buildLoginButton() {
    return Container(
      width: double.infinity,
      height: 56,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          colors: [Color(0xFF2962FF), Color(0xFF5C8DFF)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2962FF).withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: isLoading ? null : handleLogin,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: isLoading
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2.5,
                ),
              )
            : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    "Login",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(width: 8),
                  Icon(Icons.arrow_forward, color: Colors.white, size: 18),
                ],
              ),
      ),
    );
  }

  Widget _buildBiometricButton() {
    return GestureDetector(
      onTap: _performBiometricLogin,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: _surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _fieldBorderColor),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF2962FF), Color(0xFF5C8DFF)],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                availableBiometrics.contains(BiometricType.face)
                    ? Icons.face
                    : Icons.fingerprint,
                color: Colors.white,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Login dengan $biometricTypeName",
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: _titleColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  "Login cepat tanpa password",
                  style: TextStyle(fontSize: 12, color: _mutedColor),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRegisterLink() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text("Belum punya akun? ", style: TextStyle(color: _mutedColor)),
        TextButton(
          onPressed: _showRegisterDialog,
          child: const Text(
            "Daftar Sekarang",
            style: TextStyle(
              color: Color(0xFF2962FF),
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  // ================= LUPA PASSWORD =================
  void _showForgotPasswordSheet() {
    final emailController = TextEditingController();
    bool isLoading = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      enableDrag: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => DraggableScrollableSheet(
          initialChildSize: 0.45,
          minChildSize: 0.35,
          maxChildSize: 0.6,
          builder: (context, scrollController) => Container(
            decoration: BoxDecoration(
              color: _surfaceColor,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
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
                        color: _fieldBorderColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Lupa Password',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: _titleColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Masukkan email Anda untuk menerima link reset password',
                    style: TextStyle(fontSize: 14, color: _mutedColor),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    style: TextStyle(color: _titleColor),
                    decoration: _sheetInputDecoration(
                      labelText: 'Email',
                      hintText: 'nama@email.com',
                      prefixIcon: const Icon(
                        Icons.email_outlined,
                        color: Color(0xFF2962FF),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isLoading
                          ? null
                          : () async {
                              if (emailController.text.trim().isEmpty) {
                                showMessage(
                                  'Email tidak boleh kosong',
                                  isError: true,
                                );
                                return;
                              }
                              if (!_isValidEmail(emailController.text.trim())) {
                                showMessage(
                                  'Format email tidak valid',
                                  isError: true,
                                );
                                return;
                              }

                              setModalState(() => isLoading = true);
                              await Future.delayed(const Duration(seconds: 1));
                              setModalState(() => isLoading = false);
                              Navigator.pop(context);
                              showMessage(
                                'Link reset password telah dikirim ke email Anda',
                              );
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2962FF),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: isLoading
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.5,
                              ),
                            )
                          : const Text(
                              'Kirim Link Reset',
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
      ),
    );
  }

  void _showRegisterDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Daftar Akun Baru',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const Text('Fitur pendaftaran akan segera hadir!'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Tutup',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
