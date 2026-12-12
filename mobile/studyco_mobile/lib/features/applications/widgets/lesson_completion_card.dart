import 'dart:async';

import 'package:flutter/material.dart';

import '../domain/lesson_confirmation.dart';
import '../models/application.dart';

/// Shows the server-backed lesson confirmation state for either participant.
class LessonCompletionCard extends StatefulWidget {
  const LessonCompletionCard({
    super.key,
    required this.application,
    required this.userId,
    required this.busy,
    required this.onConfirm,
    required this.onRefresh,
  });

  final Application application;
  final String? userId;
  final bool busy;
  final VoidCallback onConfirm;
  final VoidCallback? onRefresh;

  @override
  State<LessonCompletionCard> createState() => _LessonCompletionCardState();
}

class _LessonCompletionCardState extends State<LessonCompletionCard> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _scheduleUpdate();
  }

  @override
  void didUpdateWidget(covariant LessonCompletionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.application != widget.application ||
        oldWidget.userId != widget.userId) {
      _scheduleUpdate();
    }
  }

  LessonConfirmationPhase _phase(DateTime now) =>
      LessonConfirmationPhase.forUser(
        widget.application,
        userId: widget.userId ?? '',
        now: now,
      );

  void _scheduleUpdate() {
    _timer?.cancel();
    final now = DateTime.now();
    final phase = _phase(now);
    final next = switch (phase) {
      LessonConfirmationPhase.lessonPending =>
        widget.application.listing?.endAt,
      LessonConfirmationPhase.open || LessonConfirmationPhase.waitingForOther =>
        LessonConfirmationPhase.closesAt(widget.application),
      _ => null,
    };
    if (next != null) {
      _timer = Timer(next.difference(now), () {
        if (!mounted) return;
        setState(() {});
        _scheduleUpdate();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final phase = _phase(DateTime.now());
    final application = widget.application;
    final participant = application.participantFor(widget.userId ?? '');
    final otherConfirmed = switch (participant) {
      LessonParticipant.student => application.teacherCompletedAt != null,
      LessonParticipant.teacher => application.studentCompletedAt != null,
      null => false,
    };
    final (label, description) = switch (phase) {
      LessonConfirmationPhase.lessonPending => (
        'Ders Bekleniyor',
        'Ders tamamlandıktan sonra onay verebilirsin.',
      ),
      LessonConfirmationPhase.open => (
        'Onay Bekleniyor',
        otherConfirmed ? 'Karşı taraf dersi tamamladığını onayladı.' : null,
      ),
      LessonConfirmationPhase.waitingForOther => (
        'Karşı Tarafın Onayı Bekleniyor',
        'Dersi tamamladığını onayladın. Diğer öğrencinin onayı bekleniyor.',
      ),
      LessonConfirmationPhase.expired => (
        'Onay Süresi Doldu',
        'Yeni onay verilemez. Dersin güncel durumu bekleniyor.',
      ),
      LessonConfirmationPhase.completed => (
        'Tamamlandı',
        'Ders tamamlandı. Artık değerlendirme yapabilirsin.',
      ),
      LessonConfirmationPhase.manualReview => ('İnceleme Bekleniyor', null),
      LessonConfirmationPhase.unavailable => (
        'Ders Bilgisi Eksik',
        'Dersin onay bilgileri şu anda doğrulanamıyor.',
      ),
    };
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.onPrimary,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.task_alt, color: colors.secondary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Ders Durumu: $label',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (description != null) ...[
            const SizedBox(height: 8),
            Text(description),
          ],
          if (phase == LessonConfirmationPhase.open) ...[
            const SizedBox(height: 12),
            FilledButton(
              key: const ValueKey('confirm-lesson'),
              onPressed: widget.busy ? null : widget.onConfirm,
              child: Text(
                widget.busy ? 'İşlem sürüyor…' : 'Dersi Tamamladım',
                textAlign: TextAlign.center,
              ),
            ),
          ],
          if (widget.onRefresh != null &&
              phase != LessonConfirmationPhase.completed)
            TextButton(
              onPressed: widget.busy ? null : widget.onRefresh,
              child: const Text(
                'Ders Durumunu Yenile',
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }
}
