import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image_picker/image_picker.dart';
import '../../../services/api_service.dart';
import '../../../utils/app_settings.dart';
import '../../../utils/session_manager.dart';
import '../../auth/pages/login_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final storage = const FlutterSecureStorage();
  final ApiService _apiService = ApiService();

  String name = "";
  String email = "";
  String phone = "";
  String birthDate = "";
  String address = "";
  String currency = "IDR";
  String timezone = "Asia/Jakarta";
  String avatarUrl = "";
  int avatarVersion = 0;
  bool isLoading = true;
  bool isAvatarBusy = false;
  bool isDarkMode = false;
  bool isNotificationEnabled = true;
  bool isBiometricEnabled = false;

  Color _panelColor(BuildContext context) => Theme.of(context).cardColor;

  Color _titleColor(BuildContext context) =>
      Theme.of(context).colorScheme.onSurface;

  Color _mutedColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFFAAB4CC)
      : const Color(0xFF757575);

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
    Widget? prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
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

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _loadSettings();
  }

  Future<void> _loadUserData() async {
    try {
      final storedName = await storage.read(key: "name");
      final storedEmail = await storage.read(key: "email");
      final biometric = await storage.read(key: "biometric");
      setState(() {
        name = storedName ?? "User";
        email = storedEmail ?? "user@email.com";
        isBiometricEnabled = biometric == "true";
        isLoading = false;
      });

      final profile = await _apiService.getProfile();
      if (profile != null && mounted) {
        setState(() {
          phone = profile['phone']?.toString() ?? '';
          birthDate = profile['birth_date']?.toString() ?? '';
          address = profile['address']?.toString() ?? '';
          currency = profile['currency']?.toString().isNotEmpty == true
              ? profile['currency'].toString()
              : 'IDR';
          timezone = profile['timezone']?.toString().isNotEmpty == true
              ? profile['timezone'].toString()
              : 'Asia/Jakarta';
          avatarUrl =
              profile['avatar_url']?.toString() ??
              profile['avatar']?.toString() ??
              '';
        });
      }
    } catch (e) {
      setState(() => isLoading = false);
    }
  }

  Future<void> _loadSettings() async {
    setState(() {
      isDarkMode = AppSettings.instance.isDarkMode;
      isNotificationEnabled = AppSettings.instance.notificationsEnabled;
    });
  }

  Future<void> _pickAndUploadAvatar(ImageSource source) async {
    if (isAvatarBusy) {
      return;
    }

    final picker = ImagePicker();
    try {
      final file = await picker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1600,
      );
      if (file == null) {
        return;
      }

      if (mounted) {
        setState(() => isAvatarBusy = true);
      }

      final result = await _apiService.uploadProfileAvatar(file.path);
      if (!mounted) {
        return;
      }

      if (result != null) {
        setState(() {
          avatarUrl =
              result['avatar_url']?.toString() ??
              result['avatar']?.toString() ??
              avatarUrl;
          avatarVersion = DateTime.now().millisecondsSinceEpoch;
        });
        _showSnackBar('Foto profil berhasil diperbarui');
      } else {
        _showSnackBar('Upload foto profil gagal', isError: true);
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('Gagal membuka gambar', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => isAvatarBusy = false);
      }
    }
  }

  Future<void> _deleteAvatar() async {
    if (isAvatarBusy) {
      return;
    }

    if (mounted) {
      setState(() => isAvatarBusy = true);
    }

    try {
      final profile = await _apiService.deleteProfileAvatar();
      if (!mounted) {
        return;
      }

      if (profile != null) {
        setState(() {
          avatarUrl =
              profile['avatar_url']?.toString() ??
              profile['avatar']?.toString() ??
              '';
          avatarVersion = DateTime.now().millisecondsSinceEpoch;
        });
        _showSnackBar('Foto profil berhasil dihapus');
      } else {
        _showSnackBar('Hapus foto profil gagal', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => isAvatarBusy = false);
      }
    }
  }

  void _showAvatarActionSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: _panelColor(context),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
              'Foto Profil',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: _titleColor(context),
              ),
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Pilih dari Galeri'),
              onTap: () {
                Navigator.pop(context);
                _pickAndUploadAvatar(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Ambil dari Kamera'),
              onTap: () {
                Navigator.pop(context);
                _pickAndUploadAvatar(ImageSource.camera);
              },
            ),
            if (avatarUrl.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text(
                  'Hapus Foto',
                  style: TextStyle(color: Colors.red),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _deleteAvatar();
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Konfirmasi Logout',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const Text('Apakah Anda yakin ingin keluar dari akun?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              'Batal',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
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
      if (!mounted) {
        return;
      }
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
        (route) => false,
      );
    }
  }

  void _showEditProfileDialog() {
    final nameController = TextEditingController(text: name);
    final emailController = TextEditingController(text: email);
    final phoneController = TextEditingController(text: phone);
    final birthDateController = TextEditingController(text: birthDate);
    final addressController = TextEditingController(text: address);
    final currencyController = TextEditingController(text: currency);
    final timezoneController = TextEditingController(text: timezone);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      enableDrag: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.92,
        builder: (context, scrollController) => Container(
          decoration: BoxDecoration(
            color: _panelColor(context),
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
                      color: _fieldBorderColor(context),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Edit Profil',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: _titleColor(context),
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: nameController,
                  style: TextStyle(color: _titleColor(context)),
                  decoration: _sheetInputDecoration(
                    context,
                    labelText: 'Nama',
                    hintText: 'Masukkan nama lengkap',
                    prefixIcon: const Icon(
                      Icons.person_outline,
                      color: Color(0xFF2962FF),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  style: TextStyle(color: _titleColor(context)),
                  decoration: _sheetInputDecoration(
                    context,
                    labelText: 'Email',
                    hintText: 'Masukkan alamat email',
                    prefixIcon: const Icon(
                      Icons.email_outlined,
                      color: Color(0xFF2962FF),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  style: TextStyle(color: _titleColor(context)),
                  decoration: _sheetInputDecoration(
                    context,
                    labelText: 'Nomor Telepon',
                    hintText: '08xxxxxxxxxx',
                    prefixIcon: const Icon(
                      Icons.phone_outlined,
                      color: Color(0xFF2962FF),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: birthDateController,
                  readOnly: true,
                  onTap: () async {
                    final initialDate = birthDate.isNotEmpty
                        ? DateTime.tryParse(birthDate) ?? DateTime(2000, 1, 1)
                        : DateTime(2000, 1, 1);
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: initialDate,
                      firstDate: DateTime(1950),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) {
                      birthDateController.text =
                          '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                    }
                  },
                  style: TextStyle(color: _titleColor(context)),
                  decoration: _sheetInputDecoration(
                    context,
                    labelText: 'Tanggal Lahir',
                    hintText: 'YYYY-MM-DD',
                    prefixIcon: const Icon(
                      Icons.cake_outlined,
                      color: Color(0xFF2962FF),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: addressController,
                  maxLines: 2,
                  style: TextStyle(color: _titleColor(context)),
                  decoration: _sheetInputDecoration(
                    context,
                    labelText: 'Alamat',
                    hintText: 'Masukkan alamat',
                    prefixIcon: const Icon(
                      Icons.home_outlined,
                      color: Color(0xFF2962FF),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: currencyController,
                  style: TextStyle(color: _titleColor(context)),
                  decoration: _sheetInputDecoration(
                    context,
                    labelText: 'Mata Uang',
                    hintText: 'IDR',
                    prefixIcon: const Icon(
                      Icons.currency_exchange,
                      color: Color(0xFF2962FF),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: timezoneController,
                  style: TextStyle(color: _titleColor(context)),
                  decoration: _sheetInputDecoration(
                    context,
                    labelText: 'Timezone',
                    hintText: 'Asia/Jakarta',
                    prefixIcon: const Icon(
                      Icons.schedule_outlined,
                      color: Color(0xFF2962FF),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () async {
                      if (nameController.text.trim().isEmpty) {
                        _showSnackBar('Nama tidak boleh kosong', isError: true);
                        return;
                      }
                      if (emailController.text.trim().isEmpty) {
                        _showSnackBar(
                          'Email tidak boleh kosong',
                          isError: true,
                        );
                        return;
                      }

                      final payload = {
                        'phone': phoneController.text.trim(),
                        'birth_date': birthDateController.text.trim(),
                        'address': addressController.text.trim(),
                        'currency': currencyController.text.trim().isEmpty
                            ? 'IDR'
                            : currencyController.text.trim(),
                        'timezone': timezoneController.text.trim().isEmpty
                            ? 'Asia/Jakarta'
                            : timezoneController.text.trim(),
                      };

                      final profile = await _apiService.saveProfile(payload);

                      await storage.write(
                        key: "name",
                        value: nameController.text.trim(),
                      );
                      await storage.write(
                        key: "email",
                        value: emailController.text.trim(),
                      );

                      setState(() {
                        name = nameController.text.trim();
                        email = emailController.text.trim();
                        phone =
                            profile?['phone']?.toString() ??
                            phoneController.text.trim();
                        birthDate =
                            profile?['birth_date']?.toString() ??
                            birthDateController.text.trim();
                        address =
                            profile?['address']?.toString() ??
                            addressController.text.trim();
                        currency =
                            profile?['currency']?.toString().isNotEmpty == true
                            ? profile!['currency'].toString()
                            : (currencyController.text.trim().isEmpty
                                  ? 'IDR'
                                  : currencyController.text.trim());
                        timezone =
                            profile?['timezone']?.toString().isNotEmpty == true
                            ? profile!['timezone'].toString()
                            : (timezoneController.text.trim().isEmpty
                                  ? 'Asia/Jakarta'
                                  : timezoneController.text.trim());
                      });
                      Navigator.pop(context);
                      _showSnackBar('Profil berhasil diperbarui');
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
                      'Simpan',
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

  void _showChangePasswordDialog() {
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();
    bool obscureCurrent = true;
    bool obscureNew = true;
    bool obscureConfirm = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      enableDrag: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => DraggableScrollableSheet(
          initialChildSize: 0.65,
          minChildSize: 0.5,
          maxChildSize: 0.85,
          builder: (context, scrollController) => Container(
            decoration: BoxDecoration(
              color: _panelColor(context),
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
                        color: _fieldBorderColor(context),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Ubah Password',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: _titleColor(context),
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: currentController,
                    obscureText: obscureCurrent,
                    style: TextStyle(color: _titleColor(context)),
                    decoration: _sheetInputDecoration(
                      context,
                      labelText: 'Password Saat Ini',
                      prefixIcon: const Icon(
                        Icons.lock_outline,
                        color: Color(0xFF2962FF),
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscureCurrent
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: _mutedColor(context),
                        ),
                        onPressed: () {
                          setModalState(() => obscureCurrent = !obscureCurrent);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: newController,
                    obscureText: obscureNew,
                    style: TextStyle(color: _titleColor(context)),
                    decoration: _sheetInputDecoration(
                      context,
                      labelText: 'Password Baru',
                      prefixIcon: const Icon(
                        Icons.lock_outline,
                        color: Color(0xFF2962FF),
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscureNew
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: _mutedColor(context),
                        ),
                        onPressed: () {
                          setModalState(() => obscureNew = !obscureNew);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: confirmController,
                    obscureText: obscureConfirm,
                    style: TextStyle(color: _titleColor(context)),
                    decoration: _sheetInputDecoration(
                      context,
                      labelText: 'Konfirmasi Password',
                      prefixIcon: const Icon(
                        Icons.lock_outline,
                        color: Color(0xFF2962FF),
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscureConfirm
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: _mutedColor(context),
                        ),
                        onPressed: () {
                          setModalState(() => obscureConfirm = !obscureConfirm);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        if (currentController.text.isEmpty ||
                            newController.text.isEmpty ||
                            confirmController.text.isEmpty) {
                          _showSnackBar(
                            'Semua field harus diisi',
                            isError: true,
                          );
                          return;
                        }
                        if (newController.text != confirmController.text) {
                          _showSnackBar(
                            'Password baru tidak cocok',
                            isError: true,
                          );
                          return;
                        }
                        if (newController.text.length < 6) {
                          _showSnackBar(
                            'Password minimal 6 karakter',
                            isError: true,
                          );
                          return;
                        }
                        Navigator.pop(context);
                        _showSnackBar('Fitur ubah password akan segera hadir');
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
                        'Simpan',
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

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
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
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Theme.of(context).brightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
        systemNavigationBarColor: Theme.of(context).scaffoldBackgroundColor,
        systemNavigationBarIconBrightness:
            Theme.of(context).brightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
      ),
      child: Scaffold(
        extendBody: true,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          elevation: 0,
          backgroundColor: Colors.transparent,
          title: Text(
            'Profil',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 22,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          centerTitle: true,
          actions: [
            IconButton(
              icon: Icon(
                Icons.settings_outlined,
                color: Theme.of(context).colorScheme.onSurface,
              ),
              onPressed: () {
                _showSnackBar('Pengaturan');
              },
            ),
          ],
        ),
        body: isLoading
            ? const Center(
                child: CircularProgressIndicator(color: Color(0xFF2962FF)),
              )
            : RefreshIndicator(
                onRefresh: () async {
                  await _loadUserData();
                  await _loadSettings();
                },
                color: const Color(0xFF2962FF),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      _buildProfileHeader(),
                      const SizedBox(height: 24),
                      _buildSection(
                        title: 'Akun',
                        children: [
                          _buildMenuItem(
                            icon: Icons.person_outline,
                            title: 'Edit Profil',
                            subtitle: 'Ubah nama dan email',
                            onTap: _showEditProfileDialog,
                          ),
                          _buildDivider(),
                          _buildMenuItem(
                            icon: Icons.lock_outline,
                            title: 'Keamanan',
                            subtitle: 'Ubah password dan PIN',
                            onTap: _showChangePasswordDialog,
                          ),
                          _buildDivider(),
                          _buildMenuItem(
                            icon: Icons.fingerprint,
                            title: 'Biometrik',
                            subtitle: isBiometricEnabled
                                ? 'Face ID / Fingerprint aktif'
                                : 'Aktifkan login biometrik',
                            trailing: Switch(
                              value: isBiometricEnabled,
                              onChanged: (value) async {
                                setState(() => isBiometricEnabled = value);
                                await storage.write(
                                  key: "biometric",
                                  value: value.toString(),
                                );
                                _showSnackBar(
                                  value
                                      ? 'Biometrik diaktifkan'
                                      : 'Biometrik dinonaktifkan',
                                );
                              },
                              activeThumbColor: const Color(0xFF2962FF),
                            ),
                            onTap: null,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      _buildSection(
                        title: 'Informasi Profil',
                        children: [
                          _buildMenuItem(
                            icon: Icons.phone_outlined,
                            title: 'Nomor Telepon',
                            subtitle: phone.isNotEmpty ? phone : 'Belum diatur',
                            onTap: _showEditProfileDialog,
                          ),
                          _buildDivider(),
                          _buildMenuItem(
                            icon: Icons.cake_outlined,
                            title: 'Tanggal Lahir',
                            subtitle: birthDate.isNotEmpty
                                ? birthDate
                                : 'Belum diatur',
                            onTap: _showEditProfileDialog,
                          ),
                          _buildDivider(),
                          _buildMenuItem(
                            icon: Icons.home_outlined,
                            title: 'Alamat',
                            subtitle: address.isNotEmpty
                                ? address
                                : 'Belum diatur',
                            onTap: _showEditProfileDialog,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      _buildSection(
                        title: 'Preferensi',
                        children: [
                          _buildMenuItem(
                            icon: Icons.notifications_outlined,
                            title: 'Notifikasi',
                            subtitle: isNotificationEnabled
                                ? 'Notifikasi aktif'
                                : 'Notifikasi nonaktif',
                            trailing: Switch(
                              value: isNotificationEnabled,
                              onChanged: (value) async {
                                await AppSettings.instance
                                    .setNotificationsEnabled(value);
                                setState(() => isNotificationEnabled = value);
                                _showSnackBar(
                                  value
                                      ? 'Notifikasi diaktifkan'
                                      : 'Notifikasi dinonaktifkan',
                                );
                              },
                              activeThumbColor: const Color(0xFF2962FF),
                            ),
                            onTap: null,
                          ),
                          _buildDivider(),
                          _buildMenuItem(
                            icon: Icons.dark_mode_outlined,
                            title: 'Tema Gelap',
                            subtitle: isDarkMode
                                ? 'Tema gelap aktif'
                                : 'Tema terang aktif',
                            trailing: Switch(
                              value: isDarkMode,
                              onChanged: (value) async {
                                await AppSettings.instance.setDarkMode(value);
                                setState(() => isDarkMode = value);
                                _showSnackBar(
                                  value
                                      ? 'Tema gelap diaktifkan'
                                      : 'Tema terang diaktifkan',
                                );
                              },
                              activeThumbColor: const Color(0xFF2962FF),
                            ),
                            onTap: null,
                          ),
                          _buildDivider(),
                          _buildMenuItem(
                            icon: Icons.language_outlined,
                            title: 'Bahasa',
                            subtitle: 'Bahasa Indonesia',
                            onTap: () {
                              _showSnackBar('Bahasa: Indonesia');
                            },
                          ),
                          _buildDivider(),
                          _buildMenuItem(
                            icon: Icons.currency_exchange,
                            title: 'Mata Uang',
                            subtitle: currency,
                            onTap: _showEditProfileDialog,
                          ),
                          _buildDivider(),
                          _buildMenuItem(
                            icon: Icons.schedule_outlined,
                            title: 'Timezone',
                            subtitle: timezone,
                            onTap: _showEditProfileDialog,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      _buildSection(
                        title: 'Dukungan',
                        children: [
                          _buildMenuItem(
                            icon: Icons.help_outline,
                            title: 'Pusat Bantuan',
                            subtitle: 'FAQ dan panduan penggunaan',
                            onTap: () {
                              _showSnackBar('Pusat Bantuan');
                            },
                          ),
                          _buildDivider(),
                          _buildMenuItem(
                            icon: Icons.chat_bubble_outline,
                            title: 'Hubungi Kami',
                            subtitle: 'Butuh bantuan? Chat kami',
                            onTap: () {
                              _showSnackBar('Hubungi Kami');
                            },
                          ),
                          _buildDivider(),
                          _buildMenuItem(
                            icon: Icons.star_outline,
                            title: 'Beri Rating',
                            subtitle: 'Beri ulasan di Play Store',
                            onTap: () {
                              _showSnackBar('Beri Rating');
                            },
                          ),
                          _buildDivider(),
                          _buildMenuItem(
                            icon: Icons.share_outlined,
                            title: 'Bagikan Aplikasi',
                            subtitle: 'Ajak teman menggunakan FinTrack',
                            onTap: () {
                              _showSnackBar('Bagikan Aplikasi');
                            },
                          ),
                          _buildDivider(),
                          _buildMenuItem(
                            icon: Icons.info_outline,
                            title: 'Tentang Aplikasi',
                            subtitle: 'Versi 1.0.0',
                            onTap: _showAboutDialog,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      _buildSection(
                        title: 'Data & Privasi',
                        children: [
                          _buildMenuItem(
                            icon: Icons.privacy_tip_outlined,
                            title: 'Kebijakan Privasi',
                            subtitle: 'Baca kebijakan privasi',
                            onTap: () {
                              _showSnackBar('Kebijakan Privasi');
                            },
                          ),
                          _buildDivider(),
                          _buildMenuItem(
                            icon: Icons.description_outlined,
                            title: 'Syarat & Ketentuan',
                            subtitle: 'Baca syarat dan ketentuan',
                            onTap: () {
                              _showSnackBar('Syarat & Ketentuan');
                            },
                          ),
                          _buildDivider(),
                          _buildMenuItem(
                            icon: Icons.delete_outline,
                            title: 'Hapus Akun',
                            subtitle: 'Hapus akun secara permanen',
                            onTap: _showDeleteAccountDialog,
                            color: Colors.red,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Container(
                        width: double.infinity,
                        height: 56,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          gradient: LinearGradient(
                            colors: [Colors.red.shade400, Colors.red.shade300],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.red.withOpacity(0.3),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ElevatedButton(
                          onPressed: _handleLogout,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.logout, color: Colors.white),
                              SizedBox(width: 8),
                              Text(
                                'Logout',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 100),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildProfileHeader() {
    final resolvedAvatarUrl = avatarUrl.isNotEmpty
        ? '${avatarUrl}${avatarUrl.contains('?') ? '&' : '?'}v=$avatarVersion'
        : '';

    return Container(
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
        children: [
          Stack(
            children: [
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                ),
                child: CircleAvatar(
                  radius: 50,
                  backgroundColor: Colors.white,
                  child: ClipOval(
                    child: resolvedAvatarUrl.isNotEmpty
                        ? Image.network(
                            resolvedAvatarUrl,
                            width: 100,
                            height: 100,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return _buildAvatarFallback();
                            },
                          )
                        : _buildAvatarFallback(),
                  ),
                ),
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: GestureDetector(
                  onTap: () {
                    if (!isAvatarBusy) {
                      _showAvatarActionSheet();
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.camera_alt,
                      size: 18,
                      color: Color(0xFF2962FF),
                    ),
                  ),
                ),
              ),
              if (isAvatarBusy)
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.3),
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            name,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            email,
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildStatItem('Transaksi', '48'),
              Container(width: 1, height: 30, color: Colors.white30),
              _buildStatItem('Budget', '3'),
              Container(width: 1, height: 30, color: Colors.white30),
              _buildStatItem('Goals', '2'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAvatarFallback() {
    return Container(
      width: 100,
      height: 100,
      color: Colors.white,
      alignment: Alignment.center,
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : 'U',
        style: const TextStyle(
          fontSize: 40,
          fontWeight: FontWeight.bold,
          color: Color(0xFF2962FF),
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildSection({
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: _panelColor(context),
        borderRadius: BorderRadius.circular(20),
        boxShadow: _panelShadow(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: _titleColor(context),
              ),
            ),
          ),
          ...children,
        ],
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? trailing,
    VoidCallback? onTap,
    Color? color,
  }) {
    final itemColor = color ?? const Color(0xFF2962FF);

    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: itemColor.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: itemColor, size: 22),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: color ?? _titleColor(context),
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 12, color: _mutedColor(context)),
      ),
      trailing:
          trailing ?? Icon(Icons.chevron_right, color: _mutedColor(context)),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    );
  }

  Widget _buildDivider() => Divider(
    height: 1,
    thickness: 1,
    indent: 70,
    endIndent: 16,
    color: Theme.of(context).dividerColor,
  );

  void _showDeleteAccountDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Hapus Akun',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
        ),
        content: const Text(
          'Apakah Anda yakin ingin menghapus akun? Semua data akan hilang secara permanen dan tidak dapat dikembalikan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Batal',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _showSnackBar('Fitur hapus akun akan segera hadir');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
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
  }

  void _showAboutDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.5,
        minChildSize: 0.3,
        maxChildSize: 0.7,
        builder: (context, scrollController) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SingleChildScrollView(
            controller: scrollController,
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF2962FF), Color(0xFF5C8DFF)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.account_balance,
                    color: Colors.white,
                    size: 30,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'FinTrack',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1A237E),
                  ),
                ),
                const SizedBox(height: 4),
                const Text('Versi 1.0.0', style: TextStyle(color: Colors.grey)),
                const SizedBox(height: 16),
                const Text(
                  'Aplikasi pengelola keuangan pribadi',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14),
                ),
                const SizedBox(height: 16),
                const Text(
                  '© 2024 FinTrack. All rights reserved.',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Dibuat dengan ❤️ menggunakan Flutter',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2962FF),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Tutup',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
