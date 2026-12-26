import 'dart:math' as math;
import '../models/phoneme_feedback.dart';

/// On-device pronunciation coach that aligns recognized speech against a
/// target sentence after the user finishes speaking, giving concrete
/// word-by-word critique instead of vague percentage scores.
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

    // Common extra words for custom sentences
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
    'english': ['ɪ', 'ŋ', 'ɡ', 'l', 'ɪ', 'ʃ'],
    'speak': ['s', 'p', 'iː', 'k'],
    'clear': ['k', 'l', 'ɪ', 'r'],
    'clearly': ['k', 'l', 'ɪ', 'r', 'l', 'i'],
    'every': ['ɛ', 'v', 'r', 'i'],
    'day': ['d', 'eɪ'],
  };

  /// Plain-English stress & pronunciation guides (CAPS = stressed syllable).
  static const Map<String, String> _syllableGuides = {
    'the': 'thuh',
    'weather': 'WEH-ther',
    'is': 'iz',
    'better': 'BET-er',
    'through': 'THROO',
    'storm': 'STORM',
    'practice': 'PRAK-tis',
    'makes': 'MAYKS',
    'perfect': 'PUR-fikt',
    'pronunciation': 'pruh-NUN-see-AY-shun',
    'quick': 'KWIK',
    'brown': 'BROWN',
    'fox': 'FOKS',
    'jumps': 'JUMPS',
    'over': 'OH-ver',
    'lazy': 'LAY-zee',
    'dog': 'DAWG',
    'cat': 'KAT',
    'sat': 'SAT',
    'on': 'ON',
    'red': 'RED',
    'bed': 'BED',
    'she': 'SHEE',
    'sells': 'SELZ',
    'sea': 'SEE',
    'shells': 'SHELZ',
    'by': 'BYE',
    'sunny': 'SUN-ee',
    'seashore': 'SEE-shor',
    'think': 'THINGK',
    'thought': 'THAWT',
    'three': 'THREE',
    'this': 'THIS',
    'that': 'THAT',
    'mother': 'MUTH-er',
    'father': 'FAH-ther',
    'brother': 'BRUTH-er',
    'world': 'WURLD',
    'water': 'WAW-ter',
    'english': 'ING-glish',
    'morning': 'MOR-ning',
    'today': 'tuh-DAY',
    'very': 'VEH-ree',
    'hello': 'heh-LOH',
    'clearly': 'KLEER-lee',
  };

  static const Map<String, String> _phonemeTips = {
    'θ': 'Rest your tongue tip lightly between your front teeth and blow air softly — no throat vibration.',
    'ð': 'Put your tongue lightly between your teeth like "th", and buzz your vocal cords instead of saying /d/ or /z/.',
    'ɜːr': 'Curl your tongue slightly back without touching the roof of your mouth for the "ur/er" sound.',
    'æ': 'Drop your jaw wider and keep your tongue low and forward (open "a" as in "cat", not "e").',
    'ɛ': 'Keep your mouth moderately open and relaxed (short "e" as in "bed").',
    'ʃ': 'Round your lips slightly and pull your tongue back for a soft "shh" sound.',
    's': 'Keep your lips flat and tongue tip just behind your upper teeth for a sharp, crisp "s".',
    'z': 'Use the same position as "s", but vibrate your vocal cords so it buzzes.',
    'r': 'Pull your tongue slightly back without tapping the roof of your mouth.',
    'dʒ': 'Tap briefly behind the upper ridge and release smoothly into a voiced "j" sound.',
    'v': 'Gently touch your upper teeth to your lower lip and buzz (don\'t round both lips like "w").',
    'w': 'Round both lips forward smoothly without letting your teeth touch your lip.',
    'uː': 'Round your lips tightly into a small circle and hold the "oo" sound clearly.',
    'iː': 'Stretch your lips slightly into a smile and hold a clean long "ee" sound.',
    'ɪ': 'Relax your jaw and keep the "i" short and quick (like "sit", not "seat").',
    'ɔː': 'Open your mouth vertically with rounded lips for a full "aw/or" vowel.',
    'eɪ': 'Glide smoothly from "eh" up to "ee" (like "make" and "say").',
  };

  /// Priority order so the "focus sound" shown to the user is the most helpful one.
  static const List<String> _priorityPhonemes = [
    'θ', 'ð', 'ɜːr', 'ʃ', 'dʒ', 'æ', 'ɛ', 'v', 'w', 'r', 's', 'z', 'uː', 'iː', 'ɪ', 'ɔː', 'eɪ',
  ];

  /// Returns an approximate IPA display string for any sentence.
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

  /// Evaluates spoken transcript against the target sentence and returns
  /// clear word-by-word critique (no vague percentage grading).
  static PronunciationFeedback evaluate({
    required String targetSentence,
    required String spokenTranscript,
    double confidence = -1.0,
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

    final alignment = _alignWords(targetClean, spokenClean);
    final usedSpokenIndices = alignment.usedSpokenIndices;
    final extraWords = <String>[];
    for (int j = 0; j < spokenClean.length; j++) {
      if (!usedSpokenIndices.contains(j)) {
        extraWords.add(spokenClean[j]);
      }
    }

    final hasConfidence = confidence >= 0.0 && confidence <= 1.0;
    final confBoost = hasConfidence ? ((confidence - 0.75) * 20.0).clamp(-10.0, 6.0) : 0.0;

    final evaluatedWords = <WordScore>[];
    final allPhonemeScores = <double>[];
    int clearCount = 0;
    int needsWorkCount = 0;
    int skippedCount = 0;
    int strongCloseCount = 0;
    double similaritySum = 0.0;

    for (int i = 0; i < targetDisplay.length; i++) {
      final origWord = targetDisplay[i].replaceAll(RegExp(r'[^a-zA-Z0-9\x27]'), '');
      final tClean = targetClean[i];
      final sClean = alignment.matchedWords[i];
      final targetPhonemes = phonemesForWord(origWord);
      final guide = _syllableGuides[tClean];

      final phonemeResults = <PhonemeScore>[];
      double wordScore;
      WordVerdict verdict;
      String? critique;
      String? focusPhoneme;

      if (sClean == null || sClean.isEmpty) {
        // Word was skipped / not heard at all
        skippedCount++;
        verdict = WordVerdict.skipped;
        wordScore = 0.0;
        focusPhoneme = _pickFocusPhoneme(targetPhonemes, targetPhonemes);
        for (int p = 0; p < targetPhonemes.length; p++) {
          final ph = targetPhonemes[p];
          phonemeResults.add(
            PhonemeScore(
              phoneme: ph,
              score: 0.0,
              status: PhonemeStatus.mispronounced,
              startTime: (i * 0.45) + (p * 0.08),
              endTime: (i * 0.45) + ((p + 1) * 0.08),
            ),
          );
          allPhonemeScores.add(0.0);
        }
        critique = _buildSkippedCritique(origWord, focusPhoneme, guide);
      } else if (sClean == tClean || _isPhoneticEquivalent(tClean, sClean)) {
        // Word pronounced cleanly
        clearCount++;
        similaritySum += 1.0;
        verdict = WordVerdict.clear;
        wordScore = (94.0 + confBoost).clamp(85.0, 99.0);
        for (int p = 0; p < targetPhonemes.length; p++) {
          phonemeResults.add(
            PhonemeScore(
              phoneme: targetPhonemes[p],
              score: wordScore,
              status: PhonemeStatus.correct,
              startTime: (i * 0.45) + (p * 0.08),
              endTime: (i * 0.45) + ((p + 1) * 0.08),
            ),
          );
          allPhonemeScores.add(wordScore);
        }
      } else {
        // Word heard differently — build exact sound-level critique!
        needsWorkCount++;
        verdict = WordVerdict.needsWork;
        final sim = _similarity(tClean, sClean);
        similaritySum += sim;
        if (sim >= 0.45) strongCloseCount++;
        final spokenPhonemes = phonemesForWord(sClean);
        final mismatched = <String>[];
        double wSum = 0.0;

        for (int p = 0; p < targetPhonemes.length; p++) {
          final ph = targetPhonemes[p];
          final inSpoken = spokenPhonemes.contains(ph);
          final pScore = (inSpoken
                  ? (78.0 + sim * 18.0 + confBoost * 0.5)
                  : (25.0 + sim * 40.0 + confBoost * 0.3))
              .clamp(15.0, 95.0);
          final status = pScore >= 85
              ? PhonemeStatus.correct
              : (pScore >= 65 ? PhonemeStatus.acceptable : PhonemeStatus.mispronounced);
          if (status != PhonemeStatus.correct) {
            mismatched.add(ph);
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
        focusPhoneme = _pickFocusPhoneme(mismatched, targetPhonemes);
        critique = _buildSubstitutionCritique(
          expectedWord: origWord,
          heardWord: sClean,
          focusPhoneme: focusPhoneme,
          syllableGuide: guide,
        );
      }

      evaluatedWords.add(
        WordScore(
          word: origWord,
          score: wordScore,
          phonemes: phonemeResults,
          verdict: verdict,
          heardWord: verdict == WordVerdict.needsWork ? sClean : null,
          critique: critique,
          focusPhoneme: focusPhoneme,
          syllableGuide: guide,
        ),
      );
    }

    final total = targetDisplay.length;
    final avgSimilarity = similaritySum / math.max(1, total);
    final matchRatio = (clearCount + strongCloseCount) / math.max(1, total);

    // Detect gibberish / unrelated speech / mumbling instead of fake word critiques.
    final isGibberish = spokenClean.isEmpty ||
        (clearCount == 0 && strongCloseCount == 0) ||
        (total >= 3 && matchRatio < 0.34) ||
        (total >= 3 && avgSimilarity < 0.32) ||
        (extraWords.length > total && clearCount < total * 0.5) ||
        (total >= 3 && spokenClean.length < 2 && clearCount == 0);

    if (isGibberish) {
      return PronunciationFeedback(
        overallScore: 0.0,
        accuracy: 0.0,
        fluency: 0.0,
        prosody: 0.0,
        completeness: 0.0,
        words: evaluatedWords,
        tips: const [
          'Read the exact sentence shown above at a steady pace.',
          'Tap "Hear Native Pronunciation" if you want to listen first.',
        ],
        isFinal: isFinal,
        gradeLabel: 'Speak clearly and what is written',
        gradeSummary:
            'What we heard didn\'t match the sentence on screen. Try again and read it word for word.',
        paceNote: '',
        clearWordCount: 0,
        totalWordCount: total,
        extraWords: extraWords,
        isGibberish: true,
        spokenTranscript: spokenTranscript.trim(),
      );
    }

    final accuracy = allPhonemeScores.isEmpty
        ? 0.0
        : (allPhonemeScores.reduce((a, b) => a + b) / allPhonemeScores.length).clamp(0.0, 100.0);
    final completeness = ((clearCount + needsWorkCount) / math.max(1, total) * 100.0).clamp(0.0, 100.0);

    // Clear human-readable pace critique
    String paceNote = 'Natural pace';
    double paceFactor = 1.0;
    if (duration != null && spokenClean.length >= 2) {
      final secs = math.max(0.6, duration.inMilliseconds / 1000.0);
      final wps = spokenClean.length / secs;
      if (wps > 3.8) {
        paceNote = 'Too fast (${wps.toStringAsFixed(1)} words/s) — slow down slightly so endings stay crisp.';
        paceFactor = 0.85;
      } else if (wps < 1.3) {
        paceNote = 'Slow pace (${wps.toStringAsFixed(1)} words/s) — try connecting words more smoothly.';
        paceFactor = 0.88;
      } else {
        paceNote = 'Good, natural pace (${wps.toStringAsFixed(1)} words/s).';
      }
    }

    final fluency = (completeness * 0.5 + accuracy * 0.5) * paceFactor;
    final prosody = (fluency * 0.5 + accuracy * 0.35 + completeness * 0.15).clamp(0.0, 100.0);
    final overall = (accuracy * 0.40 + fluency * 0.25 + prosody * 0.25 + completeness * 0.10).clamp(0.0, 100.0);

    // Honest, plain-English verdict label + summary
    String gradeLabel;
    String gradeSummary;
    final toFixNames = evaluatedWords
        .where((w) => w.verdict != WordVerdict.clear)
        .map((w) => '"${w.word}"')
        .toList();

    if (clearCount == total && extraWords.isEmpty) {
      gradeLabel = 'Excellent';
      gradeSummary = 'Every single word ($clearCount of $total) came through clearly.';
    } else if (clearCount == total) {
      gradeLabel = 'Great';
      gradeSummary = 'All $total target words were clear — just cut out extra words.';
    } else if (needsWorkCount + skippedCount <= 1 && clearCount >= 1) {
      gradeLabel = 'Almost There';
      gradeSummary = '$clearCount of $total words clear — polish ${toFixNames.first}.';
    } else if (clearCount >= total * 0.6) {
      gradeLabel = 'Good Effort';
      final preview = toFixNames.take(3).join(', ');
      gradeSummary = '$clearCount of $total words clear — focus on $preview.';
    } else if (clearCount >= 1) {
      gradeLabel = 'Needs Practice';
      final preview = toFixNames.take(3).join(', ');
      gradeSummary = '$clearCount of $total words clear — slow down and retry $preview.';
    } else {
      gradeLabel = 'Try Again';
      gradeSummary = 'None of the words matched clearly. Listen first, then speak a bit closer.';
    }

    final tips = <String>[];
    if (toFixNames.isEmpty && extraWords.isEmpty) {
      tips.add('Try the next sentence or switch to another accent in the top menu.');
    } else {
      if (skippedCount > 0) {
        tips.add('Say the skipped words out loud without trailing off at the end of the sentence.');
      }
      if (needsWorkCount > 0) {
        tips.add('Tap "Hear word" on each card below, then repeat that word slowly before retrying the full sentence.');
      }
      if (extraWords.isNotEmpty) {
        tips.add('Extra words heard: ${extraWords.take(3).map((e) => '"$e"').join(', ')}.');
      }
    }

    return PronunciationFeedback(
      overallScore: overall,
      accuracy: accuracy,
      fluency: fluency,
      prosody: prosody,
      completeness: completeness,
      words: evaluatedWords,
      tips: tips,
      isFinal: isFinal,
      gradeLabel: gradeLabel,
      gradeSummary: gradeSummary,
      paceNote: paceNote,
      clearWordCount: clearCount,
      totalWordCount: total,
      extraWords: extraWords,
      isGibberish: false,
      spokenTranscript: spokenTranscript.trim(),
    );
  }

  static String? _pickFocusPhoneme(List<String> mismatched, List<String> allTarget) {
    final pool = mismatched.isNotEmpty ? mismatched : allTarget;
    for (final p in _priorityPhonemes) {
      if (pool.contains(p)) return p;
    }
    return pool.isNotEmpty ? pool.first : null;
  }

  static String _buildSkippedCritique(String word, String? focusPhoneme, String? guide) {
    final guidePart = guide != null ? ' Say it as "$guide".' : '';
    final soundTip = focusPhoneme != null ? _phonemeTips[focusPhoneme] : null;
    if (soundTip != null) {
      return 'We didn\'t hear "$word".$guidePart For /$focusPhoneme/: $soundTip';
    }
    return 'We didn\'t hear "$word".$guidePart Pause slightly and say it clearly without dropping it.';
  }

  static String _buildSubstitutionCritique({
    required String expectedWord,
    required String heardWord,
    required String? focusPhoneme,
    required String? syllableGuide,
  }) {
    final exp = expectedWord.toLowerCase();
    final hrd = heardWord.toLowerCase();
    final guidePart = syllableGuide != null ? ' Say it as "$syllableGuide".' : '';

    // Targeted coaching for common English minimal-pair / pronunciation mistakes
    if ((exp == 'through' || exp == 'three' || exp == 'think' || exp == 'thought') &&
        (hrd.startsWith('t') || hrd.startsWith('f') || hrd.startsWith('s')) &&
        !hrd.startsWith('th')) {
      return 'Sounded like "$heardWord" instead of "$expectedWord".$guidePart Don\'t block the air with /${hrd[0]}/ — put your tongue tip gently between your front teeth and let air flow softly for "th" (/θ/).';
    }
    if ((exp == 'the' || exp == 'this' || exp == 'that' || exp == 'weather' || exp == 'mother' || exp == 'father' || exp == 'brother') &&
        (hrd.contains('d') || hrd.contains('z') || hrd.startsWith('w'))) {
      return 'Sounded like "$heardWord" instead of "$expectedWord".$guidePart Rest your tongue lightly between your teeth and hum your vocal cords for the voiced "th" (/ð/).';
    }
    if (exp == 'cat' && (hrd == 'cut' || hrd == 'cot' || hrd == 'ket')) {
      return 'Sounded like "$heardWord".$guidePart Open your jaw wider for the flat /æ/ vowel in "cat".';
    }
    if (exp == 'sat' && (hrd == 'set' || hrd == 'sad' || hrd == 'sit')) {
      return 'Sounded like "$heardWord".$guidePart Watch the vowel /æ/ and finish with a crisp, unvoiced /t/ (not /d/).';
    }
    if ((exp == 'bed' || exp == 'red') && (hrd == 'bad' || hrd == 'rad' || hrd == 'bet')) {
      return 'Sounded like "$heardWord".$guidePart Keep your jaw slightly narrower for short /ɛ/, and voice the final /d/.';
    }
    if ((exp == 'she' || exp == 'shells' || exp == 'seashore') &&
        (hrd == 'see' || hrd == 'sells' || hrd.startsWith('s'))) {
      return 'Sounded like "$heardWord".$guidePart Round your lips slightly forward so "sh" (/ʃ/) doesn\'t turn into a flat "s".';
    }
    if ((exp == 'sea' || exp == 'sells') && (hrd.startsWith('sh') || hrd == 'she' || hrd == 'shells')) {
      return 'Sounded like "$heardWord".$guidePart Keep your lips unrounded and tongue tip just behind your upper teeth for crisp /s/.';
    }
    if (exp == 'pronunciation') {
      return 'Sounded like "$heardWord".$guidePart Notice it\'s "nun" (NOT "noun") — break it into: $syllableGuide.';
    }

    // Generic sound-specific critique for any other word or custom sentence
    final soundTip = focusPhoneme != null ? _phonemeTips[focusPhoneme] : null;
    if (soundTip != null) {
      return 'Heard "$heardWord" instead of "$expectedWord".$guidePart Focus on /$focusPhoneme/: $soundTip';
    }
    return 'Heard "$heardWord" instead of "$expectedWord".$guidePart Slow down and enunciate each syllable clearly.';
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

  static _AlignmentResult _alignWords(List<String> target, List<String> spoken) {
    final m = target.length;
    final n = spoken.length;
    final aligned = List<String?>.filled(m, null);
    final usedSpoken = <int>{};
    if (n == 0) return _AlignmentResult(aligned, usedSpoken);

    final dp = List.generate(m + 1, (_) => List<double>.filled(n + 1, 0.0));
    final back = List.generate(m + 1, (_) => List<int>.filled(n + 1, 0));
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
        // Pair words when they share meaningful similarity (e.g. "through"/"tree");
        // otherwise prefer skip + extra (-0.70) so filler words like "uh" don't mask a skipped word.
        final matchScore = sim >= 0.25 ? (sim * 1.4 - 0.1) : -0.85;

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
        usedSpoken.add(j - 1);
        i--;
        j--;
      } else if (dir == 2 && i > 0) {
        i--;
      } else {
        j--;
      }
    }

    return _AlignmentResult(aligned, usedSpoken);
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

class _AlignmentResult {
  final List<String?> matchedWords;
  final Set<int> usedSpokenIndices;

  _AlignmentResult(this.matchedWords, this.usedSpokenIndices);
}
