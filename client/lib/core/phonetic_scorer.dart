import 'dart:math' as math;
import '../models/phoneme_feedback.dart';

/// On-device pronunciation scorer that aligns recognized speech against a
/// target sentence word-by-word and phoneme-by-phoneme. Works 100% locally
/// without any backend server.
class PhoneticScorer {
  static const Map<String, List<String>> _ipaDict = {
    // Exercise 1: Voiced & Voiceless 'TH'
    'the': ['ð', 'ə'],
    'weather': ['w', 'ɛ', 'ð', 'ər'],
    'is': ['ɪ', 'z'],
    'better': ['b', 'ɛ', 't', 'ər'],
    'through': ['θ', 'r', 'uː'],
    'storm': ['s', 't', 'ɔː', 'r', 'm'],

    // Exercise 2: Rhotic R & Liquids
    'practice': ['p', 'r', 'æ', 'k', 't', 'ɪ', 's'],
    'makes': ['m', 'eɪ', 'k', 's'],
    'perfect': ['p', 'ɜːr', 'f', 'ɪ', 'k', 't'],
    'pronunciation': ['p', 'r', 'ə', 'n', 'ʌ', 'n', 's', 'i', 'eɪ', 'ʃ', 'ən'],

    // Exercise 3: Pacing & Articulation
    'quick': ['k', 'w', 'ɪ', 'k'],
    'brown': ['b', 'r', 'aʊ', 'n'],
    'fox': ['f', 'ɒ', 'k', 's'],
    'jumps': ['dʒ', 'ʌ', 'm', 'p', 's'],
    'over': ['oʊ', 'v', 'ər'],
    'lazy': ['l', 'eɪ', 'z', 'i'],
    'dog': ['d', 'ɔː', 'ɡ'],

    // Exercise 4: Short Vowels /æ/ vs /ɛ/
    'cat': ['k', 'æ', 't'],
    'sat': ['s', 'æ', 't'],
    'on': ['ɒ', 'n'],
    'red': ['r', 'ɛ', 'd'],
    'bed': ['b', 'ɛ', 'd'],

    // Exercise 5: Postalveolar & Sibilants
    'she': ['ʃ', 'iː'],
    'sells': ['s', 'ɛ', 'l', 'z'],
    'sea': ['s', 'iː'],
    'shells': ['ʃ', 'ɛ', 'l', 'z'],
    'by': ['b', 'aɪ'],
    'sunny': ['s', 'ʌ', 'n', 'i'],
    'seashore': ['s', 'iː', 'ʃ', 'ɔː', 'r'],

    // Common extra words users may practice in custom sentences
    'this': ['ð', 'ɪ', 's'],
    'that': ['ð', 'æ', 't'],
    'these': ['ð', 'iː', 'z'],
    'those': ['ð', 'oʊ', 'z'],
    'think': ['θ', 'ɪ', 'ŋ', 'k'],
    'thought': ['θ', 'ɔː', 't'],
    'thank': ['θ', 'æ', 'ŋ', 'k'],
    'three': ['θ', 'r', 'iː'],
    'with': ['w', 'ɪ', 'ð'],
    'mother': ['m', 'ʌ', 'ð', 'ər'],
    'father': ['f', 'ɑː', 'ð', 'ər'],
    'brother': ['b', 'r', 'ʌ', 'ð', 'ər'],
    'world': ['w', 'ɜːr', 'l', 'd'],
    'word': ['w', 'ɜːr', 'd'],
    'hello': ['h', 'ə', 'l', 'oʊ'],
    'good': ['ɡ', 'ʊ', 'd'],
    'morning': ['m', 'ɔː', 'r', 'n', 'ɪ', 'ŋ'],
    'today': ['t', 'ə', 'd', 'eɪ'],
    'very': ['v', 'ɛ', 'r', 'i'],
    'water': ['w', 'ɔː', 't', 'ər'],
    'English': ['ɪ', 'ŋ', 'ɡ', 'l', 'ɪ', 'ʃ'],
    'english': ['ɪ', 'ŋ', 'ɡ', 'l', 'ɪ', 'ʃ'],
    'speak': ['s', 'p', 'iː', 'k'],
    'clear': ['k', 'l', 'ɪ', 'r'],
    'clearly': ['k', 'l', 'ɪ', 'r', 'l', 'i'],
    'every': ['ɛ', 'v', 'r', 'i'],
    'day': ['d', 'eɪ'],
  };

