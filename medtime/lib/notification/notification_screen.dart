import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/constants/colors.dart';
import '../core/utils/schedule_status.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  final String? _currentUserId = FirebaseAuth.instance.currentUser?.uid;
  final Set<String> _processingMissedIds = {};

  Stream<QuerySnapshot>? _notifStream;

  Timer? _ticker;

  @override
  void initState() {
    super.initState();

    if (_currentUserId != null) {
      _notifStream = FirebaseFirestore.instance
          .collection('notifikasi')
          .where('pengguna_id', isEqualTo: _currentUserId)
          .snapshots();
    }

    _markAllAsRead();

    _ticker = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!mounted) return;
      _markAllAsRead();
      setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _markAllAsRead() async {
    if (_currentUserId == null) return;

    try {
      final querySnapshot = await FirebaseFirestore.instance
          .collection('notifikasi')
          .where('pengguna_id', isEqualTo: _currentUserId)
          .where('is_read', isEqualTo: false)
          .get();

      final batch = FirebaseFirestore.instance.batch();
      final now = DateTime.now();
      bool adaDataYangDiupdate = false;

      for (var doc in querySnapshot.docs) {
        final data = doc.data();
        final ts = data['waktu_tampil'] as Timestamp?;

        if (ts != null && !ts.toDate().isAfter(now)) {
          batch.update(doc.reference, {'is_read': true});
          adaDataYangDiupdate = true;
        }
      }

      if (adaDataYangDiupdate) {
        await batch.commit();
        debugPrint(
          "Berhasil menandai semua notifikasi aktif sebagai 'sudah dibaca'",
        );
      }
    } catch (e) {
      debugPrint("Gagal update status baca: $e");
    }
  }

  Future<void> _autoMarkAsMissed(String docId, String? jadwalId) async {
    if (_processingMissedIds.contains(docId)) return;
    _processingMissedIds.add(docId);

    try {
      await FirebaseFirestore.instance
          .collection('notifikasi')
          .doc(docId)
          .update({'status': 'terlewatkan'});
    } catch (e) {
      debugPrint("Gagal auto-update notifikasi terlewatkan: $e");
    }

    if (jadwalId != null && jadwalId.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('jadwal')
            .doc(jadwalId)
            .update({'status': 'terlewat'});
      } catch (e) {
        debugPrint("Gagal auto-update jadwal terlewat: $e");
      }
    }

    _processingMissedIds.remove(docId);
  }

  Future<void> _markSingleAsDone(String docId, String? jadwalId) async {
    try {
      await FirebaseFirestore.instance
          .collection('notifikasi')
          .doc(docId)
          .update({'status': 'selesai', 'is_read': true});
    } catch (e) {
      debugPrint("Gagal menandai notifikasi selesai: $e");
    }

    if (jadwalId != null && jadwalId.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('jadwal')
            .doc(jadwalId)
            .update({'status': 'selesai'});
      } catch (e) {
        debugPrint("Gagal menandai jadwal selesai: $e");
      }
    }
  }

  String _formatTime(dynamic createdAt) {
    if (createdAt == null) return '--:--';
    if (createdAt is Timestamp) {
      return DateFormat('HH:mm').format(createdAt.toDate());
    }
    if (createdAt is DateTime) {
      return DateFormat('HH:mm').format(createdAt);
    }
    return '--:--';
  }

  String _resolveStatus(
    String rawStatus,
    Timestamp? waktuTampil,
    DateTime now,
  ) {
    if (rawStatus == 'selesai') return 'selesai';
    if (rawStatus == 'terlewatkan' || rawStatus == 'terlewat') {
      return 'terlewatkan';
    }
    if (waktuTampil == null) return 'waktunya';

    final batas = waktuTampil.toDate().add(
      const Duration(minutes: ScheduleStatus.graceMinutes),
    );
    return now.isBefore(batas) ? 'waktunya' : 'terlewatkan';
  }

  String? _extractObatName(String message) {
    final match = RegExp(
      r'^Jangan lupa minum (.+) sekarang ya\.$',
    ).firstMatch(message.trim());
    return match?.group(1);
  }

  Widget _buildNotificationCard(
    Map<String, dynamic> notifData,
    String docId,
    DateTime now,
  ) {
    final String storedTitle = (notifData['title'] ?? 'Notifikasi').toString();
    final String storedMessage = (notifData['message'] ?? '').toString();
    final String rawStatus = (notifData['status'] ?? 'pending').toString();
    final String? jadwalId = notifData['jadwal_id']?.toString();
    final Timestamp? waktuTampil = notifData['waktu_tampil'] as Timestamp?;
    final dynamic createdAt = notifData['created_at'];

    final String status = _resolveStatus(rawStatus, waktuTampil, now);

    if (status == 'terlewatkan' &&
        rawStatus != 'terlewatkan' &&
        rawStatus != 'terlewat') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _autoMarkAsMissed(docId, jadwalId);
      });
    }

    final String obatName = _extractObatName(storedMessage) ?? '';
    late final Color badgeColor;
    late final String badgeLabel;
    late final String title;
    late final String message;

    switch (status) {
      case 'selesai':
        badgeColor = AppColors.success;
        badgeLabel = 'Selesai';
        title = 'Obat Sudah Diminum ✅';
        message = obatName.isNotEmpty
            ? '$obatName sudah kamu minum. Kerja bagus!'
            : 'Jadwal ini sudah kamu selesaikan.';
        break;
      case 'terlewatkan':
        badgeColor = AppColors.danger;
        badgeLabel = 'Terlewat';
        title = 'Jadwal Terlewat ⚠️';
        message = obatName.isNotEmpty
            ? 'Kamu melewatkan jadwal minum $obatName.'
            : 'Kamu melewatkan jadwal minum obat ini.';
        break;
      default:
        badgeColor = AppColors.warning;
        badgeLabel = 'Waktunya minum';
        title = storedTitle;
        message = storedMessage;
    }

    final bool isDue = status == 'waktunya';

    final String timeLabel = waktuTampil != null
        ? _formatTime(waktuTampil)
        : _formatTime(createdAt);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: isDue ? const Color(0xFFFFF8E1) : AppColors.surface,
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isDue
            ? const BorderSide(color: AppColors.warning, width: 1.2)
            : BorderSide.none,
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  timeLabel,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            if (message.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                message,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    badgeLabel,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isDue ? const Color(0xFF8A5A00) : badgeColor,
                    ),
                  ),
                ),
                if (status != 'selesai')
                  TextButton(
                    onPressed: () => _markSingleAsDone(docId, jadwalId),
                    child: const Text('Tandai Selesai'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primaryLight,
      appBar: AppBar(
        title: const Text(
          'Notifikasi',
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
      body: _currentUserId == null || _notifStream == null
          ? const Center(
              child: Text(
                'Sesi login tidak valid.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            )
          : StreamBuilder<QuerySnapshot>(
              stream: _notifStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.primary,
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Gagal memuat notifikasi: ${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }

                final now = DateTime.now();
                final List<QueryDocumentSnapshot> notifDocs = snapshot.hasData
                    ? snapshot.data!.docs.where((doc) {
                        final data = doc.data() as Map<String, dynamic>;
                        final ts = data['waktu_tampil'] as Timestamp?;
                        return ts != null && !ts.toDate().isAfter(now);
                      }).toList()
                    : [];

                notifDocs.sort((a, b) {
                  final tsA = (a.data() as Map<String, dynamic>)['waktu_tampil']
                      as Timestamp;
                  final tsB = (b.data() as Map<String, dynamic>)['waktu_tampil']
                      as Timestamp;
                  return tsB.compareTo(tsA);
                });

                if (notifDocs.isEmpty) {
                  return const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.notifications_off_rounded,
                          size: 64,
                          color: AppColors.textSecondary,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'Belum ada riwayat notifikasi.',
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

                return ListView.builder(
                  padding: const EdgeInsets.all(20),
                  itemCount: notifDocs.length,
                  itemBuilder: (context, index) {
                    final notifData =
                        notifDocs[index].data() as Map<String, dynamic>;
                    final String docId = notifDocs[index].id;
                    return _buildNotificationCard(notifData, docId, now);
                  },
                );
              },
            ),
    );
  }
}