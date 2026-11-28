import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/constants/colors.dart';
import '../../core/utils/snackbar.dart';

class EditDrugScreen extends StatefulWidget {
  final String drugId;
  final Map<String, dynamic> initialData;

  const EditDrugScreen({
    super.key,
    required this.drugId,
    required this.initialData,
  });

  @override
  State<EditDrugScreen> createState() => _EditDrugScreenState();
}

class _EditDrugScreenState extends State<EditDrugScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _dosageController;
  late TextEditingController _ruleController;

  File? _selectedImage;
  String? _existingBase64Image;

  final ImagePicker _picker = ImagePicker();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.initialData['nama_obat'] ?? '',
    );
    _dosageController = TextEditingController(
      text: widget.initialData['dosis'] ?? '',
    );
    _ruleController = TextEditingController(
      text: widget.initialData['aturan_pakai'] ?? '',
    );
    _existingBase64Image = widget.initialData['resep_obat'];
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dosageController.dispose();
    _ruleController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: source,
        imageQuality: 40,
        maxWidth: 1024,
      );

      if (pickedFile != null) {
        setState(() {
          _selectedImage = File(pickedFile.path);
        });
      }
    } catch (e) {
      debugPrint("Gagal mengambil gambar: $e");
    }
  }

  void _showImageSourceOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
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
              title: const Text(
                'Ambil dari Kamera',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.photo_library_rounded,
                color: AppColors.primary,
              ),
              title: const Text(
                'Pilih dari Galeri',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _updateDrug() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    try {
      String finalImageBase64 = _existingBase64Image ?? '';

      if (_selectedImage != null) {
        final imageBytes = await _selectedImage!.readAsBytes();
        finalImageBase64 = base64Encode(imageBytes);
      }

      String nameDrugInput = _nameController.text.trim();
      if (nameDrugInput.isNotEmpty) {
        nameDrugInput =
            nameDrugInput[0].toUpperCase() + nameDrugInput.substring(1);
      }

      final String? currentUid = FirebaseAuth.instance.currentUser?.uid;

      final allDrugs = await FirebaseFirestore.instance
          .collection('obat')
          .where('pengguna_id', isEqualTo: currentUid)
          .get();

      bool isDuplicate = false;
      for (var doc in allDrugs.docs) {
        final String existingName = (doc.data()['nama_obat'] ?? '')
            .toString()
            .toLowerCase();
        if (existingName == nameDrugInput.toLowerCase() &&
            doc.id != widget.drugId) {
          isDuplicate = true;
          break;
        }
      }

      if (isDuplicate) {
        if (mounted) {
          showSnackbar(
            context,
            'Obat $nameDrugInput sudah ada!',
            isError: true,
          );
          setState(() => _isLoading = false);
        }
        return;
      }

      await FirebaseFirestore.instance
          .collection('obat')
          .doc(widget.drugId)
          .update({
            'nama_obat': nameDrugInput,
            'dosis': _dosageController.text.trim(),
            'aturan_pakai': _ruleController.text.trim(),
            'resep_obat': finalImageBase64,
            'updated_at': FieldValue.serverTimestamp(),
          });

      await FirebaseFirestore.instance.collection('notifikasi').add({
        'pengguna_id': currentUid,
        'title': 'Obat Diperbarui',
        'message': 'Data obat $nameDrugInput berhasil diperbarui.',
        'type': 'system',
        'status': 'info',
        'is_read': false,
        'created_at': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        showSnackbar(context, 'Obat berhasil diperbarui!');
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        showSnackbar(context, 'Gagal memperbarui obat: $e', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool hasExistingImage =
        _existingBase64Image != null && _existingBase64Image!.isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.primaryLight,
      appBar: AppBar(
        title: const Text(
          'Edit Obat',
          style: TextStyle(
            fontWeight: FontWeight.w700,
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
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Unggah Foto Resep Obat',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: _showImageSourceOptions,
                      child: Container(
                        width: double.infinity,
                        height: 160,
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.accent.withValues(alpha: 0.3),
                            width: 1.5,
                          ),
                        ),
                        child: _selectedImage != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: Image.file(
                                  _selectedImage!,
                                  fit: BoxFit.cover,
                                  width: double.infinity,
                                ),
                              )
                            : hasExistingImage
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(16),
                                    child: Image.memory(
                                      base64Decode(_existingBase64Image!),
                                      fit: BoxFit.cover,
                                      width: double.infinity,
                                    ),
                                  )
                                : const Column(
                                    mainAxisAlignment:
                                        MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.add_photo_alternate_rounded,
                                        color: AppColors.accent,
                                        size: 40,
                                      ),
                                      SizedBox(height: 8),
                                      Text(
                                        'Ketuk untuk ubah foto resep',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                      ),
                    ),
                    if (_selectedImage != null || hasExistingImage)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () => setState(() {
                            _selectedImage = null;
                            _existingBase64Image = '';
                          }),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: AppColors.danger,
                          ),
                          label: const Text(
                            'Hapus foto',
                            style: TextStyle(color: AppColors.danger),
                          ),
                        ),
                      ),
                    const SizedBox(height: 20),

                    _buildLabel('Masukkan Nama Obat'),
                    const SizedBox(height: 8),
                    _buildTextField(
                      controller: _nameController,
                      hint: 'Misal: Paracetamol',
                      errorText: 'Nama obat tidak boleh kosong',
                      capitalization: TextCapitalization.sentences,
                    ),
                    const SizedBox(height: 20),

                    _buildLabel('Masukkan Dosis Obat'),
                    const SizedBox(height: 8),
                    _buildTextField(
                      controller: _dosageController,
                      hint: 'Misal: 500mg',
                      errorText: 'Dosis obat tidak boleh kosong',
                    ),
                    const SizedBox(height: 20),

                    _buildLabel('Masukkan Aturan Pakai'),
                    const SizedBox(height: 8),
                    _buildTextField(
                      controller: _ruleController,
                      hint: 'Misal: 3 kali sehari, sesudah makan',
                      errorText: 'Aturan pakai tidak boleh kosong',
                    ),
                    const SizedBox(height: 32),

                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: _updateDrug,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.surface,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Perbarui Data Obat',
                          style: TextStyle(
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

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required String errorText,
    TextCapitalization capitalization = TextCapitalization.none,
  }) {
    return TextFormField(
      controller: controller,
      textCapitalization: capitalization,
      style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
      validator: (value) =>
          (value == null || value.trim().isEmpty) ? errorText : null,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(
          fontSize: 13,
          color: AppColors.textSecondary,
        ),
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.5),
        ),
      ),
    );
  }
}