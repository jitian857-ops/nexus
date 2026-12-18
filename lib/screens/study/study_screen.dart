import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/image_compress.dart';
import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../data/nexus_icons.dart';
import '../../domain/money_calc.dart';
import '../../widgets/duration_picker.dart';
import '../../widgets/friend_avatar.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/live_timer.dart';
import '../../widgets/period_slide.dart';
import '../../widgets/progress_ring.dart';
import '../../widgets/study_week_chart.dart';
import '../../widgets/ui_bits.dart';
import 'focus_timer_page.dart';

class StudyScreen extends StatelessWidget {
  const StudyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return StoreView(
      builder: (context, store) {
        return PageScaffold(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Row(
                children: [
                  const Expanded(child: GradientTitle('Study')),
                  AddChip(
                    label: '学習を追加',
                    onTap: () => openStudySessionForm(context, store),
                  ),
                ],
              ),
          const SizedBox(height: 4),
          Text(
            jpDate(store.focusedDate),
            style: TextStyle(color: NexusColors.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 14),
          _TotalStudyCard(),
          const SizedBox(height: 12),
          SectionRow(
            title: '科目別・今週の勉強時間',
            trailing: AddChip(
              label: '教科を追加',
              onTap: () => promptNewSubject(context, store),
            ),
          ),
          const SizedBox(height: 8),
          if (store.visibleSubjects.isEmpty)
            SizedBox(
              height: 124,
              child: Center(
                child: Text('教科はまだありません', style: TextStyle(color: NexusColors.textMuted)),
              ),
            )
          else
            SizedBox(
              height: 124 + 2 * (MediaQuery.textScalerOf(context).scale(20) - 20).clamp(0, double.infinity) + MediaQuery.textScalerOf(context).scale(20),
              child: ReorderableListView.builder(
                scrollDirection: Axis.horizontal,
                buildDefaultDragHandles: false,
                padding: EdgeInsets.zero,
                itemCount: store.visibleSubjects.length,
                onReorderItem: store.reorderSubjects,
                proxyDecorator: (child, index, animation) {
                  return AnimatedBuilder(
                    animation: animation,
                    builder: (context, _) => Transform.scale(scale: 1.05, child: child),
                  );
                },
                itemBuilder: (context, i) {
                  final s = store.visibleSubjects[i];
                  final hours = store.subjectWeekHours(s.id);
                  return Padding(
                    key: ValueKey(s.id),
                    padding: const EdgeInsets.only(right: 10),
                    child: SizedBox(
                      width: 132,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: Semantics(
                              container: true,
                              button: true,
                              onTap: () => openSubjectWeek(context, store, s.id),
                              child: ReorderableTapDragListener(
                                index: i,
                                enabled: store.visibleSubjects.length > 1,
                                onTap: () => openSubjectWeek(context, store, s.id),
                                child: GlassCard(
                                  borderColor: s.color.withValues(alpha: 0.35),
                                  glowColor: s.color,
                                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 30,
                                        height: 30,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: s.color.withValues(alpha: 0.14),
                                          borderRadius: BorderRadius.circular(9),
                                        ),
                                        child: Icon(s.icon, color: s.color, size: 17),
                                      ),
                                      const Spacer(),
                                      Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                                      Text(
                                        formatStudyHours(s.weekHours),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(color: s.color, fontWeight: FontWeight.w700),
                                      ),
                                      const SizedBox(height: 6),
                                      _WeekDots(hours: hours, color: s.color),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 4,
                            right: 4,
                            child: Semantics(
                              container: true,
                              button: true,
                              label: '${s.name}を削除',
                              child: _TinyDelete(
                                onTap: () async {
                                  final ok = await _confirmDelete(context, title: '教科を削除', body: '「${s.name}」を削除します。');
                                  if (!ok || !context.mounted) return;
                                  store.deleteSubject(s.id);
                                  showNexusToast(context, store.lastToast);
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          if (store.visibleSubjects.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'ダブルタップしてからドラッグすると順番を変えられます',
                style: TextStyle(color: NexusColors.textMuted, fontSize: 11),
              ),
            ),
          const SizedBox(height: 12),
          GlassCard(
            child: Column(
              children: [
                SectionRow(
                  title: '提出物',
                  trailing: AddChip(
                    label: '提出物を追加',
                    onTap: () => _addAssignment(context, store),
                  ),
                ),
                const SizedBox(height: 8),
                if (store.assignments.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text('提出物はまだありません', style: TextStyle(color: NexusColors.textMuted)),
                  ),
                for (final a in store.assignments)
                  _AssignmentRow(assignment: a, today: store.focusedDate, store: store),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _TimerCard(store: store),
          const SizedBox(height: 12),
          GlassCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('復習カード', style: TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(
                        '今日のキュー ${store.reviewDueCount()}枚',
                        style: TextStyle(color: NexusColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                FilledButton(
                  onPressed: () => _openReview(context, store),
                  child: const Text('復習する'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionRow(
                  title: '目標ロードマップ',
                  trailing: AddChip(
                    label: '目標を追加',
                    onTap: () => _addGoal(context, store),
                  ),
                ),
                const SizedBox(height: 8),
                if (store.goals.isEmpty)
                  Text('目標はまだありません', style: TextStyle(color: NexusColors.textMuted)),
                for (final goal in store.goals) ...[
                  _GoalBlock(goal: goal, store: store),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          GlassCard(
            child: Column(
              children: [
                SectionRow(
                  title: '試験カウントダウン',
                  trailing: AddChip(
                    label: '試験日を追加',
                    onTap: () => _addExam(context, store),
                  ),
                ),
                const SizedBox(height: 12),
                if (store.exams.isEmpty)
                  Text('試験日はまだありません', style: TextStyle(color: NexusColors.textMuted))
                else
                SizedBox(
                    height: 128,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: store.exams.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, i) {
                        final exam = store.exams[i];
                        return SizedBox(
                          width: 96,
                          child: Stack(
                            children: [
                              _ExamRing(exam: exam, today: store.focusedDate),
                              Positioned(
                                top: 0,
                                right: 0,
                                child: _TinyDelete(
                                  onTap: () async {
                                    final ok = await _confirmDelete(context, title: '試験日を削除', body: '「${exam.title}」を削除します。');
                                    if (!ok || !context.mounted) return;
                                    store.deleteExam(exam.id);
                                    showNexusToast(context, store.lastToast);
                                  },
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionRow(title: '今日の問題'),
                const SizedBox(height: 10),
                for (final p in store.problems) _ProblemRow(problem: p, store: store),
                const SizedBox(height: 8),
                _ProblemRecordAction(store: store),
              ],
            ),
          ),
        ],
      ),
    );
      },
    );
  }
}

class _PulsingPlay extends StatelessWidget {
  const _PulsingPlay({required this.running});

  final bool running;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [NexusColors.cyan, NexusColors.purple],
        ),
        boxShadow: NexusColors.isLight
            ? null
            : [
                BoxShadow(
                  color: NexusColors.cyan.withValues(alpha: 0.28),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: Icon(
        running ? Icons.pause_rounded : Icons.play_arrow_rounded,
        color: NexusColors.isLight ? Colors.white : Colors.black,
        size: 28,
      ),
    );
  }
}

class _TotalStudyCard extends StatelessWidget {
  const _TotalStudyCard();

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    return GlassCard(
      child: PeriodSlide(
        periodKey: dateKey(store.studyWeekMonday),
        onPrevious: () => store.shiftStudyWeek(-1),
        onNext: () => store.shiftStudyWeek(1),
        child: _TotalStudyWeekBody(store: store, week: store.studyWeek),
      ),
    );
  }
}

class _TotalStudyWeekBody extends StatelessWidget {
  const _TotalStudyWeekBody({required this.store, required this.week});

  final AppStore store;
  final DateTime week;

  @override
  Widget build(BuildContext context) {
    final series = store.weekChartSubjects(week);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(child: IgnorePointer(child: SectionRow(title: '総勉強時間'))),
            Expanded(child: IgnorePointer(
              child: Text(
                weekDaySpan(week),
                textAlign: TextAlign.end,
                style: TextStyle(color: NexusColors.textSecondary, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            )),
          ],
        ),
        const SizedBox(height: 8),
        IgnorePointer(
          child: Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: NexusColors.purple.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: NexusColors.purple.withValues(alpha: 0.25)),
                  ),
                  child: _Hours(
                    label: 'この週',
                    value: formatStudyHours(store.weekStudyHoursFor(week)),
                    color: NexusColors.purple,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: NexusColors.cyan.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: NexusColors.cyan.withValues(alpha: 0.25)),
                  ),
                  child: _Hours(
                    label: '累計',
                    value: formatStudyHours(store.totalStudyHours),
                    color: NexusColors.cyan,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (series.isNotEmpty)
          IgnorePointer(
            child: Wrap(
              spacing: 10,
              runSpacing: 6,
              children: [
                for (final s in series)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: s.color, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 4),
                      Text(s.name, style: TextStyle(color: NexusColors.textMuted, fontSize: 11)),
                    ],
                  ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        IgnorePointer(
          child: SizedBox(
            height: 126,
            child: StudyWeekChart(
              stacks: store.weekStackedHours(week),
              colors: [for (final s in series) s.color],
            ),
          ),
        ),
        const SizedBox(height: 6),
        IgnorePointer(
          child: Row(
            children: [
              const SizedBox(width: 34),
              for (final label in weekLabels)
                Expanded(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: NexusColors.textMuted, fontSize: 11),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TimerCard extends StatelessWidget {
  const _TimerCard({required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final selectedId = store.selectedTimerSubjectId;
    final subject = selectedId == null ? null : store.subjectById(selectedId);
    return InkWell(
      onTap: () => openFocusTimer(context),
      borderRadius: BorderRadius.circular(NexusColors.cardRadius),
      child: GlassCard(
        glowColor: NexusColors.cyan,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionRow(title: '集中タイマー'),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RepaintBoundary(
                        child: ShaderMask(
                          shaderCallback: (rect) =>
                              LinearGradient(colors: NexusColors.accentSweep)
                                  .createShader(rect),
                          child: LiveTimerBuilder(
                            builder: (context, store) {
                              return Text(
                                mmss(store.timerRemainingSeconds()),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 40,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (subject != null)
                        Text(
                          subject.name,
                          style: TextStyle(
                            color: subject.color,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
                _PulsingPlay(running: store.timerRunning),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AssignmentRow extends StatelessWidget {
  const _AssignmentRow({
    required this.assignment,
    required this.today,
    required this.store,
  });

  final Assignment assignment;
  final DateTime today;
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final risk = assignmentRisk(dueAt: assignment.dueAt, today: today, done: assignment.done);
    final color = switch (risk) {
      '要注意' => NexusColors.expense,
      '注意' => const Color(0xFFFFC857),
      _ => NexusColors.cyan,
    };
    final subject = store.subjectById(assignment.subjectId)?.name ?? '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Checkbox(
            value: assignment.done,
            semanticLabel: '${assignment.title}の完了',
            onChanged: (value) {
              if (value != null) store.setAssignmentDone(assignment.id, value);
            },
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(assignment.title),
                Text(
                  subject,
                  style: TextStyle(color: NexusColors.textMuted, fontSize: 11),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                assignment.done ? '完了' : daysLeftLabel(assignment.dueAt, today),
                style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
              ),
              Text(
                '${assignment.dueAt.month}/${assignment.dueAt.day}まで',
                style: TextStyle(color: NexusColors.textMuted, fontSize: 10),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TinyDelete extends StatelessWidget {
  const _TinyDelete({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: NexusColors.surface,
            shape: BoxShape.circle,
            border: Border.all(color: NexusColors.border),
          ),
          child: Icon(Icons.close, size: 12, color: NexusColors.textMuted),
        ),
      ),
    );
  }
}

Future<bool> _confirmDelete(BuildContext context, {required String title, required String body}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) {
      return AlertDialog(
        backgroundColor: NexusColors.card,
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('やめる')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('削除')),
        ],
      );
    },
  );
  return result == true;
}

class _GoalBlock extends StatelessWidget {
  const _GoalBlock({required this.goal, required this.store});

  final StudyGoal goal;
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final steps = goal.subGoals.asMap().entries
        .where((entry) => entry.value.title.trim().isNotEmpty).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(goal.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
            ),
            _TinyDelete(
              onTap: () async {
                final ok = await _confirmDelete(context, title: '目標を削除', body: '「${goal.title}」を削除します。');
                if (!ok || !context.mounted) return;
                store.deleteGoal(goal.id);
                showNexusToast(context, store.lastToast);
              },
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          [
            if (goal.target > 0) '現在 ${goal.current}  /  目標 ${goal.target}',
            '${jpDate(goal.dueAt)}まで',
          ].join('  /  '),
          style: TextStyle(color: NexusColors.textSecondary, fontSize: 12),
        ),
        const SizedBox(height: 10),
        if (steps.isNotEmpty)
          SizedBox(
            height: 72,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: steps.length,
              separatorBuilder: (_, _) => Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Container(width: 18, height: 2, color: NexusColors.cyan.withValues(alpha: 0.35)),
              ),
              itemBuilder: (context, i) {
                final step = steps[i].value;
                final original = steps[i].key;
                return InkWell(
                  onTap: () => store.toggleSubGoal(goal.id, original),
                  child: SizedBox(
                    width: 72,
                    child: Column(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: step.done ? NexusColors.cyan.withValues(alpha: 0.2) : NexusColors.surface,
                            border: Border.all(
                              color: step.done ? NexusColors.cyan : NexusColors.border,
                              width: 2,
                            ),
                          ),
                          child: Icon(
                            step.done ? Icons.check_rounded : Icons.flag_outlined,
                            size: 14,
                            color: step.done ? NexusColors.cyan : NexusColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          step.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: step.done ? NexusColors.textMuted : NexusColors.text,
                            decoration: step.done ? TextDecoration.lineThrough : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: goal.progress,
            minHeight: 8,
            color: NexusColors.cyan,
            backgroundColor: NexusColors.border,
          ),
        ),
      ],
    );
  }
}

class _ExamRing extends StatelessWidget {
  const _ExamRing({required this.exam, required this.today});

  final Exam exam;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final days = dateOnly(exam.examAt).difference(dateOnly(today)).inDays;
    final label = days < 0 ? '終了' : days == 0 ? '今日' : '$days日';
    return Column(
      children: [
        ProgressRing(
          progress: exam.countdownProgress(today),
          animate: false,
          size: 78,
          stroke: 6,
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          exam.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
        ),
        Text(
          '${exam.examAt.month}/${exam.examAt.day} (${exam.weekdayLabel})',
          style: TextStyle(color: NexusColors.textMuted, fontSize: 10),
        ),
      ],
    );
  }
}

class _Hours extends StatelessWidget {
  const _Hours({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: NexusColors.textMuted, fontSize: 12)),
        Text(value, style: TextStyle(color: color, fontSize: 24, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _ProblemRow extends StatelessWidget {
  const _ProblemRow({required this.problem, required this.store});

  final ProblemRecord problem;
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final subject = store.subjectById(problem.subjectId)?.name ?? '';
    final cards = store.reviewCards.where((c) => c.problemId == problem.id).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: NexusColors.surface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (problem.photoBytes != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.memory(
                  problem.photoBytes!,
                  width: 52,
                  height: 52,
                  fit: BoxFit.cover,
                  cacheWidth: imageCachePx(context, 52),
                  cacheHeight: imageCachePx(context, 52),
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.medium,
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.check_circle, color: NexusColors.cyan, size: 16),
                const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '$subject  ${problem.title}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              cards.map((c) => '${c.intervalStep}日後').join(' ・ '),
              style: TextStyle(color: NexusColors.textMuted, fontSize: 11),
            ),
            if (problem.answer.trim().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                '解答  ${problem.answer}',
                style: TextStyle(color: NexusColors.textSecondary, fontSize: 12),
              ),
            ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<StudySubject?> promptNewSubject(
  BuildContext context,
  AppStore store, {
  StudySubject? existing,
}) async {
  var name = existing?.name ?? '';
  var icon = existing?.icon ?? kStudyIcons.first;
  var color = existing?.color ?? NexusColors.boxPalette.first;
  final saved = await showNexusSheet<bool>(
    context: context,
    useRootNavigator: true,
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setSheet) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                existing == null ? '教科を追加' : '教科を編集',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: existing?.name ?? '',
                onChanged: (value) => name = value,
                autofocus: existing == null,
                style: TextStyle(color: NexusColors.text),
                decoration: const InputDecoration(labelText: '教科名'),
              ),
              const SizedBox(height: 8),
              BoxLookPicker(
                icon: icon,
                color: color,
                choices: kStudyIconChoices,
                iconAreaHeight: 176,
                onIcon: (value) => setSheet(() => icon = value),
                onColor: (value) => setSheet(() => color = value),
              ),
              const SizedBox(height: 4),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(existing == null ? '追加' : '保存'),
              ),
            ],
          );
        },
      );
    },
  );
  final text = name.trim();
  if (saved != true || text.isEmpty) return null;
  if (existing == null) {
    final subject = store.addSubject(name: text, icon: icon, color: color);
    if (context.mounted) showNexusToast(context, store.lastToast);
    return subject;
  }
  store.updateSubject(existing.copyWith(name: text, icon: icon, color: color));
  if (context.mounted) showNexusToast(context, store.lastToast);
  return store.subjectById(existing.id);
}

Future<void> openSubjectWeek(BuildContext context, AppStore store, String subjectId) async {
  await showNexusSheet<void>(
    context: context,
    builder: (context) {
      return ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final subject = store.subjectById(subjectId);
          if (subject == null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (Navigator.of(context).canPop()) Navigator.pop(context);
            });
            return const SizedBox.shrink();
          }
          final hours = store.subjectWeekHours(subject.id);
          final peak = hours.fold<double>(0, (a, b) => a > b ? a : b);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(subject.icon, color: subject.color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      subject.name,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                    ),
                  ),
                  TextButton(
                    onPressed: () => promptNewSubject(context, store, existing: subject),
                    child: const Text('編集'),
                  ),
                ],
              ),
              Text(
                '今週 ${formatStudyHours(subject.weekHours)}',
                style: TextStyle(color: subject.color, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                '数字を押すとその日の勉強時間を編集できます',
                style: TextStyle(color: NexusColors.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < 7; i++) ...[
                Row(
                  children: [
                    SizedBox(
                      width: 22,
                      child: Text(
                        weekLabels[i],
                        style: TextStyle(
                          color: hours[i] > 0 ? NexusColors.text : NexusColors.textMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          minHeight: 8,
                          value: peak <= 0 ? 0 : hours[i] / peak,
                          color: subject.color,
                          backgroundColor: NexusColors.border.withValues(alpha: 0.45),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () => _editSubjectDayHours(
                        context,
                        store,
                        subject: subject,
                        weekdayIndex: i,
                        hours: hours[i],
                      ),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                        child: SizedBox(
                          width: 56,
                          child: Text(
                            hours[i] <= 0 ? '—' : formatStudyHours(hours[i]),
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              color: hours[i] > 0 ? subject.color : NexusColors.cyan,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              decoration: TextDecoration.underline,
                              decorationColor: (hours[i] > 0 ? subject.color : NexusColors.cyan)
                                  .withValues(alpha: 0.5),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ],
          );
        },
      );
    },
  );
}

Future<void> _editSubjectDayHours(
  BuildContext context,
  AppStore store, {
  required StudySubject subject,
  required int weekdayIndex,
  required double hours,
}) async {
  var minutes = (hours * 60).round();
  final saved = await showNexusSheet<int>(
    context: context,
    useRootNavigator: true,
    builder: (sheet) {
      return StatefulBuilder(
        builder: (sheet, setSheet) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${subject.name}  ${weekLabels[weekdayIndex]}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Text('勉強時間', style: TextStyle(color: NexusColors.textMuted, fontSize: 12)),
              const SizedBox(height: 8),
              DurationMinutesPicker(
                minutes: minutes,
                onChanged: (value) => setSheet(() => minutes = value),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => Navigator.pop(sheet, minutes),
                child: const Text('保存'),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: () => Navigator.pop(sheet, 0),
                child: Text('削除', style: TextStyle(color: NexusColors.expense)),
              ),
            ],
          );
        },
      );
    },
  );
  if (saved == null) return;
  store.setSubjectDayMinutes(
    subjectId: subject.id,
    day: store.studyWeekMonday.add(Duration(days: weekdayIndex)),
    minutes: saved,
  );
  if (context.mounted) showNexusToast(context, store.lastToast);
}

class _WeekDots extends StatelessWidget {
  const _WeekDots({required this.hours, required this.color});

  final List<double> hours;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < 7; i++)
          Container(
            width: 7,
            height: 7,
            margin: EdgeInsets.only(right: i == 6 ? 0 : 4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: hours[i] > 0 ? color : NexusColors.border,
            ),
          ),
      ],
    );
  }
}

Future<void> openStudySessionForm(BuildContext context, AppStore store, {StudySession? existing}) async {
  String? subjectId = existing?.subjectId ??
      (store.visibleSubjects.isEmpty ? null : store.visibleSubjects.first.id);
  var minutes = existing?.minutes ?? 30;
  var focus = existing?.focus ?? StudyFocus.three;
  var at = existing?.at ?? store.studyEntryDate;
  final saved = await showNexusSheet<bool>(
    context: context,
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setSheet) {
          final picker = [
            ...store.visibleSubjects,
            if (existing != null)
              for (final s in store.subjects)
                if (s.id == existing.subjectId && s.archived) s,
          ];
          return SingleChildScrollView(
            child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                existing == null ? '学習を追加' : '学習を編集',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in picker)
                    GestureDetector(
                      onTap: () => setSheet(() => subjectId = s.id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: subjectId == s.id
                              ? s.color.withValues(alpha: 0.22)
                              : NexusColors.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: subjectId == s.id ? s.color : NexusColors.border,
                          ),
                        ),
                        child: Text(
                          s.name,
                          style: TextStyle(
                            color: subjectId == s.id ? s.color : NexusColors.text,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ActionChip(
                    avatar: Icon(Icons.add, size: 16, color: NexusColors.cyan),
                    label: const Text('＋ 教科を追加'),
                    labelStyle: TextStyle(color: NexusColors.cyan, fontWeight: FontWeight.w700),
                    onPressed: () async {
                      final created = await promptNewSubject(context, store);
                      if (created != null) setSheet(() => subjectId = created.id);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: dateOnly(at),
                    firstDate: DateTime(at.year - 2),
                    lastDate: DateTime(at.year + 1, 12, 31),
                  );
                  if (picked != null) {
                    setSheet(() {
                      at = DateTime(picked.year, picked.month, picked.day, at.hour, at.minute);
                    });
                  }
                },
                child: Text('日付  ${jpDate(at)}'),
              ),
              const SizedBox(height: 8),
              DurationMinutesPicker(
                minutes: minutes,
                onChanged: (value) => setSheet(() => minutes = value),
              ),
              const SizedBox(height: 8),
              Text('集中度（1〜5）', style: TextStyle(color: NexusColors.textSecondary, fontSize: 12)),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final value in StudyFocus.values) ...[
                    if (value.index > 0) const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        showCheckmark: false,
                        label: Center(child: Text(value.label)),
                        selected: focus == value,
                        selectedColor: NexusColors.cyan.withValues(alpha: 0.25),
                        labelStyle: TextStyle(
                          color: focus == value ? NexusColors.cyan : NexusColors.text,
                          fontWeight: FontWeight.w700,
                        ),
                        onSelected: (_) => setSheet(() => focus = value),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: subjectId == null ? null : () => Navigator.pop(context, true),
                child: Text(existing == null ? '記録する' : '保存'),
              ),
              if (existing != null) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text('削除', style: TextStyle(color: NexusColors.expense)),
                ),
              ],
            ],
          ),
          );
        },
      );
    },
  );
  if (saved == true && subjectId != null && minutes > 0) {
    if (existing == null) {
      store.addStudySession(subjectId: subjectId!, minutes: minutes, focus: focus, at: at);
    } else {
      store.updateStudySession(
        existing.copyWith(subjectId: subjectId, minutes: minutes, focus: focus, at: at),
      );
    }
    if (context.mounted) {
      nexusHaptic();
      showNexusToast(context, store.lastToast);
    }
    return;
  }
  if (saved == false && existing != null) {
    if (!context.mounted) return;
    final ok = await _confirmDelete(context, title: '学習を削除', body: 'この学習記録を削除します。');
    if (!ok || !context.mounted) return;
    store.deleteStudySession(existing.id);
    showNexusToast(context, store.lastToast);
  }
}

Future<void> _addAssignment(BuildContext context, AppStore store) async {
  if (store.visibleSubjects.isEmpty) {
    final created = await promptNewSubject(context, store);
    if (created == null || !context.mounted) return;
  }
  final title = TextEditingController();
  var subjectId = store.visibleSubjects.first.id;
  var due = store.focusedDate.add(const Duration(days: 3));
  final saved = await showNexusSheet<bool>(
    waitForExitTransition: true,
    context: context,
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setSheet) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('提出物を追加', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              DropdownButton<String>(
                value: subjectId,
                dropdownColor: NexusColors.card,
                isExpanded: true,
                items: [
                  for (final s in store.visibleSubjects)
                    DropdownMenuItem(value: s.id, child: Text(s.name)),
                ],
                onChanged: (v) => setSheet(() => subjectId = v ?? subjectId),
              ),
              TextField(
                controller: title,
                style: TextStyle(color: NexusColors.text),
                decoration: const InputDecoration(labelText: '提出物名'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: due,
                    firstDate: store.focusedDate.subtract(const Duration(days: 1)),
                    lastDate: DateTime(store.focusedDate.year + 2),
                  );
                  if (picked != null) setSheet(() => due = picked);
                },
                child: Text('期限  ${jpDate(due)}（${daysLeftLabel(due, store.focusedDate)}）'),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('追加'),
              ),
            ],
          );
        },
      );
    },
  );
  if (saved == true && title.text.trim().isNotEmpty) {
    store.addAssignment(subjectId: subjectId, title: title.text.trim(), dueAt: due);
    if (context.mounted) showNexusToast(context, store.lastToast);
  }
  title.dispose();
}

Future<void> _addExam(BuildContext context, AppStore store) async {
  final title = TextEditingController();
  var examAt = store.focusedDate.add(const Duration(days: 14));
  final saved = await showNexusSheet<bool>(
    context: context,
    waitForExitTransition: true,
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setSheet) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('試験日を追加', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              TextField(
                controller: title,
                style: TextStyle(color: NexusColors.text),
                decoration: const InputDecoration(labelText: '科目・試験名'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: examAt,
                    firstDate: store.focusedDate,
                    lastDate: DateTime(store.focusedDate.year + 2),
                  );
                  if (picked != null) setSheet(() => examAt = picked);
                },
                child: Text('試験日  ${jpDate(examAt)}（${daysLeftLabel(examAt, store.focusedDate)}）'),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('追加'),
              ),
            ],
          );
        },
      );
    },
  );
  if (saved == true && title.text.trim().isNotEmpty) {
    store.addExam(title: title.text.trim(), examAt: examAt);
    if (context.mounted) showNexusToast(context, store.lastToast);
  }
  title.dispose();
}