  static const Map<String, String> _phonemeTips = {
    'θ': 'Place your tongue tip gently between your front teeth and blow air softly with no throat vibration (like in "think" and "through").',
    'ð': 'Put your tongue lightly between your teeth like /θ/, but vibrate your vocal cords (like in "the" and "weather").',
    'ɜːr': 'Keep your tongue curled slightly back without touching the roof of your mouth for a warm /ɜːr/ sound (like "perfect").',
    'æ': 'Drop your jaw wider and keep your tongue low and forward for /æ/ (like "cat" vs. the narrower /ɛ/ in "bed").',
    'ɛ': 'Keep your mouth moderately open and relaxed for short /ɛ/ (like "bed" and "better").',
    'ʃ': 'Round your lips slightly and pull your tongue back behind the ridge for a soft /ʃ/ ("shh", like "she" and "shells").',
    's': 'Keep your tongue tip just behind your upper teeth with unrounded lips for a crisp /s/ hiss (like "sells" and "sea").',
    'z': 'Use the same tongue placement as /s/, but add throat vibration for voiced /z/.',
    'r': 'Pull the tongue back slightly without tapping the roof of your mouth for an English /r/.',
    'dʒ': 'Briefly stop the air behind the upper ridge then release into a voiced /ʒ/ sound (like "jumps").',
  };

  /// Returns an approximate IPA display string for any sentence (used for custom sentences).
  static String estimateIpa(String sentence) {
    final tokens = _tokenize(sentence);
    if (tokens.isEmpty) return '';
    return tokens.map((w) => phonemesForWord(w).join()).join(' ');
  }

  /// Looks up canonical IPA phonemes or applies a rule-based grapheme-to-phoneme fallback.
  static List<String> phonemesForWord(String rawWord) {
    final w = rawWord.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    if (w.isEmpty) return [];
    final known = _ipaDict[w];
    if (known != null) return List<String>.from(known);

    final result = <String>[];
    int i = 0;
    while (i < w.length) {
      final two = i + 1 < w.length ? w.substring(i, i + 2) : '';
      if (two == 'th') {
        result.add('θ');
        i += 2;
      } else if (two == 'sh') {
        result.add('ʃ');
        i += 2;
      } else if (two == 'ch') {
        result.add('tʃ');
        i += 2;
      } else if (two == 'ng') {
        result.add('ŋ');
        i += 2;
      } else if (two == 'ph') {
        result.add('f');
        i += 2;
      } else if (two == 'ck') {
        result.add('k');
        i += 2;
      } else if (two == 'qu') {
        result.add('kw');
        i += 2;
      } else if (two == 'ee' || two == 'ea') {
        result.add('iː');
        i += 2;
      } else if (two == 'oo') {
        result.add('uː');
        i += 2;
      } else if (two == 'er' || two == 'ir' || two == 'ur') {
        result.add('ɜːr');
        i += 2;
      } else if (two == 'or') {
        result.add('ɔːr');
        i += 2;
      } else if (two == 'ai' || two == 'ay') {
        result.add('eɪ');
        i += 2;
      } else if (two == 'ou' || two == 'ow') {
        result.add('aʊ');
        i += 2;
      } else {
        final ch = w[i];
        switch (ch) {
          case 'a':
            result.add('æ');
            break;
          case 'e':
            if (i == w.length - 1 && w.length > 2) {
              // Silent trailing e
            } else {
              result.add('ɛ');
            }
            break;
          case 'i':
            result.add('ɪ');
            break;
          case 'o':
            result.add('ɒ');
            break;
          case 'u':
            result.add('ʌ');
            break;
          case 'c':
            result.add('k');
            break;
          case 'j':
            result.add('dʒ');
            break;
          case 'y':
            result.add(i == 0 ? 'j' : 'i');
            break;
          case 'x':
            result.add('ks');
            break;
          default:
            result.add(ch);
        }
        i += 1;
      }
    }
    return result;
  }

