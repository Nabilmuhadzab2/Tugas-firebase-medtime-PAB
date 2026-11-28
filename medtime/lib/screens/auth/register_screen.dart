import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/constants/colors.dart';
import '../../core/utils/snackbar.dart';
import 'field.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}
class _RegisterScreenState extends State<RegisterScreen> {

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmationController = TextEditingController();


  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmation = true;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmationController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (_nameController.text.isEmpty ||
        _emailController.text.isEmpty ||
        _passwordController.text.isEmpty ||
        _confirmationController.text.isEmpty) {
      showSnackbar(context, 'Semua field harus diisi!', isError: true);
      return;
    }
    if (_passwordController.text.length < 6) {
      showSnackbar(context, 'Password minimal 6 karakter!', isError: true);
      return;
    }
    if (_passwordController.text != _confirmationController.text) {
      showSnackbar(context, 'Password tidak sama!', isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      UserCredential userCredential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      User? user = userCredential.user;
      if (user != null) {
        await user.sendEmailVerification();

        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .set({
          'uid': user.uid,
          'nama': _nameController.text.trim(),
          'email': _emailController.text.trim(),
          'foto_profil': '',
          'fcm_token': '',
          'created_at': Timestamp.now(),
        })
            .timeout(
          const Duration(seconds: 10),
          onTimeout: () {
            throw Exception("Koneksi timeout!");
          },
        );
        await user.updateDisplayName(_nameController.text.trim());
      }
      setState(() => _isLoading = false);

      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Icon(
              Icons.mark_email_read_outlined,
              color: AppColors.primary,
              size: 56,
            ), // Icon
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Registrasi Berhasil!',
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 18,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Link verifikasi dikirim ke\n${_emailController.text.trim()}\n\nCek email sebelum login.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.accent, fontSize: 13),
                ),
              ],
            ),
            actions: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop();

                    if (mounted) {
                      Navigator.pop(context);
                    }
                  },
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
      setState(() => _isLoading = false);

      String message = 'Terjadi kesalahan';
      if (e.code == 'email-already-in-use') {
        message = 'Email sudah terdaftar!';
      } else if (e.code == 'invalid-email') {
        message = 'Format email tidak valid!';
      } else if (e.code == 'weak-password') {
        message = 'Password terlalu lemah!';
      }
      if (mounted) {
        showSnackbar(context, message, isError: true);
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
            ), // BoxDecoration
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
                        'Buat akun baru',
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
                        label: 'NAMA LENGKAP',
                        icon: Icons.account_circle_outlined,
                        controller: _nameController,
                        hint: 'Masukkan nama lengkap',
                      ),
                      const SizedBox(height: 14),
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
                        hint: 'Minimal 6 karakter',
                        isPassword: true,
                        obscure: _obscurePassword,
                        onToggle: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                      ),
                      const SizedBox(height: 14),
                      buildField(
                        label: 'KONFIRMASI PASSWORD',
                        icon: Icons.shield_outlined,
                        controller: _confirmationController,
                        hint: 'Ulangi password',
                        isPassword: true,
                        obscure: _obscureConfirmation,
                        onToggle: () => setState(
                          () => _obscureConfirmation = !_obscureConfirmation,
                        ),
                      ),
                      const SizedBox(height: 22),

                      // Tombol daftar
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: ElevatedButton.icon(
                          onPressed: _isLoading ? null : _register,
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
                                  Icons.person_add_outlined,
                                  color: AppColors.surface,
                                  size: 20,
                                ),
                          label: Text(
                            _isLoading ? 'Mendaftarkan...' : 'Daftar sekarang',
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

                      // Divider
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
                            'Sudah punya akun? ',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.accent,
                            ),
                          ),
                          GestureDetector(
                            onTap: () => Navigator.pop(context),
                            child: const Text(
                              'Masuk di sini',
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
                  ), // Row
                ),
              ],
            ), 
          ), 
        ), 
      ),
    ); 
  }
}