Future<void> _addGoal(BuildContext context, AppStore store) async {
  final title = TextEditingController();
  final target = TextEditingController();
  final steps = [TextEditingController(text: '基礎')];
  var due = DateTime(store.focusedDate.year, store.focusedDate.month + 3, store.focusedDate.day);
  final saved = await showNexusSheet<bool>(
    context: context,
    waitForExitTransition: true,
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setSheet) {
          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('目標ロードマップ', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(
                  'ゴールまでの地点を並べて、進んだらタップでチェックできます。',
                  style: TextStyle(color: NexusColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: title,
                  style: TextStyle(color: NexusColors.text),
                  decoration: const InputDecoration(labelText: '目標名（例: TOEIC 800）'),
                ),
                TextField(
                  controller: target,
                  keyboardType: TextInputType.number,
                  style: TextStyle(color: NexusColors.text),
                  decoration: const InputDecoration(labelText: '目標値（任意）'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: due,
                      firstDate: store.focusedDate,
                      lastDate: DateTime(store.focusedDate.year + 3),
                    );
                    if (picked != null) setSheet(() => due = picked);
                  },
                  child: Text('期限  ${jpDate(due)}'),
                ),
                const SizedBox(height: 10),
                Text('ルート', style: TextStyle(color: NexusColors.textSecondary, fontSize: 12)),
                for (var i = 0; i < steps.length; i++)
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 11,
                        backgroundColor: NexusColors.cyan.withValues(alpha: 0.16),
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(fontSize: 11, color: NexusColors.cyan, fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: steps[i],
                          style: TextStyle(color: NexusColors.text),
                          decoration: InputDecoration(labelText: '地点 ${i + 1}'),
                        ),
                      ),
                      IconButton(
                        onPressed: steps.length == 1
                            ? null
                            : () => setSheet(() {
                                steps[i].dispose();
                                steps.removeAt(i);
                              }),
                        icon: Icon(Icons.remove_circle_outline, size: 18, color: NexusColors.textMuted),
                      ),
                    ],
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setSheet(() => steps.add(TextEditingController())),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('地点を足す'),
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('ロードマップを作る'),
                ),
              ],
            ),
          );
        },
      );
    },
  );
  if (saved == true && title.text.trim().isNotEmpty) {
    store.addGoal(
      title: title.text.trim(),
      current: 0,
      target: int.tryParse(target.text) ?? 0,
      dueAt: due,
      subGoalTitles: [for (final c in steps) c.text],
    );
    if (context.mounted) showNexusToast(context, store.lastToast);
  }
  title.dispose();
  target.dispose();
  for (final c in steps) {
    c.dispose();
  }
}

