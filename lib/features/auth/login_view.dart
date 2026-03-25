/// Halaman Login (UI Layer)
///
/// Bertanggung jawab untuk:
/// 1. Menampilkan form login (username & password)
/// 2. Validasi input dari user
/// 3. Menampilkan feedback (error / snackbar)
/// 4. Navigasi ke halaman utama jika login berhasil
///
/// Sesuai prinsip SRP:
/// - Hanya menangani tampilan & interaksi user
/// - Semua logic diproses oleh LoginController
///
/// Konsep yang digunakan:
/// - State Management sederhana (setState)
/// - Navigation (pushReplacement) → Modul 2
/// - UX Feedback (SnackBar)

import 'package:flutter/material.dart';
import 'package:logbook_app_031/features/auth/login_controller.dart';
import 'package:logbook_app_031/features/logbook/log_view.dart';
import 'dart:async';

class LoginView extends StatefulWidget {
  const LoginView({super.key});
  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  /// Controller logic
  final LoginController _controller = LoginController();

  /// Controller input user
  final TextEditingController _userController = TextEditingController();
  final TextEditingController _passController = TextEditingController();

  /// State error untuk validasi UI
  String? _errorUser;
  String? _errorPass;

  /// State untuk toggle password visibility
  bool _obscureText = true;

  /// Countdown saat login terkunci
  int _secondsRemaining = 0;
  Timer? _countdownTimer;

  /// Fungsi utama saat tombol login ditekan
  void _handleLogin() {
    /// Validasi input kosong
    setState(() {
      _errorUser = _userController.text.isEmpty
          ? "Username tidak boleh kosong"
          : null;
      _errorPass = _passController.text.isEmpty
          ? "Password tidak boleh kosong"
          : null;
    });

    if (_errorUser == null && _errorPass == null) {
      String user = _userController.text;
      String pass = _passController.text;

      /// Delegasi ke controller (logic)
      bool isSuccess = _controller.login(user, pass);

      if (isSuccess) {
        /// Ambil data user untuk session
        Map<String, dynamic> userData = _controller.getUser(user)!;

        /// Navigasi ke halaman utama
        /// pushReplacement agar tidak bisa kembali ke login
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) =>
                LogView(currentUser: {"username": user, ...userData}),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();

        /// Tampilkan error ke user (UX Feedback)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _controller.isLocked
                  ? "Terlalu banyak percobaan. Coba lagi dalam 10 detik."
                  : "Login gagal. Pastikan username dan password benar.",
            ),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );

        /// Jika terkunci → jalankan countdown UI
        if (_controller.isLocked) {
          _startCountdown(10);
        }
      }
      setState(() {});
    }
  }

  /// Countdown timer untuk lock login
  void _startCountdown(int seconds) {
    setState(() {
      _secondsRemaining = seconds;
    });

    _countdownTimer?.cancel();

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsRemaining > 0) {
        setState(() {
          _secondsRemaining--;
        });
      } else {
        timer.cancel();
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    /// Membersihkan resource (Best Practice)
    _countdownTimer?.cancel();
    _userController.dispose();
    _passController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.lock_person_rounded,
                size: 80,
                color: Colors.blueGrey,
              ),
              const SizedBox(height: 10),
              const Text(
                "Welcome Back",
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.blueGrey,
                ),
              ),
              const Text(
                "Login ke akun LogBook Anda",
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 30),

              Card(
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    children: [
                      TextField(
                        controller: _userController,
                        decoration: InputDecoration(
                          labelText: "Username",
                          prefixIcon: const Icon(Icons.person_outline),
                          errorText: _errorUser,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      TextField(
                        controller: _passController,
                        obscureText: _obscureText,
                        decoration: InputDecoration(
                          labelText: "Password",
                          prefixIcon: const Icon(Icons.lock_outline),
                          errorText: _errorPass,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureText
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                            onPressed: () =>
                                setState(() => _obscureText = !_obscureText),
                          ),
                        ),
                      ),
                      const SizedBox(height: 30),

                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: _controller.isLocked ? null : _handleLogin,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blueGrey,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: Text(
                            _controller.isLocked
                                ? "Terkunci (${_secondsRemaining}s)"
                                : "MASUK",
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
