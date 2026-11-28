import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/constants/colors.dart';
import '../../core/utils/snackbar.dart';

class EditProfileScreen extends StatefulWidget {
  final Map<String, dynamic> initialData;

  const EditProfileScreen({
    super.key,
    required this.initialData,
  });

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _namaController;
  late final TextEditingController _emailController;
  late final TextEditingController _joinedController;

  final ImagePicker _picker = ImagePicker();
  Uint8List? _newImageBytes;
  String _existingBase64 = '';
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    final User? user = FirebaseAuth.instance.currentUser;
    _namaController = TextEditingController(
      text: (widget.initialData['nama'] ?? '').toString(),
    );
    _emailController = TextEditingController(
      text: (widget.initialData['email'] ?? user?.email ?? '').toString(),
    );
    _joinedController = TextEditingController(
      text: (widget.initialData['bergabung_sejak'] ?? '-').toString(),
    );
    _existingBase64 = (widget.initialData['foto_profil'] ?? '').toString();
  }

  @override
  void dispose() {
    _namaController.dispose();
    _emailController.dispose();
    _joinedController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        imageQuality: 45,
        maxWidth: 600,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _newImageBytes = bytes;
      });
    } catch (e) {
      if (!mounted) return;
      showSnackbar(context, 'Gagal memilih foto: $e', isError: true);
    }
  }

  void _showPhotoPickerSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(
                Icons.camera_alt_rounded,
                color: AppColors.primary,
              ),
              title: Text(
                'Ambil dari Kamera',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w500),
              ),
              onTap: () {
                Navigator.pop(context);
                _pickPhoto(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.photo_library_rounded,
                color: AppColors.primary,
              ),
              title: Text(
                'Pilih dari Galeri',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w500),
              ),
              onTap: () {
                Navigator.pop(context);
                _pickPhoto(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  ImageProvider? _resolvePreviewImage() {
    if (_newImageBytes != null) {
      return MemoryImage(_newImageBytes!);
    }
    if (_existingBase64.isNotEmpty) {
      try {
        final clean = _existingBase64.contains(',')
            ? _existingBase64.split(',').last
            : _existingBase64;
        return MemoryImage(base64Decode(clean));
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      showSnackbar(context, 'Sesi login tidak valid.', isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final String namaBaru = _namaController.text.trim();
      final String fotoFinal = _newImageBytes != null
          ? base64Encode(_newImageBytes!)
          : _existingBase64;

      await user.updateDisplayName(namaBaru);

      await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
        {
          'nama': namaBaru,
          'email': user.email,
          'foto_profil': fotoFinal,
          'updated_at': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      if (!mounted) return;
      showSnackbar(context, 'Profil berhasil diperbarui!');
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      showSnackbar(context, 'Gagal memperbarui profil: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Widget _buildFieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label,
        style: GoogleFonts.poppins(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  Widget _buildReadOnlyField(TextEditingController controller, IconData icon) {
    return TextFormField(
      controller: controller,
      readOnly: true,
      style: GoogleFonts.poppins(
        fontSize: 14,
        color: AppColors.textSecondary,
      ),
      decoration: InputDecoration(
        filled: true,
        fillColor: AppColors.surface.withValues(alpha: 0.65),
        prefixIcon: Icon(
          icon,
          size: 20,
          color: AppColors.textSecondary,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ImageProvider? previewImage = _resolvePreviewImage();

    return Theme(
      data: Theme.of(context).copyWith(
        textTheme: GoogleFonts.poppinsTextTheme(Theme.of(context).textTheme),
        primaryTextTheme: GoogleFonts.poppinsTextTheme(
          Theme.of(context).primaryTextTheme,
        ),
      ),
      child: Scaffold(
        backgroundColor: AppColors.primaryLight,
        appBar: AppBar(
          title: Text(
            'Edit Profil',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w600,
              fontSize: 18,
              color: AppColors.surface,
            ),
          ),
          backgroundColor: AppColors.primary,
          elevation: 0,
          iconTheme: const IconThemeData(color: AppColors.surface),
          centerTitle: true,
        ),
        body: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              )
            : Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    Center(
                      child: Stack(
                        children: [
                          Container(
                            width: 108,
                            height: 108,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.surface,
                              border: Border.all(
                                color: AppColors.primary.withValues(alpha: 0.25),
                                width: 2,
                              ),
                            ),
                            child: CircleAvatar(
                              radius: 52,
                              backgroundColor: AppColors.surface,
                              backgroundImage: previewImage,
                              child: previewImage == null
                                  ? const Icon(
                                      Icons.person_rounded,
                                      size: 56,
                                      color: AppColors.primary,
                                    )
                                  : null,
                            ),
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: _showPhotoPickerSheet,
                              child: Container(
                                width: 36,
                                height: 36,
                                decoration: const BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.camera_alt_rounded,
                                  size: 18,
                                  color: AppColors.surface,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),
                    _buildFieldLabel('Nama Lengkap'),
                    TextFormField(
                      controller: _namaController,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        color: AppColors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Masukkan nama lengkap',
                        filled: true,
                        fillColor: AppColors.surface,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: AppColors.primary,
                            width: 1.5,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Nama lengkap wajib diisi';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 18),
                    _buildFieldLabel('Email (Tidak dapat diubah)'),
                    _buildReadOnlyField(
                      _emailController,
                      Icons.mail_outline_rounded,
                    ),
                    const SizedBox(height: 18),
                    _buildFieldLabel('Bergabung Sejak (Tidak dapat diubah)'),
                    _buildReadOnlyField(
                      _joinedController,
                      Icons.calendar_today_outlined,
                    ),
                    const SizedBox(height: 32),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.surface,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _saveProfile,
                        child: Text(
                          'Simpan Perubahan',
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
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