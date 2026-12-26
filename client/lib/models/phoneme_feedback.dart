enum PhonemeStatus {
  correct,
  acceptable,
  mispronounced,
  pending;

  static PhonemeStatus fromString(String status) {
    switch (status.toLowerCase()) {
      case 'correct':
        return PhonemeStatus.correct;
      case 'acceptable':
        return PhonemeStatus.acceptable;
      case 'mispronounced':
        return PhonemeStatus.mispronounced;
      default:
        return PhonemeStatus.pending;
    }
  }
}

enum WordVerdict {
  clear,
  needsWork,
  skipped,
}

class PhonemeScore {
  final String phoneme;
  final double score;
  final PhonemeStatus status;
  final double startTime;
  final double endTime;

  PhonemeScore({
    required this.phoneme,
    required this.score,
    required this.status,
    required this.startTime,
    required this.endTime,
  });

  factory PhonemeScore.fromJson(Map<String, dynamic> json) {
    return PhonemeScore(
      phoneme: json['phoneme'] as String? ?? '',
      score: (json['score'] as num?)?.toDouble() ?? 0.0,
      status: PhonemeStatus.fromString(json['status'] as String? ?? 'pending'),
      startTime: (json['start_time'] as num?)?.toDouble() ?? 0.0,
      endTime: (json['end_time'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class WordScore {
  final String word;
  final double score;
  final List<PhonemeScore> phonemes;
  final WordVerdict verdict;
  final String? heardWord;
  final String? critique;
  final String? focusPhoneme;
  final String? syllableGuide;

  WordScore({
    required this.word,
    required this.score,
    required this.phonemes,
    this.verdict = WordVerdict.clear,
    this.heardWord,
    this.critique,
    this.focusPhoneme,
    this.syllableGuide,
  });

  factory WordScore.fromJson(Map<String, dynamic> json) {
    final score = (json['score'] as num?)?.toDouble() ?? 0.0;
    return WordScore(
      word: json['word'] as String? ?? '',
      score: score,
      phonemes: (json['phonemes'] as List<dynamic>?)
              ?.map((e) => PhonemeScore.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      verdict: score >= 80
          ? WordVerdict.clear
          : (score <= 0 ? WordVerdict.skipped : WordVerdict.needsWork),
    );
  }
}

class PronunciationFeedback {
  final double overallScore;
  final double accuracy;
  final double fluency;
  final double prosody;
  final double completeness;
  final List<WordScore> words;
  final List<String> tips;
  final bool isFinal;
  final String gradeLabel;
  final String gradeSummary;
  final String paceNote;
  final int clearWordCount;
  final int totalWordCount;
  final List<String> extraWords;
  final bool isGibberish;
  final String spokenTranscript;

  PronunciationFeedback({
    required this.overallScore,
    required this.accuracy,
    required this.fluency,
    required this.prosody,
    required this.completeness,
    required this.words,
    required this.tips,
    this.isFinal = false,
    this.gradeLabel = '',
    this.gradeSummary = '',
    this.paceNote = '',
    this.clearWordCount = 0,
    this.totalWordCount = 0,
    this.extraWords = const [],
    this.isGibberish = false,
    this.spokenTranscript = '',
  });

  List<WordScore> get wordsToFix =>
      words.where((w) => w.verdict != WordVerdict.clear).toList();

  List<WordScore> get clearWords =>
      words.where((w) => w.verdict == WordVerdict.clear).toList();

  factory PronunciationFeedback.empty() {
    return PronunciationFeedback(
      overallScore: 0.0,
      accuracy: 0.0,
      fluency: 0.0,
      prosody: 0.0,
      completeness: 0.0,
      words: [],
      tips: [],
      isFinal: false,
    );
  }

  factory PronunciationFeedback.fromJson(Map<String, dynamic> json, {bool isFinal = false}) {
    final words = (json['words'] as List<dynamic>?)
            ?.map((e) => WordScore.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];
    final clearCount = words.where((w) => w.verdict == WordVerdict.clear).length;
    return PronunciationFeedback(
      overallScore: (json['overall_score'] as num?)?.toDouble() ?? 0.0,
      accuracy: (json['accuracy'] as num?)?.toDouble() ??
          (json['accuracy_score'] as num?)?.toDouble() ??
          0.0,
      fluency: (json['fluency'] as num?)?.toDouble() ??
          (json['fluency_score'] as num?)?.toDouble() ??
          0.0,
      prosody: (json['prosody'] as num?)?.toDouble() ??
          (json['prosody_score'] as num?)?.toDouble() ??
          0.0,
      completeness: (json['completeness'] as num?)?.toDouble() ??
          (json['completeness_score'] as num?)?.toDouble() ??
          0.0,
      words: words,
      tips: (json['tips'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      isFinal: isFinal,
      clearWordCount: clearCount,
      totalWordCount: words.length,
    );
  }
}