  /// Evaluates spoken transcript against the target sentence.
  static PronunciationFeedback evaluate({
    required String targetSentence,
    required String spokenTranscript,
    double confidence = -1.0, // 0.0..1.0 when provided by Android SpeechRecognizer, -1 if unavailable
    Duration? duration,
    bool isFinal = true,
  }) {
    final targetDisplay = targetSentence
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    final targetClean = targetDisplay.map(_normalize).toList();
    final spokenClean = _tokenize(spokenTranscript);

    if (targetClean.isEmpty) {
      return PronunciationFeedback.empty();
    }

    // Align target words to spoken words using LCS-like dynamic programming
    // so skipped or inserted words don't shift the whole sentence.
    final alignment = _alignWords(targetClean, spokenClean);

    // Optional Android recognizer confidence factor (scaled gently so it helps rather than punishes)
    final hasConfidence = confidence >= 0.0 && confidence <= 1.0;
    final confBoost = hasConfidence ? ((confidence - 0.75) * 20.0).clamp(-10.0, 6.0) : 0.0;

    final evaluatedWords = <WordScore>[];
    final allPhonemeScores = <double>[];
    final problemPhonemes = <String>{};
    final missedWords = <String>[];
    final closeWords = <String>[];
    int matchedCount = 0;

    for (int i = 0; i < targetDisplay.length; i++) {
      final origWord = targetDisplay[i].replaceAll(RegExp(r'[^a-zA-Z0-9\x27]'), '');
      final tClean = targetClean[i];
      final sClean = alignment[i];
      final targetPhonemes = phonemesForWord(origWord);

      final phonemeResults = <PhonemeScore>[];
      double wordScore;

      if (sClean == null || sClean.isEmpty) {
        // Word was not heard / skipped
        missedWords.add(origWord);
        wordScore = 0.0;
        for (int p = 0; p < targetPhonemes.length; p++) {
          final ph = targetPhonemes[p];
          problemPhonemes.add(ph);
          phonemeResults.add(
            PhonemeScore(
              phoneme: ph,
              score: 0.0,
              status: isFinal ? PhonemeStatus.mispronounced : PhonemeStatus.pending,
              startTime: (i * 0.45) + (p * 0.08),
              endTime: (i * 0.45) + ((p + 1) * 0.08),
            ),
          );
          if (isFinal) allPhonemeScores.add(0.0);
        }
      } else if (sClean == tClean || _isPhoneticEquivalent(tClean, sClean)) {
        // Word recognized cleanly!
        matchedCount++;
        final base = (94.0 + confBoost).clamp(80.0, 99.0);
        wordScore = base;
        for (int p = 0; p < targetPhonemes.length; p++) {
          final ph = targetPhonemes[p];
          final pScore = base.clamp(75.0, 100.0);
          phonemeResults.add(
            PhonemeScore(
              phoneme: ph,
              score: pScore,
              status: pScore >= 85 ? PhonemeStatus.correct : PhonemeStatus.acceptable,
              startTime: (i * 0.45) + (p * 0.08),
              endTime: (i * 0.45) + ((p + 1) * 0.08),
            ),
          );
          allPhonemeScores.add(pScore);
        }
      } else {
        // Partial match / substitution: compute phoneme-level similarity
        final sim = _similarity(tClean, sClean);
        if (sim >= 0.45) {
          matchedCount++;
          closeWords.add('"$origWord" (heard "$sClean")');
        } else {
          missedWords.add('$origWord (heard "$sClean")');
        }
        final spokenPhonemes = phonemesForWord(sClean);
        double wSum = 0.0;
        for (int p = 0; p < targetPhonemes.length; p++) {
          final ph = targetPhonemes[p];
          final inSpoken = spokenPhonemes.contains(ph);
          final rawScore = inSpoken
              ? (78.0 + sim * 18.0 + confBoost * 0.5)
              : (28.0 + sim * 45.0 + confBoost * 0.3);
          final pScore = rawScore.clamp(15.0, 96.0);
          final status = pScore >= 85
              ? PhonemeStatus.correct
              : (pScore >= 65 ? PhonemeStatus.acceptable : PhonemeStatus.mispronounced);
          if (status != PhonemeStatus.correct) {
            problemPhonemes.add(ph);
          }
          wSum += pScore;
          phonemeResults.add(
            PhonemeScore(
              phoneme: ph,
              score: pScore,
              status: status,
              startTime: (i * 0.45) + (p * 0.08),
              endTime: (i * 0.45) + ((p + 1) * 0.08),
            ),
          );
          allPhonemeScores.add(pScore);
        }
        wordScore = phonemeResults.isEmpty ? (sim * 100.0) : (wSum / phonemeResults.length);
      }

      evaluatedWords.add(
        WordScore(
          word: origWord,
          score: wordScore,
          phonemes: phonemeResults,
        ),
      );
    }

    final accuracy = allPhonemeScores.isEmpty
        ? 0.0
        : (allPhonemeScores.reduce((a, b) => a + b) / allPhonemeScores.length).clamp(0.0, 100.0);

    final completeness = ((matchedCount / math.max(1, targetDisplay.length)) * 100.0).clamp(0.0, 100.0);

    // Real fluency estimate based on speaking rate (ideal ~1.6 to 3.4 words/sec)
    double fluency = accuracy * 0.92;
    if (duration != null && spokenClean.isNotEmpty) {
      final secs = math.max(0.5, duration.inMilliseconds / 1000.0);
      final wps = spokenClean.length / secs;
      double paceFactor;
      if (wps >= 1.5 && wps <= 3.5) {
        paceFactor = 1.0;
      } else if (wps < 1.5) {
        paceFactor = (0.72 + (wps / 1.5) * 0.28).clamp(0.55, 1.0);
      } else {
        paceFactor = (1.0 - ((wps - 3.5) * 0.12)).clamp(0.65, 1.0);
      }
      fluency = ((completeness * 0.5 + accuracy * 0.5) * paceFactor).clamp(0.0, 100.0);
    } else if (spokenClean.isEmpty) {
      fluency = 0.0;
    }

    // Prosody blends rhythm smoothness, accuracy, and completeness
    final prosody = spokenClean.isEmpty
        ? 0.0
        : ((fluency * 0.5 + accuracy * 0.35 + completeness * 0.15)).clamp(0.0, 100.0);

    final overall = spokenClean.isEmpty
        ? 0.0
        : (accuracy * 0.40 + fluency * 0.25 + prosody * 0.25 + completeness * 0.10).clamp(0.0, 100.0);

    final tips = _buildTips(
      overall: overall,
      missedWords: missedWords,
      closeWords: closeWords,
      problemPhonemes: problemPhonemes,
      duration: duration,
      spokenCount: spokenClean.length,
    );

    return PronunciationFeedback(
      overallScore: overall,
      accuracy: accuracy,
      fluency: fluency,
      prosody: prosody,
      completeness: completeness,
      words: evaluatedWords,
      tips: tips,
      isFinal: isFinal,
    );
  }

