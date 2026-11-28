import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../core/constants/colors.dart';
import '../core/utils/snackbar.dart';
import '../core/utils/schedule_status.dart';

class AddScheduleScreen extends StatefulWidget {
  const AddScheduleScreen({super.key});

  @override
  State<AddScheduleScreen> createState() => _AddScheduleScreenState();
}

class _AddScheduleScreenState extends State<AddScheduleScreen> {
  final _formKey = GlobalKey<FormState>();

  String? _selectedObatId;
  String? _selectedObatName;

  DateTime? _startDate;
  DateTime? _endDate;
  TimeOfDay? _selectedTime;

  bool _isLoading = false;

  // Format jam 24 jam "HH:mm" (contoh: 14:10)
  String _formatTime24(TimeOfDay t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  // Time picker 24 jam (tanpa AM/PM)
  Future<TimeOfDay?> _pickTime24(TimeOfDay? initial) {
    return showTimePicker(
      context: context,
      initialTime: initial ?? TimeOfDay.now(),
      builder: (pickerContext, child) {
        return MediaQuery(
          data: MediaQuery.of(pickerContext)
              .copyWith(alwaysUse24HourFormat: true),
          child: child!,
        );
      },
    );
  }

  Future<void> _saveSchedules() async {
    if (!_formKey.currentState!.validate() ||
        _selectedObatId == null ||
        _startDate == null ||
        _endDate == null ||
        _selectedTime == null) {
      showSnackbar(
        context,
        'Lengkapi obat, tanggal mulai/selesai, dan waktu penggunaan!',
        isError: true,
      );
      return;
    }

    final DateTime normalizedStart = DateTime(
      _startDate!.year,
      _startDate!.month,
      _startDate!.day,
    );
    final DateTime normalizedEnd = DateTime(
      _endDate!.year,
      _endDate!.month,
      _endDate!.day,
    );

    if (normalizedEnd.isBefore(normalizedStart)) {
      showSnackbar(
        context,
        'Tanggal selesai tidak boleh lebih awal dari tanggal mulai!',
        isError: true,
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final User? currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        throw Exception('User belum login.');
      }

      final String uid = currentUser.uid;
      final WriteBatch batch = FirebaseFirestore.instance.batch();
      final DateTime sekarangGlobal = DateTime.now();
      // Selalu simpan format 24 jam "HH:mm"
      final String stringJamFormatted = _formatTime24(_selectedTime!);

      DateTime currentDay = normalizedStart;
      while (!currentDay.isAfter(normalizedEnd)) {
        final Timestamp dayTimestamp = Timestamp.fromDate(currentDay);

        final duplicateCheck = await FirebaseFirestore.instance
            .collection('jadwal')
            .where('pengguna_id', isEqualTo: uid)
            .where('obat_id', isEqualTo: _selectedObatId)
            .where('tanggal', isEqualTo: dayTimestamp)
            .where('jam', isEqualTo: stringJamFormatted)
            .limit(1)
            .get();

        if (duplicateCheck.docs.isNotEmpty) {
          if (mounted) {
            final String tglFormat =
                DateFormat('dd MMM yyyy').format(currentDay);
            showSnackbar(
              context,
              'Jadwal $_selectedObatName pada $tglFormat jam $stringJamFormatted sudah tersedia!',
              isError: true,
            );
            setState(() => _isLoading = false);
          }
          return;
        }

        final DocumentReference jadwalRef =
            FirebaseFirestore.instance.collection('jadwal').doc();

        final DateTime exactTime = DateTime(
          currentDay.year,
          currentDay.month,
          currentDay.day,
          _selectedTime!.hour,
          _selectedTime!.minute,
        );

        String statusHariIni = 'mendatang';
        if (exactTime
            .add(const Duration(minutes: ScheduleStatus.graceMinutes))
            .isBefore(sekarangGlobal)) {
          statusHariIni = 'terlewat';
        }

        batch.set(jadwalRef, {
          'pengguna_id': uid,
          'obat_id': _selectedObatId,
          'obat_nama': _selectedObatName,
          'tanggal': dayTimestamp,
          'jam': stringJamFormatted,
          'status': statusHariIni,
          'created_at': FieldValue.serverTimestamp(),
        });

        final DocumentReference notifRef =
            FirebaseFirestore.instance.collection('notifikasi').doc();

        batch.set(notifRef, {
          'pengguna_id': uid,
          'title': 'Waktunya Minum Obat! 💊',
          'message': 'Jangan lupa minum $_selectedObatName sekarang ya.',
          'type': 'reminder',
          'status': statusHariIni == 'terlewat' ? 'terlewatkan' : 'pending',
          'is_read': false,
          'created_at': FieldValue.serverTimestamp(),
          'waktu_tampil': Timestamp.fromDate(exactTime),
          'jadwal_id': jadwalRef.id,
        });

        currentDay = DateTime(
          currentDay.year,
          currentDay.month,
          currentDay.day + 1,
        );
      }

      await batch.commit();

      if (!mounted) return;
      showSnackbar(context, 'Jadwal berhasil disimpan!');
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      showSnackbar(context, 'Gagal menyimpan jadwal: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _pickDate({required bool isStart}) async {
    final DateTime initialDate = isStart
        ? (_startDate ?? DateTime.now())
        : (_endDate ?? _startDate ?? DateTime.now());

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(2100),
    );

    if (picked != null && mounted) {
      setState(() {
        if (isStart) {
          _startDate = picked;
          if (_endDate != null && _endDate!.isBefore(picked)) {
            _endDate = picked;
          }
        } else {
          _endDate = picked;
        }
      });
    }
  }

  Future<void> _pickTime() async {
    // Picker 24 jam: ketik 14 : 10 langsung valid
    final TimeOfDay? picked = await _pickTime24(_selectedTime);

    if (picked != null && mounted) {
      setState(() {
        _selectedTime = picked;
      });
    }
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: GoogleFonts.poppins(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  Widget _buildObatDropdown() {
    final String? uid = FirebaseAuth.instance.currentUser?.uid;

    if (uid == null) {
      return const Text('Silakan login terlebih dahulu.');
    }

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('obat')
          .where('pengguna_id', isEqualTo: uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LinearProgressIndicator();
        }

        final docs = snapshot.data?.docs ?? [];
        final items = docs.map((doc) {
          final Map<String, dynamic> data =
              (doc.data() as Map<String, dynamic>?) ?? {};
          final String namaObat =
              (data['nama_obat'] ?? data['nama'] ?? 'Obat').toString();
          return DropdownMenuItem<String>(
            value: doc.id,
            child: Text(namaObat),
          );
        }).toList();

        final String? initialValue =
            items.any((item) => item.value == _selectedObatId)
                ? _selectedObatId
                : null;

        return DropdownButtonFormField<String>(
          key: ValueKey('add_obat_${initialValue ?? 'none'}_${items.length}'),
          initialValue: initialValue,
          hint: const Text('Pilih obat'),
          decoration: InputDecoration(
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          items: items,
          validator: (value) => value == null ? 'Wajib memilih obat' : null,
          onChanged: (value) {
            QueryDocumentSnapshot<Object?>? selectedDoc;
            for (final d in docs) {
              if (d.id == value) {
                selectedDoc = d;
                break;
              }
            }
            final Map<String, dynamic> data =
                (selectedDoc?.data() as Map<String, dynamic>?) ?? {};
            setState(() {
              _selectedObatId = value;
              _selectedObatName =
                  (data['nama_obat'] ?? data['nama'] ?? 'Obat').toString();
            });
          },
        );
      },
    );
  }

  Widget _buildDatePickerTile(String label, DateTime? value, bool isStart) {
    final String formatted =
        value != null ? DateFormat('dd MMM yyyy').format(value) : 'Pilih $label';

    return InkWell(
      onTap: () => _pickDate(isStart: isStart),
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: AppColors.surface,
          suffixIcon: const Icon(Icons.calendar_today_outlined),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(
          formatted,
          style: GoogleFonts.poppins(fontSize: 14),
        ),
      ),
    );
  }

  Widget _buildTimePickerTile() {
    final String formatted =
        _selectedTime != null ? _formatTime24(_selectedTime!) : 'Pilih Jam';

    return InkWell(
      onTap: _pickTime,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Jam Minum Obat',
          filled: true,
          fillColor: AppColors.surface,
          suffixIcon: const Icon(Icons.access_time),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(
          formatted,
          style: GoogleFonts.poppins(fontSize: 14),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
            'Tambah Jadwal',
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
                    _buildSectionTitle('Pilih Obat'),
                    _buildObatDropdown(),
                    const SizedBox(height: 20),
                    _buildSectionTitle('Rentang Tanggal'),
                    _buildDatePickerTile('Tanggal Mulai', _startDate, true),
                    const SizedBox(height: 12),
                    _buildDatePickerTile('Tanggal Selesai', _endDate, false),
                    const SizedBox(height: 20),
                    _buildSectionTitle('Waktu Penggunaan'),
                    _buildTimePickerTile(),
                    const SizedBox(height: 36),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.surface,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _saveSchedules,
                        child: Text(
                          'Simpan Jadwal',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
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