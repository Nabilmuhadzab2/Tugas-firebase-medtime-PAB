import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/constants/colors.dart';
import 'add_drug_screen.dart';
import 'edit_drug_screen.dart';

class DrugScreen extends StatefulWidget {
  const DrugScreen({super.key});

  @override
  State<DrugScreen> createState() => _DrugScreenState();
}

class _DrugScreenState extends State<DrugScreen> {

  final Map<String, int> _statusPriority = {
    'mendatang': 1,
    'selesai': 2,
    'terlewat': 3,
  };

  final Set<String> _expandedIds = {};

  static const List<String> _bulan = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
  ];

  String _formatTanggal(DateTime d) => '${d.day} ${_bulan[d.month - 1]} ${d.year}';


  @override
  Widget build(BuildContext context) {
    final rootPageContext = context;

    return Scaffold(
      backgroundColor: AppColors.primaryLight,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(
              top: 60,
              left: 24,
              right: 24,
              bottom: 28,
            ),
            decoration: const BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Daftar Obat',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppColors.surface,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.add_rounded,
                        color: AppColors.surface,
                        size: 26,
                        fontWeight: FontWeight.w700,
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const AddDrugScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),

          Expanded(
            child: StreamBuilder<User?>(

              stream: FirebaseAuth.instance.authStateChanges(),
              builder: (context, authSnapshot) {
                final currentUser = authSnapshot.data;
                if (currentUser == null) {
                  return const Center(
                    child: Text(
                      'Sesi login tidak valid.\nSilakan login kembali.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  );
                }

                return StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('obat')
                      .where('pengguna_id', isEqualTo: currentUser.uid)
                      .orderBy('nama_obat', descending: false)
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      );
                    }

                    if (snapshot.hasError) {
                      final err = snapshot.error.toString();
                      if (err.contains('PERMISSION_DENIED') ||
                          err.contains('permission-denied')) {
                        return const Center(
                          child: Text(
                            'Sesi telah berakhir.\nSilakan login kembali.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        );
                      }
                      return Center(
                        child: Text(
                          'Terjadi kesalahan: ${snapshot.error}',
                          style: const TextStyle(color: AppColors.danger),
                        ),
                      );
                    }

                    if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                      return const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.medication_rounded,
                              size: 64,
                              color: AppColors.textSecondary,
                            ),
                            SizedBox(height: 12),
                            Text(
                              'Belum ada data obat',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    final List<QueryDocumentSnapshot> drugDocs =
                        snapshot.data!.docs;

                    return ListView.separated(
                      padding: const EdgeInsets.all(20),
                      itemCount: drugDocs.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final obatData =
                            drugDocs[index].data() as Map<String, dynamic>;
                        final String docId = drugDocs[index].id;

                        return _buildDrugCardFromCloud(
                          obatData,
                          docId,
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

  Widget _buildDrugCardFromCloud(
    Map<String, dynamic> obat,
    String documentId,
    BuildContext rootPageContext,
  ) {
    final String namaObat = obat['nama_obat'] ?? 'Tanpa Nama';
    final String dosis = obat['dosis'] ?? '';
    final String aturanPakai = obat['aturan_pakai'] ?? '';
    final String resepBase64 = obat['resep_obat'] ?? '';
    final bool hasImage = resepBase64.trim().isNotEmpty;
    final bool isExpanded = _expandedIds.contains(documentId);

    final String subtitle =
        [dosis, aturanPakai].where((e) => e.trim().isNotEmpty).join(' - ');

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('jadwal')
          .where('obat_id', isEqualTo: documentId)
          .orderBy('tanggal', descending: false)
          .snapshots(),
      builder: (context, snapshot) {
        int totalJadwal = 0;
        List<Map<String, dynamic>> diprosesJadwal = [];

        if (snapshot.hasData) {
          totalJadwal = snapshot.data!.docs.length;

          List<QueryDocumentSnapshot> sortedDocs =
              List.from(snapshot.data!.docs);

          sortedDocs.sort((a, b) {
            final dataA = a.data() as Map<String, dynamic>;
            final dataB = b.data() as Map<String, dynamic>;

            final String timeA = dataA['jam'] ?? '';
            final String timeB = dataB['jam'] ?? '';
            int timeCompare = timeA.compareTo(timeB);
            if (timeCompare != 0) return timeCompare;

            final String statusA = dataA['status'] ?? 'mendatang';
            final String statusB = dataB['status'] ?? 'mendatang';
            int priorityA = _statusPriority[statusA] ?? 99;
            int priorityB = _statusPriority[statusB] ?? 99;
            int statusCompare = priorityA.compareTo(priorityB);
            if (statusCompare != 0) return statusCompare;

            final Timestamp dateA = dataA['tanggal'] as Timestamp;
            final Timestamp dateB = dataB['tanggal'] as Timestamp;
            int dateCompare = dateA.compareTo(dateB);
            if (dateCompare != 0) return dateCompare;

            return a.id.compareTo(b.id);
          });

          List<Map<String, dynamic>> rawJadwal = sortedDocs.map((doc) {
            final d = doc.data() as Map<String, dynamic>;
            final Timestamp ts = d['tanggal'] as Timestamp;
            final DateTime t = ts.toDate();
            return {
              'dateTime': DateTime(t.year, t.month, t.day),
              'jam': d['jam']?.toString() ?? '-',
              'status': d['status']?.toString() ?? 'mendatang',
            };
          }).toList();

          if (rawJadwal.isNotEmpty) {
            DateTime startDate = rawJadwal[0]['dateTime'];
            DateTime endDate = rawJadwal[0]['dateTime'];
            String currentJam = rawJadwal[0]['jam'];
            String currentStatus = rawJadwal[0]['status'];

            for (int i = 1; i < rawJadwal.length; i++) {
              DateTime nextDate = rawJadwal[i]['dateTime'];
              String nextJam = rawJadwal[i]['jam'];
              String nextStatus = rawJadwal[i]['status'];

              final int dayDiff = nextDate.difference(endDate).inDays;

              if (nextJam == currentJam &&
                  nextStatus == currentStatus &&
                  dayDiff == 1) {
                endDate = nextDate;
              } else {
                diprosesJadwal.add({
                  'start': startDate,
                  'end': endDate,
                  'jam': currentJam,
                  'status': currentStatus,
                });
                startDate = nextDate;
                endDate = nextDate;
                currentJam = nextJam;
                currentStatus = nextStatus;
              }
            }
            diprosesJadwal.add({
              'start': startDate,
              'end': endDate,
              'jam': currentJam,
              'status': currentStatus,
            });
          }
        }

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: () {
                      if (!hasImage) return;

                      showDialog(
                        context: context,
                        barrierColor: Colors.black87,
                        builder: (_) => Dialog.fullscreen(
                          backgroundColor: Colors.transparent,
                          child: Scaffold(
                            backgroundColor: Colors.transparent,
                            body: SafeArea(
                              child: Stack(
                                children: [
                                  Center(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16.0,
                                      ),
                                      child: Hero(
                                        tag: documentId,
                                        child: ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          child: InteractiveViewer(
                                            child: Image.memory(
                                              base64Decode(resepBase64),
                                              fit: BoxFit.contain,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    top: 16,
                                    right: 16,
                                    child: CircleAvatar(
                                      backgroundColor: Colors.white,
                                      radius: 20,
                                      child: IconButton(
                                        icon: const Icon(
                                          Icons.close_rounded,
                                          color: Colors.black,
                                          size: 22,
                                        ),
                                        onPressed: () => Navigator.pop(context),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(12),
                        image: hasImage
                            ? DecorationImage(
                                image: MemoryImage(
                                  base64Decode(resepBase64),
                                ),
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      child: hasImage
                          ? null
                          : const Icon(
                              Icons.medication_rounded,
                              color: AppColors.primary,
                              size: 24,
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          namaObat,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (subtitle.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Total Jadwal : $totalJadwal',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  Column(
                    children: [
                      PopupMenuButton<String>(
                        icon: const Icon(
                          Icons.more_vert_rounded,
                          color: AppColors.textSecondary,
                          size: 20,
                        ),
                        padding: EdgeInsets.zero,
                        onSelected: (value) {
                          if (value == 'edit') {
                            Navigator.push(
                              rootPageContext,
                              MaterialPageRoute(
                                builder: (_) => EditDrugScreen(
                                  drugId: documentId,
                                  initialData: obat,
                                ),
                              ),
                            );
                          } else if (value == 'hapus') {
                            _konfirmasiHapus(rootPageContext, documentId, namaObat);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('Edit')),
                          PopupMenuItem(
                            value: 'hapus',
                            child: Text(
                              'Hapus',
                              style: TextStyle(color: AppColors.danger),
                            ),
                          ),
                        ],
                      ),
                      GestureDetector(
                        onTap: () => setState(() {
                          if (isExpanded) {
                            _expandedIds.remove(documentId);
                          } else {
                            _expandedIds.add(documentId);
                          }
                        }),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            isExpanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              if (isExpanded) ...[
                const SizedBox(height: 8),
                const Divider(height: 1),
                const SizedBox(height: 14),
                const Row(
                  children: [
                    Icon(Icons.history_rounded, size: 18),
                    SizedBox(width: 8),
                    Text(
                      'Riwayat Jadwal Minum',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (diprosesJadwal.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Belum ada jadwal untuk obat ini',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  )
                else
                  ...diprosesJadwal.map(_buildRiwayatItem),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildRiwayatItem(Map<String, dynamic> j) {
    final DateTime start = j['start'];
    final DateTime end = j['end'];
    final String jam = j['jam'];
    final String status = j['status'];

    final String tanggal = start == end
        ? _formatTanggal(start)
        : '${_formatTanggal(start)} - ${_formatTanggal(end)}';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primaryLight.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black.withValues(alpha: 0.04)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tanggal,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(
                      Icons.access_time_rounded,
                      size: 14,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Pukul $jam',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _buildStatusBadge(status),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color fg;
    Color bg;
    switch (status) {
      case 'selesai':
        fg = const Color(0xFF2E7D32);
        bg = const Color(0xFFE3F4E5);
        break;
      case 'terlewat':
        fg = AppColors.danger;
        bg = AppColors.danger.withValues(alpha: 0.12);
        break;
      default:
        fg = const Color(0xFF00897B);
        bg = const Color(0xFFD9F2EF);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }

  Future<void> _konfirmasiHapus(
    BuildContext rootContext,
    String documentId,
    String namaObat,
  ) async {
    final bool? yakin = await showDialog<bool>(
      context: rootContext,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Obat'),
        content: Text(
          'Hapus "$namaObat" beserta semua jadwalnya? Tindakan ini tidak bisa dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Hapus',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );

    if (yakin != true) return;

    try {
      final db = FirebaseFirestore.instance;
      final jadwalSnap = await db
          .collection('jadwal')
          .where('obat_id', isEqualTo: documentId)
          .get();

      final batch = db.batch();
      for (final doc in jadwalSnap.docs) {
        batch.delete(doc.reference);
      }
      batch.delete(db.collection('obat').doc(documentId));
      await batch.commit();

      if (!mounted) return;
      _expandedIds.remove(documentId);
      ScaffoldMessenger.of(rootContext).showSnackBar(
        SnackBar(content: Text('"$namaObat" berhasil dihapus')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(rootContext).showSnackBar(
        SnackBar(content: Text('Gagal menghapus: $e')),
      );
    }
  }
}