  static List<String> _buildTips({
    required double overall,
    required List<String> missedWords,
    required List<String> closeWords,
    required Set<String> problemPhonemes,
    required Duration? duration,
    required int spokenCount,
  }) {
    final tips = <String>[];

    if (overall >= 92 && missedWords.isEmpty && closeWords.isEmpty) {
      tips.add('Excellent clarity and pacing! Every word matched cleanly.');
      tips.add('Try practicing again with a different accent in the top menu to challenge your ear.');
      return tips;
    }

    if (closeWords.isNotEmpty) {
      final sample = closeWords.take(2).join(', ');
      tips.add('Close match on $sample. Slow down slightly on the highlighted sound chips.');
    }

    if (missedWords.isNotEmpty) {
      final sample = missedWords.take(2).join(', ');
      tips.add('Missed or unclear: $sample. Tap "Hear Native Pronunciation" and try speaking clearly.');
    }

    for (final ph in problemPhonemes) {
      final guide = _phonemeTips[ph];
      if (guide != null && tips.length < 3) {
        tips.add('Sound /$ph/: $guide');
      }
    }

    if (duration != null && spokenCount >= 3) {
      final wps = spokenCount / math.max(0.5, duration.inMilliseconds / 1000.0);
      if (wps > 3.6 && tips.length < 4) {
        tips.add('Pacing tip: You spoke fairly fast (${wps.toStringAsFixed(1)} words/s). Slightly slower phrasing boosts clarity.');
      } else if (wps < 1.3 && tips.length < 4) {
        tips.add('Flow tip: Try linking the words together more smoothly in a single breath.');
      }
    }

    if (tips.isEmpty) {
      tips.add('Tap any sound chip above to inspect exact tongue & lip placement.');
    }

    return tips;
  }

