import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../core/constants/colors.dart';
import '../core/utils/snackbar.dart';
import '../core/utils/schedule_status.dart';

class EditScheduleScreen extends StatefulWidget {
  final String scheduleId;
  final Map<String, dynamic> initialData;

  const EditScheduleScreen({
    super.key,
    required this.scheduleId,
    required this.initialData,
  });

  @override
  State<EditScheduleScreen> createState() => _EditScheduleScreenState();
}

class _EditScheduleScreenState extends State<EditScheduleScreen> {
  final _formKey = GlobalKey<FormState>();

  String? _selectedObatId;
  String? _selectedObatName;
  DateTime? _scheduleDate;
  TimeOfDay? _selectedTime;
  String _selectedStatus = 'mendatang';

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

  // Baca jam dari Firestore: mendukung "14:10" maupun data lama "2:10 PM"
  TimeOfDay? _parseTime(String? raw) {
    if (raw == null) return null;
    final s = raw.trim().toUpperCase();
    if (s.isEmpty) return null;
    final bool isPm = s.contains('PM');
    final bool isAm = s.contains('AM');
    final parts = s.replaceAll(RegExp(r'[^0-9:]'), '').split(':');
    if (parts.length < 2) return null;
    int? hour = int.tryParse(parts[0]);
    final int? minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    if (isPm && hour < 12) hour += 12;
    if (isAm && hour == 12) hour = 0;
    if (hour > 23 || minute > 59) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  @override
  void initState() {
    super.initState();
    _selectedObatId = widget.initialData['obat_id']?.toString();
    _selectedObatName = widget.initialData['obat_nama']?.toString();
    _selectedStatus = (widget.initialData['status'] ?? 'mendatang').toString();

    final dynamic rawDate = widget.initialData['tanggal'];
    if (rawDate is Timestamp) {
      _scheduleDate = rawDate.toDate();
    } else if (rawDate is DateTime) {
      _scheduleDate = rawDate;
    }

    // Mendukung "14:10" maupun data lama "2:10 PM"
    _selectedTime = _parseTime(widget.initialData['jam']?.toString());
  }

  bool _isWaktuTerlewat(DateTime? tanggal, TimeOfDay? jam) {
    if (tanggal == null || jam == null) return false;

    final DateTime sekarang = DateTime.now();
    final DateTime waktuJadwal = DateTime(
      tanggal.year,
      tanggal.month,
      tanggal.day,
      jam.hour,
      jam.minute,
    );

    return waktuJadwal
        .add(const Duration(minutes: ScheduleStatus.graceMinutes))
        .isBefore(sekarang);
  }

  void _checkAndUpdateStatus() {
    setState(() {
      final bool terlewat = _isWaktuTerlewat(_scheduleDate, _selectedTime);
      if (terlewat) {
        if (_selectedStatus == 'mendatang' || _selectedStatus == 'selesai') {
          _selectedStatus = 'terlewat';
        }
      } else {
        if (_selectedStatus == 'terlewat' || _selectedStatus == 'selesai') {
          _selectedStatus = 'mendatang';
        }
      }
    });
  }

  Future<void> _updateSchedule() async {
    if (!_formKey.currentState!.validate() ||
        _selectedObatId == null ||
        _scheduleDate == null ||
        _selectedTime == null) {
      return;
    }

    setState(() => _isLoading = true);

    try {
      final String? uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) {
        throw Exception('User belum login.');
      }

      // Selalu simpan format 24 jam "HH:mm"
      final String stringJamFormatted = _formatTime24(_selectedTime!);
      final DateTime normalizedDate = DateTime(
        _scheduleDate!.year,
        _scheduleDate!.month,
        _scheduleDate!.day,
      );

      final duplicateCheck = await FirebaseFirestore.instance
          .collection('jadwal')
          .where('pengguna_id', isEqualTo: uid)
          .where('obat_id', isEqualTo: _selectedObatId)
          .where('tanggal', isEqualTo: Timestamp.fromDate(normalizedDate))
          .where('jam', isEqualTo: stringJamFormatted)
          .get();

      bool isDuplicate = false;
      for (var doc in duplicateCheck.docs) {
        if (doc.id != widget.scheduleId) {
          isDuplicate = true;
          break;
        }
      }

      if (isDuplicate) {
        if (mounted) {
          showSnackbar(
            context,
            'Jadwal dengan obat, tanggal, dan jam tersebut sudah ada!',
            isError: true,
          );
          setState(() => _isLoading = false);
        }
        return;
      }

      final Map<String, dynamic> updatePayload = {
        'obat_id': _selectedObatId,
        'tanggal': Timestamp.fromDate(normalizedDate),
        'jam': stringJamFormatted,
        'status': _selectedStatus,
        'updated_at': FieldValue.serverTimestamp(),
      };
      if (_selectedObatName != null && _selectedObatName!.isNotEmpty) {
        updatePayload['obat_nama'] = _selectedObatName;
      }

      await FirebaseFirestore.instance
          .collection('jadwal')
          .doc(widget.scheduleId)
          .update(updatePayload);

      final DateTime exactTime = DateTime(
        _scheduleDate!.year,
        _scheduleDate!.month,
        _scheduleDate!.day,
        _selectedTime!.hour,
        _selectedTime!.minute,
      );

      final String statusNotif = _selectedStatus == 'terlewat'
          ? 'terlewatkan'
          : (_selectedStatus == 'mendatang' ? 'pending' : _selectedStatus);

      final notifSnapshot = await FirebaseFirestore.instance
          .collection('notifikasi')
          .where('jadwal_id', isEqualTo: widget.scheduleId)
          .get();

      final String reminderMessage =
          _selectedObatName != null && _selectedObatName!.isNotEmpty
              ? 'Jangan lupa minum $_selectedObatName sekarang ya.'
              : 'Jangan lupa minum obat Anda sekarang ya.';

      for (var doc in notifSnapshot.docs) {
        await doc.reference.update({
          'waktu_tampil': Timestamp.fromDate(exactTime),
          'status': statusNotif,
          'message': reminderMessage,
        });
      }

      if (!mounted) return;
      showSnackbar(context, 'Jadwal berhasil diperbarui!');
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      showSnackbar(context, 'Gagal memperbarui jadwal: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _scheduleDate ?? DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime(2100),
    );

    if (picked != null && mounted) {
      setState(() => _scheduleDate = picked);
      _checkAndUpdateStatus();
    }
  }

  Future<void> _pickTime() async {
    // Picker 24 jam: ketik 14 : 10 langsung valid
    final TimeOfDay? picked = await _pickTime24(_selectedTime);

    if (picked != null && mounted) {
      setState(() => _selectedTime = picked);
      _checkAndUpdateStatus();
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
    if (uid == null) return const Text('Silakan login terlebih dahulu.');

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
          key: ValueKey('edit_obat_${initialValue ?? 'none'}_${items.length}'),
          initialValue: initialValue,
          hint: const Text('Pilih obat'),
          decoration: InputDecoration(
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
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

  Widget _buildStatusDropdown() {
    const statuses = ['mendatang', 'selesai', 'terlewat'];
    final String currentValue =
        statuses.contains(_selectedStatus) ? _selectedStatus : 'mendatang';

    return DropdownButtonFormField<String>(
      key: ValueKey('status_$currentValue'),
      initialValue: currentValue,
      decoration: InputDecoration(
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      items: statuses
          .map(
            (s) => DropdownMenuItem<String>(
              value: s,
              child: Text(s[0].toUpperCase() + s.substring(1)),
            ),
          )
          .toList(),
      onChanged: (value) {
        if (value != null) {
          setState(() => _selectedStatus = value);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final String formattedDate = _scheduleDate != null
        ? DateFormat('dd MMM yyyy').format(_scheduleDate!)
        : 'Pilih Tanggal';
    final String formattedTime =
        _selectedTime != null ? _formatTime24(_selectedTime!) : 'Pilih Jam';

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
            'Edit Jadwal',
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
                    _buildSectionTitle('Obat'),
                    _buildObatDropdown(),
                    const SizedBox(height: 20),
                    _buildSectionTitle('Tanggal Jadwal'),
                    InkWell(
                      onTap: _pickDate,
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: AppColors.surface,
                          suffixIcon:
                              const Icon(Icons.calendar_today_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          formattedDate,
                          style: GoogleFonts.poppins(fontSize: 14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    _buildSectionTitle('Jam Minum Obat'),
                    InkWell(
                      onTap: _pickTime,
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: AppColors.surface,
                          suffixIcon: const Icon(Icons.access_time),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          formattedTime,
                          style: GoogleFonts.poppins(fontSize: 14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    _buildSectionTitle('Status'),
                    _buildStatusDropdown(),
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
                        onPressed: _updateSchedule,
                        child: Text(
                          'Simpan Perubahan',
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