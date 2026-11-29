import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../../models/attendance_model.dart';
import '../../services/attendance_service.dart';
import 'ajukan_izin_screen.dart';
import 'ajukan_sakit_screen.dart';

/// Kartu "Absensi" di Dashboard.
/// Tombol "Absen sekarang" membuka pilihan (Hadir / Izin / Sakit,
/// dan untuk Hadir: Luring / Daring) di atas latar yang diburamkan.
/// Pilihan "Izin" membuka form Ajukan izin dulu; status baru tercatat
/// setelah form berhasil dikirim.
class AbsensiCard extends StatefulWidget {
  final ActiveSession? activeSession;
  final VoidCallback? onAttendanceChanged;

  const AbsensiCard({
    super.key,
    this.activeSession,
    this.onAttendanceChanged,
  });

  @override
  State<AbsensiCard> createState() => _AbsensiCardState();
}

class _AbsensiCardState extends State<AbsensiCard> {
  /// null = belum absen. Contoh isi: 'Hadir · Luring', 'Izin', 'Sakit'.
  String? _hasil;
  Timer? _countdownTimer;
  Duration? _remaining;

  @override
  void initState() {
    super.initState();
    _syncWithSession();
  }

  @override
  void didUpdateWidget(covariant AbsensiCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.activeSession != oldWidget.activeSession) {
      _syncWithSession();
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _syncWithSession() {
    _countdownTimer?.cancel();
    _remaining = null;

    final s = widget.activeSession;
    if (s != null && s.sudahAbsen) {
      if (s.notes != null && s.notes!.isNotEmpty) {
        _hasil = s.notes;
      } else if (s.status == 'hadir') {
        _hasil = 'Hadir · Luring';
      } else if (s.status == 'izin') {
        _hasil = 'Izin';
      } else if (s.status == 'sakit') {
        _hasil = 'Sakit';
      } else {
        _hasil = s.status;
      }
    } else {
      _hasil = null;
    }

    if (s?.expiresAt != null) {
      _updateRemaining(s!.expiresAt!);
      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        _updateRemaining(s.expiresAt!);
      });
    }
  }

  void _updateRemaining(DateTime expiresAt) {
    final diff = expiresAt.difference(DateTime.now());
    if (diff.isNegative) {
      _countdownTimer?.cancel();
      setState(() => _remaining = Duration.zero);
      widget.onAttendanceChanged?.call();
      return;
    }
    setState(() => _remaining = diff);
  }

  int get _classId => widget.activeSession?.classId ?? 0;
  String get _mataKuliah => widget.activeSession?.nama ?? '';
  String get _info {
    final s = widget.activeSession;
    if (s == null) return '';
    return '${s.room} · ${s.schedule}';
  }

  String get _batas {
    final base = widget.activeSession?.batas ?? 'Sesi Aktif';
    if (_remaining == null) return base;
    if (_remaining == Duration.zero) return 'Waktu habis';
    final mins = _remaining!.inMinutes;
    final secs = _remaining!.inSeconds % 60;
    return '$base · ${mins}m ${secs.toString().padLeft(2, '0')}d';
  }

  Future<void> _absen() async {
    final pilihan = await showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup',
      barrierColor: Colors.transparent,
      transitionDuration: Duration.zero,
      pageBuilder: (context, a1, a2) => _AbsensiPilihan(
        mataKuliah: _mataKuliah,
        info: _info,
        batas: _batas,
      ),
    );

    if (pilihan == null || !mounted) return;

    // Izin harus lewat form dulu. Status baru tercatat kalau form terkirim.
    if (pilihan == 'Izin') {
      final terkirim = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => AjukanIzinScreen(
            classId: _classId,
            namaMatkul: _mataKuliah,
            ruangJam: _info,
          ),
        ),
      );
      if (terkirim != true || !mounted) return;
      setState(() => _hasil = 'Izin');
      widget.onAttendanceChanged?.call();
      return;
    }

    // Sakit juga harus lewat form dulu beserta lampiran bukti.
    if (pilihan == 'Sakit') {
      final terkirim = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => AjukanSakitScreen(
            classId: _classId,
            namaMatkul: _mataKuliah,
            ruangJam: _info,
          ),
        ),
      );
      if (terkirim != true || !mounted) return;
      setState(() => _hasil = 'Sakit');
      widget.onAttendanceChanged?.call();
      return;
    }

    // Hadir (Luring / Daring) dicatat langsung ke backend
    if (pilihan.startsWith('Hadir')) {
      final type = pilihan.contains('Daring') ? 'Daring' : 'Luring';
      try {
        await AttendanceService.checkIn(classId: _classId, type: type);
        if (!mounted) return;
        setState(() => _hasil = pilihan);
        widget.onAttendanceChanged?.call();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Absensi tercatat: $pilihan')),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mencatat presensi: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.activeSession == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: const Row(
          children: [
            Icon(Icons.event_available_outlined,
                color: Color(0xFF64748B), size: 28),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Belum ada sesi presensi aktif',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Sesi presensi akan muncul otomatis saat dosen membukanya.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final sudahAbsen = _hasil != null;

    return _SesiKartu(
      mataKuliah: _mataKuliah,
      info: _info,
      batas: _batas,
      chipTeks: sudahAbsen ? 'Sudah absen' : 'Sedang berlangsung',
      aksi: sudahAbsen
          ? Container(
              width: double.infinity,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0x33FFFFFF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Absensi tercatat · $_hasil',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            )
          : GestureDetector(
              onTap: _absen,
              child: Container(
                width: double.infinity,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Absen sekarang',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF4F46E5),
                  ),
                ),
              ),
            ),
    );
  }
}

