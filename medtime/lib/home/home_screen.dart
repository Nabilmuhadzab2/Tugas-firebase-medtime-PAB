import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../core/constants/colors.dart';
import '../core/utils/snackbar.dart';
import '../core/utils/schedule_status.dart';
import '../notification/notification_screen.dart';
import '../screens/auth/login_screen.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'dart:async';

class HomeScreen extends StatefulWidget {
  final VoidCallback? onNavigateToDrugs;

  const HomeScreen({super.key, this.onNavigateToDrugs});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _tanggalHariIni = '';

  Timer? _timer;
  late final Stream<QuerySnapshot> _jadwalStream;
  late final Stream<QuerySnapshot> _obatStream;
  late final Stream<QuerySnapshot> _notifStream;
  Stream<DocumentSnapshot>? _userStream;

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser?.uid;

    _setTanggalHariIni();
    _setupPushNotifications();

    _jadwalStream = FirebaseFirestore.instance
        .collection('jadwal')
        .where('pengguna_id', isEqualTo: uid)
        .snapshots();

    _obatStream = FirebaseFirestore.instance
        .collection('obat')
        .where('pengguna_id', isEqualTo: uid)
        .snapshots();

    _notifStream = FirebaseFirestore.instance
        .collection('notifikasi')
        .where('pengguna_id', isEqualTo: uid)
        .where('is_read', isEqualTo: false)
        .snapshots();

    if (uid != null) {
      _userStream = FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .snapshots();
    }
    _runAutoSweep();

