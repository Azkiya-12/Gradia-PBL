import 'package:flutter/material.dart';
import '../../app_colors.dart';
import '../../models/grade_model.dart';
import '../../services/grade_service.dart';
import '../../widgets/common.dart';
import '../review/ajukan_review_screen.dart';

/// Screen 08 - Detail penilaian komponen mata kuliah
class DetailPenilaianScreen extends StatefulWidget {
  final String judul;
  final int classId;
  final double? nilaiAwal;
  final String? komentarAwal;
  final List<QuestionGradeItem> questionItems;

  const DetailPenilaianScreen({
    super.key,
    this.judul = 'Tugas Terstruktur',
    this.classId = 0,
    this.nilaiAwal,
    this.komentarAwal,
    this.questionItems = const [],
  });

  @override
  State<DetailPenilaianScreen> createState() => _DetailPenilaianScreenState();
}

class _DetailPenilaianScreenState extends State<DetailPenilaianScreen> {
  bool _isLoading = false;
  String? _errorMessage;

  double? _score;
  String? _komentar;
  late List<QuestionGradeItem> _items;

  @override
  void initState() {
    super.initState();
    _score = widget.nilaiAwal;
    _komentar = widget.komentarAwal;
    _items = List<QuestionGradeItem>.from(widget.questionItems);

    if (_score == null && widget.classId > 0) {
      _loadGrade();
    }
  }

  Future<void> _loadGrade() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final grades = await GradeService.getGrades();
      final course = grades.cast<GradeCourseModel?>().firstWhere(
            (c) => c?.classId == widget.classId,
            orElse: () => null,
          );

      if (course != null) {
        final j = widget.judul.toLowerCase();
        double? matchedScore;
        List<QuestionGradeItem> matchedItems = const [];
        if (j.contains('tugas')) {
          matchedScore = course.tugas;
          matchedItems = course.tugasItems;
        } else if (j.contains('uts')) {
          matchedScore = course.uts;
          matchedItems = course.utsItems;
        } else if (j.contains('uas')) {
          matchedScore = course.uas;
          matchedItems = course.uasItems;
        } else {
          matchedScore = course.finalScore;
        }

        if (mounted) {
          setState(() {
            _score = matchedScore;
            _komentar = course.aiFeedback;
            _items = List<QuestionGradeItem>.from(matchedItems);
            _isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return SubScreen(
        title: widget.judul,
        child: const Center(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 60),
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
        ),
      );
    }

    if (_errorMessage != null) {
      return SubScreen(
        title: widget.judul,
        child: AppCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const Icon(Icons.error_outline_rounded,
                  size: 40, color: AppColors.danger),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: AppColors.muted),
              ),
              const SizedBox(height: 16),
              PrimaryButton('Coba lagi', onPressed: _loadGrade),
            ],
          ),
        ),
      );
    }

    final scoreDisplay = _score != null
        ? '${_score! % 1 == 0 ? _score!.toInt().toString() : _score!.toStringAsFixed(1)} / 100'
        : '0 / 100';
    final hasScore = _score != null && _score! > 0;
    final komentarText = (_komentar != null && _komentar!.isNotEmpty)
        ? _komentar!
        : 'Belum ada catatan atau komentar khusus dari dosen untuk komponen ini.';

    return SubScreen(
      title: widget.judul,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Nilai kamu',
                    style: TextStyle(fontSize: 12, color: AppColors.muted)),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      scoreDisplay,
                      style: const TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(width: 10),
                    StatusChip(
                      hasScore ? 'Dinilai' : 'Belum dinilai',
                      hasScore ? AppColors.successSoft : AppColors.slate100,
                      hasScore ? AppColors.success : AppColors.muted,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const SectionTitle('Rincian penilaian'),
          const SizedBox(height: 12),
          if (_items.isEmpty)
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.slate100,
                    ),
                    child: const Icon(
                      Icons.assignment_outlined,
                      size: 18,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Rincian per butir soal belum tersedia',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Nilai komponen ini tercatat secara terpadu dari sistem akademik.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else
            Column(
              children: [
                for (final item in _items) _buildQuestionCard(context, item),
              ],
            ),
          const SizedBox(height: 10),
          const Text(
            'Jika penilaian dirasa kurang tepat, kamu dapat mengajukan koreksi nilai ke dosen pengampu.',
            style: TextStyle(fontSize: 11, color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          SecondaryButton(
            'Ajukan koreksi nilai',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AjukanReviewScreen(
                    classId: widget.classId,
                    soal: widget.judul,
                    nilaiSekarang: scoreDisplay,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 24),
          const SectionTitle('Komentar dosen'),
          const SizedBox(height: 12),
          InfoCard(komentarText),
        ],
      ),
    );
  }

  Widget _buildQuestionCard(BuildContext context, QuestionGradeItem item) {
    String fmt(double v) => v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(1);
    final itemScoreText = '${fmt(item.score)} / ${fmt(item.maxScore)}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${item.questionNumber}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    item.questionTitle,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.slate100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    itemScoreText,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
            if (item.comment.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Catatan dosen: ${item.comment.trim()}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.muted,
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => AjukanReviewScreen(
                        classId: widget.classId,
                        soal: '${widget.judul} · ${item.questionTitle}',
                        nilaiSekarang: itemScoreText,
                      ),
                    ),
                  );
                },
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Ajukan koreksi soal ini',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
