import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../utils/session_manager.dart';

class AuthService {
  static const baseUrl = "https://api-app.bayurez.com/api";
  final storage = const FlutterSecureStorage();

  /// LOGIN
  Future<Map<String, dynamic>> login(String email, String password) async {
    final res = await http.post(
      Uri.parse("$baseUrl/login"),
      headers: {
        "Content-Type": "application/json",
        "Accept": "application/json",
      },
      body: jsonEncode({"email": email, "password": password}),
    );

    final data = jsonDecode(res.body);

    if (res.statusCode == 200 && data["status"] == true) {
      await storage.write(key: "token", value: data["data"]["token"]);
      await storage.write(
        key: "refresh_token",
        value: data["data"]["refresh_token"],
      );
      await storage.write(key: "biometric", value: "true");
      await SessionManager.saveLoginTimestamp();
      await SessionManager.updateLastActivity();

      return {"success": true};
    }

    return {"success": false, "message": data["message"]};
  }

  /// REFRESH TOKEN
  Future<String?> refreshToken() async {
    final refreshToken = await storage.read(key: "refresh_token");

    if (refreshToken == null) return null;

    final res = await http.post(
      Uri.parse("$baseUrl/refresh"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"refresh_token": refreshToken}),
    );

    final data = jsonDecode(res.body);

    if (res.statusCode == 200 && data["status"] == true) {
      final newToken = data["data"]["token"];
      await storage.write(key: "token", value: newToken);
      await SessionManager.updateLastActivity();
      return newToken;
    }

    return null;
  }

  /// GET WITH AUTO REFRESH
  Future<http.Response> get(String url) async {
    String? token = await storage.read(key: "token");

    var res = await http.get(
      Uri.parse(url),
      headers: {"Authorization": "Bearer $token"},
    );

    if (res.statusCode == 401) {
      token = await refreshToken();

      if (token != null) {
        res = await http.get(
          Uri.parse(url),
          headers: {"Authorization": "Bearer $token"},
        );
      } else {
        await logout();
        throw Exception("Session expired");
      }
    }

    return res;
  }

  /// LOGOUT
  Future<void> logout() async {
    await SessionManager.clearSession();
  }

  /// GET TOKEN
  Future<String?> getToken() async {
    return await storage.read(key: "token");
  }

  /// BIOMETRIC FLAG
  Future<bool> isBiometricEnabled() async {
    return (await storage.read(key: "biometric")) == "true";
  }
}