    int tick = 0;
    _timer = Timer.periodic(const Duration(seconds: 15), (timer) {
      if (!mounted) return;
      tick++;
      if (tick % 4 == 0) {
        _setTanggalHariIni();
        _runAutoSweep();
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _setTanggalHariIni() {
    final now = DateTime.now();
    const listHari = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
    const listBulan = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];

    final formatted =
        '${listHari[now.weekday - 1]}, ${now.day} ${listBulan[now.month - 1]} ${now.year}';

    if (_tanggalHariIni != formatted && mounted) {
      setState(() {
        _tanggalHariIni = formatted;
      });
    }
  }

  Future<void> _setupPushNotifications() async {
    try {
      FirebaseMessaging messaging = FirebaseMessaging.instance;
      NotificationSettings settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        debugPrint('Izin notifikasi diberikan oleh pengguna');

        String? token = await messaging.getToken();
        debugPrint('FCM Token HP ini: $token');

        final currentUser = FirebaseAuth.instance.currentUser;
        if (currentUser != null && token != null) {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(currentUser.uid)
              .update({'fcm_token': token});
        }
      } else {
        debugPrint('Izin notifikasi ditolak pengguna');
      }
    } catch (e) {
      debugPrint('Gagal setup FCM: $e');
    }
  }


  DateTime _combineDateAndTime(DateTime date, String jam) {
    final rawJam = jam.trim();
    if (rawJam.isEmpty) {
      return DateTime(date.year, date.month, date.day);
    }

    final upperJam = rawJam.toUpperCase();
    final bool hasAmPm = upperJam.contains('AM') || upperJam.contains('PM');
    final bool isPm = upperJam.contains('PM');
    final bool isAm = upperJam.contains('AM');

    final cleanTime =
        rawJam.replaceAll(RegExp(r'\s*(AM|PM)\s*', caseSensitive: false), '');
    final parts = cleanTime.split(':');

    int hour = int.tryParse(parts.isNotEmpty ? parts[0].trim() : '0') ?? 0;
    int minute = int.tryParse(parts.length > 1 ? parts[1].trim() : '0') ?? 0;

    if (hasAmPm) {
      if (isAm && hour == 12) {
        hour = 0;
      } else if (isPm && hour < 12) {
        hour += 12;
      }
    }

    return DateTime(date.year, date.month, date.day, hour, minute);
  }


  String _effectiveStatus(Map<String, dynamic> data, DateTime now) {
    return ScheduleStatus.effective(data, now);
  }


  Future<void> _runAutoSweep() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    try {
      final now = DateTime.now();
      final todayStr = DateFormat('yyyy-MM-dd').format(now);

      final snapshot = await FirebaseFirestore.instance
          .collection('jadwal')
          .where('pengguna_id', isEqualTo: uid)
          .where('status', isEqualTo: 'mendatang')
          .get();

      if (snapshot.docs.isEmpty) return;

      final batch = FirebaseFirestore.instance.batch();
      bool hasUpdates = false;

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final ts = data['tanggal'] as Timestamp?;
        final jam = (data['jam'] ?? '').toString();

        if (ts != null && jam.isNotEmpty) {
          final tanggalJadwal = ts.toDate();
          final dateStr = DateFormat('yyyy-MM-dd').format(tanggalJadwal);

          if (dateStr == todayStr) {
            final DateTime jadwalTime = _combineDateAndTime(tanggalJadwal, jam);
            final limitTerlewat = jadwalTime.add(const Duration(minutes: 5));

            if (now.isAfter(limitTerlewat)) {
              hasUpdates = true;
              batch.update(doc.reference, {'status': 'terlewat'});

              final notifSnap = await FirebaseFirestore.instance
                  .collection('notifikasi')
                  .where('jadwal_id', isEqualTo: doc.id)
                  .get();

              for (var nDoc in notifSnap.docs) {
                batch.update(nDoc.reference, {'status': 'terlewatkan'});
              }
            }
          }
        }
      }

      if (hasUpdates) {
        await batch.commit();
        debugPrint("Auto-sweep berhasil memperbarui jadwal terlewat.");
      }
    } catch (e) {
      debugPrint("Gagal auto-sweep: $e");
    }
  }

  Future<void> _logout() async {
    try {
      await FirebaseAuth.instance.signOut();
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (route) => false,
        );
      }
    } catch (e) {
      if (mounted) {
        showSnackbar(context, 'Gagal keluar dari akun.', isError: true);
      }
    }
  }

  Widget _statCard(int count, String label, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.primaryLight),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _reminderCard(
    String nama,
    String jam, {
    required bool isDueOrWaiting,
  }) {
    final Color cardColor =
        isDueOrWaiting ? const Color(0xFFF59E0B) : AppColors.accent;
    final String subtitle = isDueOrWaiting
        ? 'Waktunya minum obat sekarang!'
        : 'Hari ini - Jadwal Mendatang';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: cardColor.withValues(alpha: 0.25),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.surface.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              isDueOrWaiting
                  ? Icons.notifications_active_rounded
                  : Icons.access_time_rounded,
              color: AppColors.surface,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nama,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.surface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.surface.withValues(alpha: 0.9),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            jam,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.surface,
            ),
          ),
        ],
      ),
    );
  }

  Widget _drugCard(Map<String, dynamic> data) {
    final dosis = (data['dosis'] ?? '').toString().trim();
    final frekuensi = (data['frekuensi'] ?? '').toString().trim();
    final subtitle = [dosis, frekuensi].where((s) => s.isNotEmpty).join(' - ');

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primaryLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.medication_outlined,
              color: AppColors.primary,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data['nama_obat'] ?? '-',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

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
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_userStream != null)
                      StreamBuilder<DocumentSnapshot>(
                        stream: _userStream,
                        builder: (context, snapshot) {
                          String nama = '...';
                          if (snapshot.hasData &&
                              snapshot.data != null &&
                              snapshot.data!.exists) {
                            final data =
                                snapshot.data!.data() as Map<String, dynamic>?;
                            final namaLengkap =
                                (data?['nama'] ?? 'Pengguna').toString().trim();
                            if (namaLengkap.isNotEmpty) {
                              nama = namaLengkap.split(RegExp(r'\s+')).first;
                            }
                          }
                          return Row(
                            children: [
                              Text(
                                'Halo, $nama',
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.surface,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Text(
                                '👋',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          );
                        },
                      )
                    else
                      const Text(
                        'Halo, Pengguna 👋',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppColors.surface,
                        ),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      _tanggalHariIni,
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.surface.withValues(alpha: 0.75),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    StreamBuilder<QuerySnapshot>(
                      stream: _notifStream,
                      builder: (context, snapshot) {
                        int unreadCount = 0;

                        if (snapshot.hasData) {
                          final now = DateTime.now();
                          for (var doc in snapshot.data!.docs) {
                            final data = doc.data() as Map<String, dynamic>;
                            final ts = data['waktu_tampil'] as Timestamp?;
                            if (ts != null && !ts.toDate().isAfter(now)) {
                              unreadCount++;
                            }
                          }
                        }

                        return GestureDetector(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const NotificationScreen(),
                            ),
                          ),
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              const Icon(
                                Icons.notifications_none_rounded,
                                color: AppColors.surface,
                                size: 26,
                              ),
                              if (unreadCount > 0)
                                Positioned(
                                  right: -4,
                                  top: -4,
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: const BoxDecoration(
                                      color: AppColors.danger,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Text(
                                      '$unreadCount',
                                      style: const TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.surface,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 16),
                    GestureDetector(
                      onTap: _logout,
                      child: const Icon(
                        Icons.logout_rounded,
                        color: AppColors.surface,
                        size: 24,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: StreamBuilder<QuerySnapshot>(
                stream: _obatStream,
                builder: (context, obatSnapshot) {
                  final Map<String, String> obatMap = {
                    if (obatSnapshot.hasData)
                      for (var doc in obatSnapshot.data!.docs)
                        doc.id: ((doc.data() as Map<String, dynamic>)['nama_obat']
                                    ?.toString()
                                    .trim() ??
                                '')
                            .isNotEmpty
                            ? (doc.data()
                                    as Map<String, dynamic>)['nama_obat']
                                .toString()
                                .trim()
                            : 'Obat',
                  };

                  final obatDocs =
                      obatSnapshot.hasData ? obatSnapshot.data!.docs : [];

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StreamBuilder<QuerySnapshot>(
                        stream: _jadwalStream,
                        builder: (context, snapshot) {
                          int terlewat = 0;
                          int diminum = 0;
                          int mendatang = 0;
                          Map<String, dynamic>? terdekat;
                          DateTime? waktuTerdekat;

                          if (snapshot.hasData) {
                            final now = DateTime.now();
                            final todayStr =
                                DateFormat('yyyy-MM-dd').format(now);

                            for (var doc in snapshot.data!.docs) {
                              final data = doc.data() as Map<String, dynamic>;
                              final ts = data['tanggal'] as Timestamp?;
                              if (ts == null) continue;

                              final effStatus = _effectiveStatus(data, now);

                              if (effStatus == 'terlewat') {
                                terlewat++;
                              } else if (effStatus == 'selesai') {
                                diminum++;
                              } else if (effStatus == 'mendatang' || effStatus == 'waktunya') {
                                mendatang++;

                                final dateStr = DateFormat('yyyy-MM-dd')
                                    .format(ts.toDate());
                                if (dateStr == todayStr) {
                                  final jam = (data['jam'] ?? '').toString();
                                  final waktu =
                                      _combineDateAndTime(ts.toDate(), jam);
                                  if (waktuTerdekat == null ||
                                      waktu.isBefore(waktuTerdekat)) {
                                    waktuTerdekat = waktu;
                                    terdekat = data;
                                  }
                                }
                              }
                            }
                          }

                          final String namaObatTerdekat = terdekat == null
                              ? '-'
                              : ((terdekat['obat_nama'] ??
                                          terdekat['nama_obat'] ??
                                          obatMap[terdekat['obat_id']] ??
                                          '-')
                                      .toString()
                                      .trim()
                                      .isNotEmpty
                                  ? (terdekat['obat_nama'] ??
                                          terdekat['nama_obat'] ??
                                          obatMap[terdekat['obat_id']] ??
                                          '-')
                                      .toString()
                                  : '-');

                          final bool isDueOrWaiting = waktuTerdekat != null &&
                              !waktuTerdekat.isAfter(DateTime.now());

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  _statCard(
                                    terlewat,
                                    'Jadwal\nTerlewat',
                                    AppColors.danger,
                                  ),
                                  const SizedBox(width: 10),
                                  _statCard(
                                    diminum,
                                    'Sudah\nDiminum',
                                    AppColors.success,
                                  ),
                                  const SizedBox(width: 10),
                                  _statCard(
                                    mendatang,
                                    'Jadwal\nMendatang',
                                    AppColors.info,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 24),

                              const Text(
                                'Pengingat terdekat hari ini',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              if (terdekat != null)
                                _reminderCard(
                                  namaObatTerdekat,
                                  (terdekat['jam'] ?? '').toString(),
                                  isDueOrWaiting: isDueOrWaiting,
                                )
                              else
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppColors.primaryLight,
                                    ),
                                  ),
                                  child: const Text(
                                    'Tidak ada pengingat untuk hari ini.',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Daftar obat',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          GestureDetector(
                            onTap: widget.onNavigateToDrugs,
                            child: const Text(
                              'Lihat semua',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.accent,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (uid == null)
                        const Text(
                          'Silakan login untuk melihat daftar obat.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        )
                      else if (!obatSnapshot.hasData)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: CircularProgressIndicator(
                              color: AppColors.primary,
                              strokeWidth: 2.5,
                            ),
                          ),
                        )
                      else if (obatDocs.isEmpty)
                        const Text(
                          'Belum ada obat. Tambahkan di tab Obat.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        )
                      else
                        Column(
                          children: obatDocs
                              .take(3)
                              .map(
                                (doc) => _drugCard(
                                  doc.data() as Map<String, dynamic>,
                                ),
                              )
                              .toList(),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}