class _ProblemRecordAction extends StatefulWidget {
  const _ProblemRecordAction({required this.store});
  final AppStore store;

  @override
  State<_ProblemRecordAction> createState() => _ProblemRecordActionState();
}

class _ProblemRecordActionState extends State<_ProblemRecordAction> {
  bool _busy = false;
  bool _preparing = false;

  Future<void> _start() async {
    if (_busy) return;
    setState(() { _busy = true; _preparing = true; });
    try {
      await _recordProblem(context, widget.store, onPrepared: () {
        if (mounted) setState(() => _preparing = false);
      });
    } finally {
      if (mounted) setState(() { _busy = false; _preparing = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_busy) {
      return Semantics(
        liveRegion: true,
        child: Text(_preparing ? '写真を準備しています' : '問題を入力しています'),
      );
    }
    return AddChip(label: '問題を記録', onTap: _start);
  }
}

Future<Uint8List?> _takeProblemPhoto(BuildContext context) async {
  final picker = ImagePicker();
  Future<Uint8List?> from(ImageSource source) async {
    final file = await picker.pickImage(source: source, imageQuality: 70, maxWidth: 1600);
    if (file == null) return null;
    return file.readAsBytes();
  }

  try {
    final bytes = await from(ImageSource.camera);
    if (bytes != null) return bytes;
  } catch (_) {
    if (context.mounted) {
      showNexusToast(context, 'カメラを起動できないので、ギャラリーから選びます');
    }
  }
  if (!context.mounted) return null;
  try {
    return await from(ImageSource.gallery);
  } catch (_) {
    if (context.mounted) {
      showNexusToast(context, '写真を取得できませんでした');
    }
    return null;
  }
}

Future<void> _recordProblem(BuildContext context, AppStore store, {required VoidCallback onPrepared}) async {
  final rawPhoto = await _takeProblemPhoto(context);
  if (rawPhoto == null || !context.mounted) return;
  // Let the preparation status paint before the synchronous Web fallback starts.
  await WidgetsBinding.instance.endOfFrame;
  await Future<void>.delayed(Duration.zero);
  if (!context.mounted) return;
  Uint8List photo;
  try {
    photo = (await compressForFirestoreAsync(
      rawPhoto,
      byteLimit: ProblemRecord.maxPhotoBytes,
      maxDimension: 1600,
    )).bytes;
  } catch (_) {
    if (context.mounted) showNexusToast(context, '写真を縮小できませんでした。別の写真を選んでください');
    return;
  }
  if (!context.mounted) return;
  if (photo.isEmpty || photo.length > ProblemRecord.maxPhotoBytes) {
    showNexusToast(context, '写真を保存できるサイズに縮小できませんでした。別の写真を選んでください');
    return;
  }

  onPrepared();
  final title = TextEditingController();
  final answer = TextEditingController();
  if (store.visibleSubjects.isEmpty) {
    final created = await promptNewSubject(context, store);
    if (created == null || !context.mounted) {
      title.dispose();
      answer.dispose();
      return;
    }
  }
  var subjectId = store.visibleSubjects.first.id;
  final saved = await showNexusSheet<bool>(
    context: context,
    waitForExitTransition: true,
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setSheet) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('問題を記録', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  photo,
                  height: 140,
                  fit: BoxFit.cover,
                  cacheHeight: imageCachePx(context, 140),
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.medium,
                ),
              ),
              const SizedBox(height: 12),
              DropdownButton<String>(
                value: subjectId,
                dropdownColor: NexusColors.card,
                isExpanded: true,
                items: [
                  for (final s in store.visibleSubjects)
                    DropdownMenuItem(value: s.id, child: Text(s.name)),
                ],
                onChanged: (v) => setSheet(() => subjectId = v ?? subjectId),
              ),
              TextField(
                controller: title,
                style: TextStyle(color: NexusColors.text),
                decoration: const InputDecoration(labelText: '問題名（任意）'),
              ),
              TextField(
                controller: answer,
                minLines: 2,
                maxLines: 4,
                style: TextStyle(color: NexusColors.text),
                decoration: const InputDecoration(labelText: '解答（任意）'),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('保存'),
              ),
            ],
          );
        },
      );
    },
  );
  if (saved == true) {
    final name = title.text.trim().isEmpty ? '問題 ${store.problems.length + 1}' : title.text.trim();
    store.addProblem(subjectId: subjectId, title: name, photoBytes: photo, answer: answer.text.trim());
    if (context.mounted) showNexusToast(context, store.lastToast);
  }
  title.dispose();
  answer.dispose();
}

