import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/tts_service.dart';
import '../models/phoneme_feedback.dart';
import 'articulatory_sheet.dart';

/// Displays concrete, word-by-word pronunciation critique after the user
/// finishes speaking — replacing vague percentages with exact words to fix,
/// what was heard instead, syllable stress guides, and audio/mouth demos.
class ScoreCardWidget extends StatelessWidget {
  final PronunciationFeedback feedback;
  final String selectedAccent;
  final VoidCallback? onRetry;
  final VoidCallback? onNext;

  const ScoreCardWidget({
    Key? key,
    required this.feedback,
    this.selectedAccent = '🇺🇸 General American',
    this.onRetry,
    this.onNext,
  }) : super(key: key);

  Color _verdictAccentColor() {
    final label = feedback.gradeLabel.toLowerCase();
    if (label == 'excellent' || label == 'great') return const Color(0xFF10B981);
    if (label == 'almost there' || label == 'good effort') return const Color(0xFFF59E0B);
    return const Color(0xFFEF4444);
  }

  IconData _verdictIcon() {
    final label = feedback.gradeLabel.toLowerCase();
    if (label == 'excellent' || label == 'great') return Icons.verified;
    if (label == 'almost there' || label == 'good effort') return Icons.trending_up;
    return Icons.record_voice_over;
  }

  @override
  Widget build(BuildContext context) {
    final tts = Provider.of<TtsService>(context, listen: false);

    // Special clean state for gibberish / unrelated / mumbled speech
    if (feedback.isGibberish) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFEF4444).withOpacity(0.55), width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withOpacity(0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.warning_amber_rounded, color: Color(0xFFF87171), size: 24),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Speak clearly and what is written',
                    style: TextStyle(
                      color: Color(0xFFFCA5A5),
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      height: 1.25,
                    ),
                  ),
                ),
              ],
            ),
            if (feedback.spokenTranscript.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'We heard: "${feedback.spokenTranscript}"',
                style: const TextStyle(color: Colors.white60, fontSize: 13),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              feedback.gradeSummary,
              style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
            ),
          ],
        ),
      );
    }

    final accent = _verdictAccentColor();
    final toFix = feedback.wordsToFix;
    final clear = feedback.clearWords;
    final total = feedback.totalWordCount > 0 ? feedback.totalWordCount : feedback.words.length;
    final clearCount = feedback.clearWordCount > 0 || feedback.words.isEmpty
        ? feedback.clearWordCount
        : clear.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Verdict Summary Card (Clear Label + Word Count Bar — no vague %)
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: accent.withOpacity(0.45), width: 1.4),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: accent.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(_verdictIcon(), color: accent, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          feedback.gradeLabel.isNotEmpty ? feedback.gradeLabel : 'Review',
                          style: TextStyle(
                            color: accent,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$clearCount of $total words pronounced clearly',
                          style: const TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Word-by-word visual status strip (one segment per word)
              if (feedback.words.isNotEmpty)
                Row(
                  children: feedback.words.map((w) {
                    final segColor = w.verdict == WordVerdict.clear
                        ? const Color(0xFF10B981)
                        : (w.verdict == WordVerdict.needsWork
                            ? const Color(0xFFF59E0B)
                            : const Color(0xFFEF4444));
                    return Expanded(
                      child: Container(
                        height: 7,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: segColor,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              if (feedback.gradeSummary.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  feedback.gradeSummary,
                  style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.4),
                ),
              ],
              if (feedback.paceNote.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.speed, size: 15, color: Color(0xFF38BDF8)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        feedback.paceNote,
                        style: const TextStyle(color: Colors.white60, fontSize: 12, height: 1.3),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),

        // 2. Specific Word-by-Word Critique Cards
        if (toFix.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.auto_fix_high, size: 16, color: Color(0xFFFACC15)),
              const SizedBox(width: 6),
              Text(
                'Words to Fix (${toFix.length})',
                style: const TextStyle(
                  color: Color(0xFFFACC15),
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...toFix.map((wordScore) {
            final isSkipped = wordScore.verdict == WordVerdict.skipped;
            final badgeColor = isSkipped ? const Color(0xFFEF4444) : const Color(0xFFF59E0B);
            final focusPhonemeObj = wordScore.phonemes.isEmpty
                ? null
                : wordScore.phonemes.firstWhere(
                    (p) => p.phoneme == wordScore.focusPhoneme,
                    orElse: () => wordScore.phonemes.first,
                  );

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: badgeColor.withOpacity(0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          wordScore.word,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (wordScore.syllableGuide != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            wordScore.syllableGuide!,
                            style: const TextStyle(
                              color: Color(0xFF818CF8),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ],
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: badgeColor.withOpacity(0.16),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          isSkipped ? 'Skipped' : 'Unclear',
                          style: TextStyle(
                            color: badgeColor,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (!isSkipped && wordScore.heardWord != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'We heard: "${wordScore.heardWord}"',
                      style: TextStyle(
                        color: badgeColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (wordScore.critique != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      wordScore.critique!,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF38BDF8),
                          side: BorderSide(color: const Color(0xFF38BDF8).withOpacity(0.45)),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () => tts.speakWord(wordScore.word, accent: selectedAccent),
                        icon: const Icon(Icons.volume_up, size: 15),
                        label: const Text('Hear word', style: TextStyle(fontSize: 12)),
                      ),
                      if (focusPhonemeObj != null)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFA5B4FC),
                            side: BorderSide(color: const Color(0xFF818CF8).withOpacity(0.45)),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () =>
                              ArticulatorySheet.show(context, focusPhonemeObj, wordScore.word),
                          icon: const Icon(Icons.menu_book, size: 15),
                          label: Text(
                            'Mouth guide /${focusPhonemeObj.phoneme}/',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],

        // 3. Words Pronounced Clearly
        if (clear.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text(
            'Pronounced Clearly',
            style: TextStyle(
              color: Color(0xFF34D399),
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: clear.map((w) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF10B981).withOpacity(0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.check, size: 13, color: Color(0xFF34D399)),
                    const SizedBox(width: 4),
                    Text(
                      w.word,
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],

        // 4. Extra Coaching Tips
        if (feedback.tips.isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF1E293B).withOpacity(0.75),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: feedback.tips
                  .map(
                    (tip) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: Icon(Icons.lightbulb_outline, size: 15, color: Color(0xFFFACC15)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              tip,
                              style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.35),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ],
    );
  }
}
