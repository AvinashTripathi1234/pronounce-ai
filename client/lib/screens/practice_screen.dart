import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/on_device_speech_service.dart';
import '../core/phonetic_scorer.dart';
import '../core/tts_service.dart';
import '../models/exercise.dart';
import '../widgets/phoneme_highlighter.dart';
import '../widgets/audio_visualizer.dart';
import '../widgets/score_card.dart';

class PracticeScreen extends StatefulWidget {
  const PracticeScreen({Key? key}) : super(key: key);

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  int _currentExerciseIndex = 0;
  final List<Exercise> _exercises = List<Exercise>.from(Exercise.defaultExercises);
  String _selectedAccent = '🇺🇸 General American';

  Exercise get _currentExercise => _exercises[_currentExerciseIndex];

  String _shortAccentLabel(String accent) {
    if (accent.contains('British')) return '🇬🇧 UK';
    if (accent.contains('Australian')) return '🇦🇺 AU';
    if (accent.contains('Canadian')) return '🇨🇦 CA';
    return '🇺🇸 US';
  }

  Future<void> _togglePractice(OnDeviceSpeechService speech) async {
    if (speech.isListening) {
      await speech.stopListening();
      return;
    }

    await speech.startListening(
      targetSentence: _currentExercise.sentence,
      accent: _selectedAccent,
    );
  }

  void _nextExercise(OnDeviceSpeechService speech) {
    speech.clearSession();
    setState(() {
      _currentExerciseIndex = (_currentExerciseIndex + 1) % _exercises.length;
    });
  }

  void _prevExercise(OnDeviceSpeechService speech) {
    speech.clearSession();
    setState(() {
      _currentExerciseIndex =
          (_currentExerciseIndex - 1 + _exercises.length) % _exercises.length;
    });
  }