Future<void> _openReview(BuildContext context, AppStore store) async {
  final due = store.reviewCards
      .where((c) => c.status == 'pending' && !c.dueAt.isAfter(store.focusedDate))
      .toList();
  await showNexusSheet<void>(
    context: context,
    builder: (context) {
      if (due.isEmpty) {
        return Padding(
          padding: const EdgeInsets.all(12),
          child: Text('今日の復習はありません。', style: TextStyle(color: NexusColors.textSecondary)),
        );
      }
      final card = due.first;
      final problem = store.problems.firstWhere((p) => p.id == card.problemId);
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (problem.photoBytes != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(
                problem.photoBytes!,
                height: 160,
                fit: BoxFit.cover,
                cacheHeight: imageCachePx(context, 160),
                gaplessPlayback: true,
                filterQuality: FilterQuality.medium,
              ),
            ),
            const SizedBox(height: 12),
          ],
          Text(problem.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          if (problem.answer.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(problem.answer, style: TextStyle(color: NexusColors.textSecondary)),
          ],
          const SizedBox(height: 6),
          Text('${card.intervalStep}日後カード', style: TextStyle(color: NexusColors.textMuted)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final rating in ReviewRating.values)
                OutlinedButton(
                  onPressed: () {
                    store.rateReview(card.id, rating);
                    Navigator.pop(context);
                  },
                  child: Text(switch (rating) {
                    ReviewRating.again => 'もう一度',
                    ReviewRating.hard => '難しい',
                    ReviewRating.normal => '普通',
                    ReviewRating.easy => '簡単',
                  }),
                ),
            ],
          ),
        ],
      );
    },
  );
}
