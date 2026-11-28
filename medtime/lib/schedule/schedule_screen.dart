import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:medtime/schedule/add_schedule_screen.dart';
import 'package:medtime/schedule/edit_schedule_screen.dart';
import '../core/constants/colors.dart';
import '../core/utils/schedule_status.dart';

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  String _selectedCategory = 'semua';

  final Map<String, int> _statusPriority = {
    'waktunya': 0,
    'mendatang': 1,
    'selesai': 2,
    'terlewat': 3,
  };

  late final Stream<QuerySnapshot> _jadwalStream;
  late final Stream<QuerySnapshot> _obatStream;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _jadwalStream = FirebaseFirestore.instance
        .collection('jadwal')
        .where('pengguna_id', isEqualTo: FirebaseAuth.instance.currentUser?.uid)
        .snapshots();
    _obatStream = FirebaseFirestore.instance.collection('obat').snapshots();

    _ticker = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  String _effectiveStatus(Map<String, dynamic> data) {
    return ScheduleStatus.effective(data, DateTime.now());
  }

  @override
  Widget build(BuildContext context) {
    final rootPageContext = context;

    return Scaffold(
      backgroundColor: AppColors.primaryLight,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(top: 60, bottom: 20),
            decoration: const BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Daftar Jadwal',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppColors.surface,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.add_rounded,
                          color: AppColors.surface,
                          size: 26,
                        ),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const AddScheduleScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    children: [
                      _buildCategoryChip('semua', 'Semua'),
                      _buildCategoryChip('terlewat', 'Terlewat'),
                      _buildCategoryChip('selesai', 'Selesai'),
                      _buildCategoryChip('mendatang', 'Mendatang'),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _jadwalStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _buildEmptyState('Gagal memuat data jadwal');
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return _buildEmptyState('Belum ada data jadwal');
                }

                return StreamBuilder<QuerySnapshot>(
                  stream: _obatStream,
                  builder: (context, obatSnapshot) {
                    if (!obatSnapshot.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      );
                    }

                    final Map<String, String> obatMap = {
                      for (var doc in obatSnapshot.data!.docs)
                        doc.id:
                            (doc.data() as Map<String, dynamic>)['nama_obat']
                                    ?.toString() ??
                                'Tanpa Nama Obat',
                    };

                    List<DocumentSnapshot> docs =
                        List.of(snapshot.data!.docs);

                    if (_selectedCategory != 'semua') {
                      docs = docs
                          .where((doc) {
                        final eff = _effectiveStatus(
                            doc.data() as Map<String, dynamic>);
                        return eff == _selectedCategory ||
                            (_selectedCategory == 'mendatang' &&
                                eff == 'waktunya');
                      }).toList();
                    }

                    if (docs.isEmpty) {
                      return _buildEmptyState(
                          'Tidak ada jadwal untuk kategori ini');
                    }

                    docs.sort((a, b) {
                      final dataA = a.data() as Map<String, dynamic>;
                      final dataB = b.data() as Map<String, dynamic>;

                      final Timestamp dateA = dataA['tanggal'] as Timestamp;
                      final Timestamp dateB = dataB['tanggal'] as Timestamp;
                      int dateCompare = dateA.compareTo(dateB);
                      if (dateCompare != 0) return dateCompare;

                      final String timeA = dataA['jam'] ?? '';
                      final String timeB = dataB['jam'] ?? '';
                      int timeCompare = timeA.compareTo(timeB);
                      if (timeCompare != 0) return timeCompare;

                      final String statusA = _effectiveStatus(dataA);
                      final String statusB = _effectiveStatus(dataB);
                      int priorityA = _statusPriority[statusA] ?? 99;
                      int priorityB = _statusPriority[statusB] ?? 99;
                      int statusCompare = priorityA.compareTo(priorityB);
                      if (statusCompare != 0) return statusCompare;

                      final String namaA = obatMap[dataA['obat_id']] ?? '';
                      final String namaB = obatMap[dataB['obat_id']] ?? '';
                      int namaCompare =
                          namaA.toLowerCase().compareTo(namaB.toLowerCase());
                      if (namaCompare != 0) return namaCompare;

                      return a.id.compareTo(b.id);
                    });

                    return ListView.separated(
                      padding: const EdgeInsets.all(20),
                      itemCount: docs.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final data = docs[index].data() as Map<String, dynamic>;

                        final String namaObat =
                            obatMap[data['obat_id']] ?? 'Obat Tidak Ditemukan';

                        final Timestamp ts = data['tanggal'] as Timestamp;
                        final String dateStr =
                            DateFormat('dd MMM yyyy', 'id').format(ts.toDate());

                        return _buildScheduleCard(
                          {
                            'name': namaObat,
                            'category': _effectiveStatus(data),
                            'date': dateStr,
                            'time': data['jam'] ?? '--:--',
                          },
                          data,
                          docs[index].id,
                          rootPageContext,
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.calendar_month_rounded,
            size: 64,
            color: AppColors.textSecondary,
          ),
          const SizedBox(height: 12),
          Text(
            message,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryChip(String categoryKey, String label) {
    final bool isActive = _selectedCategory == categoryKey;
    return GestureDetector(
      onTap: () => setState(() => _selectedCategory = categoryKey),
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isActive
              ? AppColors.surface
              : AppColors.surface.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
            color: isActive ? AppColors.primary : AppColors.surface,
          ),
        ),
      ),
    );
  }

  Widget _buildScheduleCard(
    Map<String, dynamic> schedule,
    Map<String, dynamic> rawData,
    String docId,
    BuildContext rootPageContext,
  ) {
    final String status = schedule['category'] ?? 'mendatang';

    final bool isDue = status == 'waktunya';

    final Color statusColor = status == 'selesai'
        ? AppColors.success
        : (status == 'terlewat'
            ? AppColors.danger
            : (isDue ? AppColors.warning : AppColors.info));

    final String statusLabel = isDue ? 'WAKTUNYA MINUM' : status.toUpperCase();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDue ? const Color(0xFFFFF8E1) : AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: isDue ? Border.all(color: AppColors.warning, width: 1.2) : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.access_time_rounded,
              color: AppColors.accent,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  schedule['name'] ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1F2937),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${schedule['date']} - ${schedule['time']}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: isDue ? const Color(0xFF8A5A00) : statusColor,
                    ),
                  ),
                ),
              ],
            ),
          ),

          PopupMenuButton<String>(
            icon: const Icon(
              Icons.more_vert_rounded,
              color: AppColors.textSecondary,
              size: 20,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            onSelected: (value) {
              if (value == 'selesai') {
                _markAsDone(docId, rootPageContext);
              } else if (value == 'edit') {
                Navigator.push(
                  rootPageContext,
                  MaterialPageRoute(
                    builder: (context) => EditScheduleScreen(
                      scheduleId: docId,
                      initialData: rawData,
                    ),
                  ),
                );
              } else if (value == 'hapus') {
                _confirmDelete(docId, schedule['name'] ?? '', rootPageContext);
              }
            },
            itemBuilder: (context) => [
              if (status != 'selesai')
                const PopupMenuItem(
                  value: 'selesai',
                  child: Text('Tandai selesai'),
                ),
              const PopupMenuItem(value: 'edit', child: Text('Edit')),
              const PopupMenuItem(
                value: 'hapus',
                child: Text('Hapus', style: TextStyle(color: Colors.red)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _markAsDone(String docId, BuildContext ctx) async {
    try {
      await FirebaseFirestore.instance
          .collection('jadwal')
          .doc(docId)
          .update({'status': 'selesai'});
      if (!ctx.mounted) return;
      _showSnack(ctx, 'Jadwal ditandai selesai');
    } catch (e) {
      if (!ctx.mounted) return;
      _showSnack(ctx, 'Gagal memperbarui jadwal', isError: true);
    }
  }

  Future<void> _confirmDelete(
    String docId,
    String namaObat,
    BuildContext ctx,
  ) async {
    final bool? yes = await showDialog<bool>(
      context: ctx,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Hapus Jadwal'),
        content: Text('Yakin ingin menghapus jadwal "$namaObat"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (yes != true) return;

    try {
      await FirebaseFirestore.instance.collection('jadwal').doc(docId).delete();
      if (!ctx.mounted) return;
      _showSnack(ctx, 'Jadwal berhasil dihapus');
    } catch (e) {
      if (!ctx.mounted) return;
      _showSnack(ctx, 'Gagal menghapus jadwal', isError: true);
    }
  }

  void _showSnack(BuildContext ctx, String message, {bool isError = false}) {
    ScaffoldMessenger.of(ctx).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.danger : AppColors.success,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}