  void _showCustomSentenceDialog(OnDeviceSpeechService speech) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Practice Custom Sentence',
          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Type any English word or sentence to get instant phoneme breakdown, native audio, and real speech scoring:',
              style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              maxLines: 2,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                filled: true,
                fillColor: const Color(0xFF0F172A),
                hintText: 'e.g. I think this is thoroughly wonderful',
                hintStyle: const TextStyle(color: Colors.white30, fontSize: 13),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.white12),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF6366F1),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () {
              final text = controller.text.trim();
              if (text.isEmpty) return;
              final newExercise = Exercise(
                id: 'custom-${DateTime.now().millisecondsSinceEpoch}',
                title: 'Custom Practice',
                sentence: text,
                ipaDisplay: PhoneticScorer.estimateIpa(text),
                difficulty: 'Custom',
                targetPhonemes: const [],
                hint: 'Speak clearly at a natural pace to evaluate every word.',
              );
              speech.clearSession();
              setState(() {
                _exercises.add(newExercise);
                _currentExerciseIndex = _exercises.length - 1;
              });
              Navigator.pop(ctx);
            },
            child: const Text('Practice'),
          ),
        ],
      ),
    );
  }

  void _showAccentPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final accents = [
          '🇺🇸 General American',
          '🇬🇧 British (RP)',
          '🇦🇺 Australian English',
          '🇨🇦 Canadian English',
        ];
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Select Target Accent',
                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              ...accents.map(
                (accent) => ListTile(
                  title: Text(accent, style: const TextStyle(color: Colors.white70)),
                  trailing: _selectedAccent == accent
                      ? const Icon(Icons.check, color: Color(0xFF10B981))
                      : null,
                  onTap: () {
                    setState(() => _selectedAccent = accent);
                    Navigator.pop(ctx);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final speech = Provider.of<OnDeviceSpeechService>(context);
    final tts = Provider.of<TtsService>(context);
    final isListening = speech.isListening;
    final isInitializing = speech.status == SpeechSessionStatus.initializing;
    final feedback = speech.currentFeedback;
    final showEvaluation =
        speech.status == SpeechSessionStatus.evaluated && feedback.isFinal && !isListening;
    final showPhonemeChips = showEvaluation && !feedback.isGibberish;

    return Scaffold(
      backgroundColor: const Color(0xFF090D16),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                ),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF6366F1).withOpacity(0.35),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: const Icon(Icons.graphic_eq, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 8),
            const Flexible(
              child: Text(
                'PronounceAI',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: Colors.white),
              ),
            ),
          ],
        ),
        actions: [
          // Compact Accent Selector Pill (prevents overlap on narrow phones)
          Center(
            child: GestureDetector(
              onTap: _showAccentPicker,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _shortAccentLabel(_selectedAccent),
                      style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w600),
                    ),
                    const Icon(Icons.arrow_drop_down, color: Colors.white54, size: 16),
                  ],
                ),
              ),
            ),
          ),
          // Custom sentence button
          IconButton(
            icon: const Icon(Icons.edit_note, color: Colors.white70, size: 22),
            tooltip: 'Custom Sentence',
            onPressed: () => _showCustomSentenceDialog(speech),
          ),
          // Live Status Dot Pill
          Center(
            child: Container(
              margin: const EdgeInsets.only(right: 14),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: isListening
                    ? const Color(0xFF10B981).withOpacity(0.18)
                    : Colors.white.withOpacity(0.06),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isListening ? const Color(0xFF10B981) : Colors.white24,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 3.5,
                    backgroundColor: isListening ? const Color(0xFF10B981) : const Color(0xFF38BDF8),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    isListening ? 'Listening' : 'Ready',
                    style: TextStyle(
                      fontSize: 11,
                      color: isListening ? const Color(0xFF10B981) : Colors.white70,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 10.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Progress / Session Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF10B981).withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          speech.completedAttempts > 0 ? Icons.emoji_events : Icons.offline_pin,
                          size: 13,
                          color: const Color(0xFF34D399),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          showEvaluation && !feedback.isGibberish && feedback.totalWordCount > 0
                              ? '${speech.completedAttempts} Done • ${feedback.clearWordCount}/${feedback.totalWordCount} Clear'
                              : 'On-Device Mode',
                          style: const TextStyle(
                            color: Color(0xFF34D399),
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    'Sentence ${_currentExerciseIndex + 1} of ${_exercises.length}',
                    style: const TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // Main Exercise Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1E1B4B), Color(0xFF0F172A)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFF6366F1).withOpacity(0.35)),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF6366F1).withOpacity(0.12),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            _currentExercise.title,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF818CF8),
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            _currentExercise.difficulty,
                            style: const TextStyle(color: Colors.white70, fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    // Plain target sentence before/during speaking; colored phoneme chips only after a valid attempt
                    PhonemeHighlighterWidget(
                      words: showPhonemeChips ? feedback.words : const [],
                      fallbackSentence: _currentExercise.sentence,
                    ),
                    // Show IPA & articulation hint only AFTER the user has spoken
                    if (showPhonemeChips) ...[
                      const SizedBox(height: 14),
                      if (_currentExercise.ipaDisplay.isNotEmpty) ...[
                        Text(
                          _currentExercise.ipaDisplay,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            color: Colors.white54,
                            fontSize: 13,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        _currentExercise.hint,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white38, fontSize: 12, height: 1.3),
                      ),
                    ],
                    const SizedBox(height: 16),
                    // Native Speaker Audio Replay Button
                    GestureDetector(
                      onTap: () => tts.speakSentence(
                        _currentExercise.sentence,
                        accent: _selectedAccent,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: tts.isSpeaking
                              ? const Color(0xFF6366F1).withOpacity(0.3)
                              : Colors.white.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: tts.isSpeaking
                                ? const Color(0xFF818CF8)
                                : Colors.white24,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              tts.isSpeaking ? Icons.volume_up : Icons.volume_up_outlined,
                              size: 16,
                              color: tts.isSpeaking ? const Color(0xFF818CF8) : Colors.white70,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              tts.isSpeaking ? 'Playing Native Audio...' : 'Hear Native Pronunciation',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: tts.isSpeaking ? const Color(0xFF818CF8) : Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Show "You said" only AFTER speaking finishes (never during pre-speech or live grading)
              if (showEvaluation && !feedback.isGibberish && speech.liveTranscript.isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.record_voice_over, size: 16, color: Color(0xFF38BDF8)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'You said: "${speech.liveTranscript}"',
                          style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.3),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Inline friendly error message
              if (speech.errorMessage != null) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFEF4444).withOpacity(0.35)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, size: 18, color: Color(0xFFFCA5A5)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          speech.errorMessage!,
                          style: const TextStyle(color: Color(0xFFFECACA), fontSize: 12, height: 1.35),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 18),

              // Live Audio Waveform Visualizer (reacts to microphone volume!)
              AudioVisualizerWidget(
                isRecording: isListening,
                soundLevel: speech.soundLevel,
              ),

              const SizedBox(height: 16),

              // Central Record Button & Exercise Navigation
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed: () => _prevExercise(speech),
                    icon: const Icon(Icons.skip_previous, color: Colors.white60, size: 28),
                    tooltip: 'Previous Sentence',
                  ),
                  const SizedBox(width: 16),
                  GestureDetector(
                    onTap: isInitializing ? null : () => _togglePractice(speech),
                    child: Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: isListening
                              ? [const Color(0xFFEF4444), const Color(0xFFDC2626)]
                              : [const Color(0xFF6366F1), const Color(0xFF4F46E5)],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: (isListening
                                    ? const Color(0xFFEF4444)
                                    : const Color(0xFF6366F1))
                                .withOpacity(0.45),
                            blurRadius: 22,
                            spreadRadius: 5,
                          ),
                        ],
                      ),
                      child: Center(
                        child: isInitializing
                            ? const CircularProgressIndicator(color: Colors.white, strokeWidth: 3)
                            : Icon(
                                isListening ? Icons.stop : Icons.mic,
                                color: Colors.white,
                                size: 36,
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  IconButton(
                    onPressed: () => _nextExercise(speech),
                    icon: const Icon(Icons.skip_next, color: Colors.white60, size: 28),
                    tooltip: 'Next Sentence',
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                isListening
                    ? 'Listening on-device • Tap stop when finished'
                    : isInitializing
                        ? 'Preparing microphone...'
                        : 'Tap mic and read the sentence aloud',
                style: const TextStyle(color: Colors.white38, fontSize: 12),
              ),

              // Results Section — shown ONLY after the user has finished speaking
              if (showEvaluation) ...[
                const SizedBox(height: 20),
                ScoreCardWidget(
                  feedback: feedback,
                  selectedAccent: _selectedAccent,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white70,
                          side: const BorderSide(color: Colors.white24),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () => _togglePractice(speech),
                        icon: const Icon(Icons.replay, size: 18),
                        label: const Text('Try Again'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF6366F1),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () => _nextExercise(speech),
                        icon: const Icon(Icons.arrow_forward, size: 18),
                        label: const Text('Next Sentence'),
                      ),
                    ),
                  ],
                ),
              ],

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
