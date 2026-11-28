import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/constants/colors.dart';
import 'register_screen.dart';
import '../main/main_screen.dart';
import '../../core/utils/snackbar.dart';
import 'field.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      showSnackbar(context, 'Semua field harus diisi!', isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      UserCredential userCredential = await FirebaseAuth.instance
          .signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      User? user = userCredential.user;

      if (user != null && !user.emailVerified) {
        // Kirim ulang link verifikasi lalu keluar
        try {
          await user.sendEmailVerification();
        } catch (_) {}
        await FirebaseAuth.instance.signOut();
        if (!mounted) return;
        setState(() => _isLoading = false);
        showSnackbar(
          context,
          'Email belum diverifikasi! Link verifikasi baru sudah dikirim, cek inbox/spam.',
          isError: true,
        );
        return;
      }

      setState(() => _isLoading = false);

      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const MainScreen()),
        );
        messenger.showSnackBar(
          SnackBar(
            content: const Text('Login berhasil!'),
            backgroundColor: Colors.green.shade700,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _isLoading = false);

      debugPrint('LOGIN ERROR code=${e.code} message=${e.message}');
      String message;
      switch (e.code) {
        case 'user-not-found':
          message = 'Akun tidak ditemukan.';
          break;
        case 'wrong-password':
        case 'invalid-credential':
          message = 'Email atau password salah!';
          break;
        case 'invalid-email':
          message = 'Format email tidak valid!';
          break;
        case 'user-disabled':
          message = 'Akun ini telah dinonaktifkan.';
          break;
        case 'too-many-requests':
          message = 'Terlalu banyak percobaan. Coba lagi nanti.';
          break;
        case 'network-request-failed':
          message = 'Tidak ada koneksi internet.';
          break;
        case 'operation-not-allowed':
          message =
              'Login Email/Password belum diaktifkan di Firebase Console (Authentication > Sign-in method).';
          break;
        case 'invalid-api-key':
        case 'app-not-authorized':
          message =
              'Konfigurasi Firebase tidak cocok dengan aplikasi (cek google-services.json & firebase_options.dart).';
          break;
        default:
          message =
              'Error (${e.code}): ${e.message ?? 'Terjadi kesalahan'}';
      }

      if (mounted) {
        showSnackbar(context, message, isError: true);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
      debugPrint('LOGIN ERROR tak terduga: $e');
      if (mounted) {
        showSnackbar(context, 'Error tak terduga: $e', isError: true);
      }
    }
  }

  Future<void> _resetPassword() async {
    if (_emailController.text.trim().isEmpty) {
      showSnackbar(context, 'Masukkan email terlebih dahulu!', isError: true);
      return;
    }

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(
        email: _emailController.text.trim(),
      );
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Icon(
              Icons.mark_email_read_outlined,
              color: AppColors.primary,
              size: 56,
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Email Terkirim!',
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 18,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Link reset password dikirim ke\n${_emailController.text.trim()}\n\nCek inbox atau folder spam.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.accent, fontSize: 13),
                ),
              ],
            ),
            actions: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'OK, Mengerti',
                    style: TextStyle(color: AppColors.surface),
                  ),
                ),
              ),
            ],
          ),
        );
      }
    } on FirebaseAuthException catch (e) {
      String message =
          'Error (${e.code}): ${e.message ?? 'Gagal mengirim email reset.'}';
      if (e.code == 'user-not-found') {
        message = 'Email tidak terdaftar!';
      }
      if (mounted) {
        showSnackbar(context, message, isError: true);
      }
    } catch (e) {
      if (mounted) {
        showSnackbar(context, 'Error tak terduga: $e', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primaryLight,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.primaryLight),
            ),
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: 32,
                    horizontal: 24,
                  ),
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(16),
                    ),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: AppColors.surface.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.vaccines_outlined,
                          size: 28,
                          color: AppColors.surface,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'MedTime',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppColors.surface,
                          letterSpacing: 0.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Masuk ke akun kamu',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.surface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      buildField(
                        label: 'EMAIL',
                        icon: Icons.alternate_email,
                        controller: _emailController,
                        hint: 'contoh@email.com',
                        keyboard: TextInputType.emailAddress,
                      ),
                      const SizedBox(height: 14),
                      buildField(
                        label: 'PASSWORD',
                        icon: Icons.shield_outlined,
                        controller: _passwordController,
                        hint: 'Masukkan password',
                        isPassword: true,
                        obscure: _obscurePassword,
                        onToggle: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _resetPassword,
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.accent,
                            padding: const EdgeInsets.only(top: 4),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text(
                            'Lupa password?',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: ElevatedButton.icon(
                          onPressed: _isLoading ? null : _login,
                          icon: _isLoading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    color: AppColors.surface,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.login_outlined,
                                  color: AppColors.surface,
                                  size: 20,
                                ),
                          label: Text(
                            _isLoading ? 'Masuk...' : 'Masuk',
                            style: const TextStyle(
                              color: AppColors.surface,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            elevation: 0,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Row(
                          children: const [
                            Expanded(
                              child: Divider(color: AppColors.primaryLight),
                            ),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 10),
                              child: Text(
                                'atau',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.accent,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Divider(color: AppColors.primaryLight),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            'Belum punya akun? ',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.accent,
                            ),
                          ),
                          GestureDetector(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const RegisterScreen(),
                              ),
                            ),
                            child: const Text(
                              'Daftar di sini',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  decoration: const BoxDecoration(
                    border: Border(
                      top: BorderSide(color: AppColors.primaryLight),
                    ),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.lock_outline,
                        size: 13,
                        color: AppColors.accent,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Data kamu aman & terenkripsi',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.accent,
                        ),
                      ),
                    ],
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