  static List<String> _tokenize(String text) {
    return text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s\x27]'), ' ')
        .split(RegExp(r'\s+'))
        .map((w) => w.replaceAll(RegExp(r'^\x27+|\x27+$'), ''))
        .where((w) => w.isNotEmpty)
        .toList();
  }

  static String _normalize(String word) {
    return word.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\x27]'), '');
  }

  static bool _isPhoneticEquivalent(String a, String b) {
    const pairs = <String, Set<String>>{
      'to': {'too', 'two', '2'},
      'too': {'to', 'two', '2'},
      'two': {'to', 'too', '2'},
      'for': {'four', '4'},
      'four': {'for', '4'},
      'sea': {'see', 'c'},
      'see': {'sea', 'c'},
      'by': {'buy', 'bye'},
      'red': {'read'},
      'their': {'there', 'theyre'},
      'there': {'their', 'theyre'},
      'through': {'threw', 'thru'},
      'weather': {'whether'},
      'whether': {'weather'},
      'no': {'know'},
      'be': {'bee'},
    };
    return pairs[a]?.contains(b) ?? false;
  }

  /// Needleman-Wunsch-style word alignment returning spoken word matched to each target index.
  static List<String?> _alignWords(List<String> target, List<String> spoken) {
    final m = target.length;
    final n = spoken.length;
    final aligned = List<String?>.filled(m, null);
    if (n == 0) return aligned;

    final dp = List.generate(m + 1, (_) => List<double>.filled(n + 1, 0.0));
    final back = List.generate(m + 1, (_) => List<int>.filled(n + 1, 0));
    // back: 1 = diag (match/sub), 2 = up (skip target), 3 = left (extra spoken)
    const gap = -0.35;

    for (int i = 1; i <= m; i++) {
      dp[i][0] = i * gap;
      back[i][0] = 2;
    }
    for (int j = 1; j <= n; j++) {
      dp[0][j] = j * gap;
      back[0][j] = 3;
    }

    for (int i = 1; i <= m; i++) {
      for (int j = 1; j <= n; j++) {
        final t = target[i - 1];
        final s = spoken[j - 1];
        final sim = (t == s || _isPhoneticEquivalent(t, s)) ? 1.0 : _similarity(t, s);
        final matchScore = sim >= 0.45 ? (sim * 1.4 - 0.1) : -0.45;

        final diag = dp[i - 1][j - 1] + matchScore;
        final up = dp[i - 1][j] + gap;
        final left = dp[i][j - 1] + gap;

        if (diag >= up && diag >= left) {
          dp[i][j] = diag;
          back[i][j] = 1;
        } else if (up >= left) {
          dp[i][j] = up;
          back[i][j] = 2;
        } else {
          dp[i][j] = left;
          back[i][j] = 3;
        }
      }
    }

    int i = m;
    int j = n;
    while (i > 0 || j > 0) {
      final dir = back[i][j];
      if (dir == 1 && i > 0 && j > 0) {
        aligned[i - 1] = spoken[j - 1];
        i--;
        j--;
      } else if (dir == 2 && i > 0) {
        i--;
      } else {
        j--;
      }
    }

    return aligned;
  }

  static double _similarity(String a, String b) {
    if (a == b) return 1.0;
    if (a.isEmpty || b.isEmpty) return 0.0;
    final dist = _levenshtein(a, b);
    final maxLen = math.max(a.length, b.length);
    return (1.0 - (dist / maxLen)).clamp(0.0, 1.0);
  }

  static int _levenshtein(String a, String b) {
    final m = a.length;
    final n = b.length;
    final prev = List<int>.generate(n + 1, (j) => j);
    final curr = List<int>.filled(n + 1, 0);
    for (int i = 1; i <= m; i++) {
      curr[0] = i;
      for (int j = 1; j <= n; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        curr[j] = math.min(
          math.min(curr[j - 1] + 1, prev[j] + 1),
          prev[j - 1] + cost,
        );
      }
      for (int j = 0; j <= n; j++) {
        prev[j] = curr[j];
      }
    }
    return prev[n];
  }
}