/// Kerangka kartu ungu: chip status, batas waktu, nama mata kuliah, dan [aksi].
class _SesiKartu extends StatelessWidget {
  final String mataKuliah;
  final String info;
  final String batas;
  final String chipTeks;
  final Widget aksi;

  const _SesiKartu({
    required this.mataKuliah,
    required this.info,
    required this.batas,
    required this.chipTeks,
    required this.aksi,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF4F46E5),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0x33FFFFFF),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFF34D399),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      chipTeks,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                batas,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            mataKuliah,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            info,
            style: const TextStyle(fontSize: 13, color: Color(0xE6FFFFFF)),
          ),
          const SizedBox(height: 14),
          aksi,
        ],
      ),
    );
  }
}

/// Layar pilihan absen di atas latar buram.
class _AbsensiPilihan extends StatefulWidget {
  final String mataKuliah;
  final String info;
  final String batas;

  const _AbsensiPilihan({
    required this.mataKuliah,
    required this.info,
    required this.batas,
  });

  @override
  State<_AbsensiPilihan> createState() => _AbsensiPilihanState();
}

class _AbsensiPilihanState extends State<_AbsensiPilihan> {
  /// 0 = Hadir / Izin / Sakit, 1 = Luring / Daring
  int _langkah = 0;

  @override
  Widget build(BuildContext context) {
    final List<Widget> opsi = _langkah == 0
        ? [
            _Opsi('Hadir', () => setState(() => _langkah = 1)),
            _Opsi('Izin', () => Navigator.pop(context, 'Izin')),
            _Opsi('Sakit', () => Navigator.pop(context, 'Sakit')),
          ]
        : [
            _Opsi('Luring', () => Navigator.pop(context, 'Hadir · Luring')),
            _Opsi('Daring', () => Navigator.pop(context, 'Hadir · Daring')),
          ];

    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          // Latar buram. Ketuk di luar kartu untuk menutup.
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.pop(context),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                child: Container(color: const Color(0x99FFFFFF)),
              ),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 390),
                child: _SesiKartu(
                  mataKuliah: widget.mataKuliah,
                  info: widget.info,
                  batas: widget.batas,
                  chipTeks: 'Sedang berlangsung',
                  aksi: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: opsi,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Opsi extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _Opsi(this.label, this.onTap);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        height: 40,
        margin: const EdgeInsets.only(bottom: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0x40FFFFFF),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}