/// Pure Dart — no Flutter imports, so `tool/build_manifests.dart` can run it.
library;

import 'dart:convert';

import '../../shell/progression/generator.dart';
import '../../shell/progression/ladder.dart';
import '../../shell/registry/puzzle_data.dart';
import '../../shell/util/prng.dart';

const String alphabet = 'abcdefghijklmnopqrstuvwxyz';

class CryptogramText {
  final String id;
  final String text;
  final TierId tier;

  /// 'original' or 'public_domain' (§13).
  final String source;
  final String? attribution;

  const CryptogramText({
    required this.id,
    required this.text,
    required this.tier,
    required this.source,
    this.attribution,
  });

  factory CryptogramText.fromJson(Map<String, dynamic> json) => CryptogramText(
        id: json['id'] as String,
        text: json['text'] as String,
        tier: json['tier'] as String,
        source: json['source'] as String,
        attribution: json['attribution'] as String?,
      );
}

class CryptogramCorpus {
  final Map<TierId, List<CryptogramText>> byTier;

  const CryptogramCorpus(this.byTier);

  factory CryptogramCorpus.parse(String raw) {
    final list = (jsonDecode(raw) as List)
        .map((e) => CryptogramText.fromJson(e as Map<String, dynamic>))
        .toList();
    // Sorted by id so the pool order — and therefore puzzle identity — is
    // stable no matter how the file was written.
    list.sort((a, b) => a.id.compareTo(b.id));

    final byTier = <TierId, List<CryptogramText>>{};
    for (final t in list) {
      (byTier[t.tier] ??= []).add(t);
    }
    return CryptogramCorpus(byTier);
  }

  int countFor(TierId tier) => byTier[tier]?.length ?? 0;
}

class CryptogramPuzzle extends PuzzleData {
  final CryptogramText source;

  /// plaintext letter -> ciphertext letter.
  final Map<String, String> cipher;

  /// Ciphertext letters handed to the player for free (§4: the clue count is
  /// part of what makes a tier).
  final List<String> revealed;

  const CryptogramPuzzle({
    required this.source,
    required this.cipher,
    required this.revealed,
  });

  String get cipherText {
    final buffer = StringBuffer();
    for (final ch in source.text.toLowerCase().split('')) {
      buffer.write(cipher[ch] ?? ch);
    }
    return buffer.toString();
  }
}

class CryptogramState {
  final String cipherText;
  final String plainText;

  /// ciphertext letter -> the player's guess at its plaintext letter.
  final Map<String, String> guesses;

  /// Ciphertext letters that were given, and cannot be changed.
  final Set<String> revealed;

  String? selected;

  CryptogramState({
    required this.cipherText,
    required this.plainText,
    required this.guesses,
    required this.revealed,
    this.selected,
  });

  factory CryptogramState.fresh(CryptogramPuzzle p) {
    final plain = p.source.text.toLowerCase();
    final cipherText = p.cipherText;
    final guesses = <String, String>{};
    for (final letter in p.revealed) {
      final index = cipherText.indexOf(letter);
      if (index >= 0) guesses[letter] = plain[index];
    }
    return CryptogramState(
      cipherText: cipherText,
      plainText: plain,
      guesses: guesses,
      revealed: p.revealed.toSet(),
    );
  }

  /// Distinct ciphertext letters in play, in order of first appearance.
  List<String> get cipherLetters {
    final seen = <String>[];
    for (final ch in cipherText.split('')) {
      if (alphabet.contains(ch) && !seen.contains(ch)) seen.add(ch);
    }
    return seen;
  }

  int occurrencesOf(String cipherLetter) =>
      cipherText.split('').where((c) => c == cipherLetter).length;

  /// What the player currently reads, with unguessed letters left blank.
  String get working {
    final buffer = StringBuffer();
    for (final ch in cipherText.split('')) {
      if (!alphabet.contains(ch)) {
        buffer.write(ch);
      } else {
        buffer.write(guesses[ch] ?? ' ');
      }
    }
    return buffer.toString();
  }

  bool get isSolved => working == plainText;

  /// Plaintext letters already used, so the keyboard can show them as spent.
  Set<String> get usedPlainLetters => guesses.values.toSet();
}

class CryptogramGenerator extends PuzzleGenerator {
  /// Bump on ANY change to generation or encoding, then rebuild the manifest.
  static const int version = 1;

  static const List<Tier> tierList = [
    Tier(id: 'easy', label: 'Easy', levelCount: 60),
    Tier(id: 'medium', label: 'Medium', levelCount: 60),
    Tier(id: 'hard', label: 'Hard', levelCount: 60),
  ];

  /// §4: tier is text length plus how many letters are given away.
  static const Map<TierId, int> cluesFor = {
    'easy': 4,
    'medium': 2,
    'hard': 0,
  };

  /// Measured (tool/calibrate_cryptogram.dart): 660-720 / 960-980 / 1220-1260
  /// for the three tiers. The gaps are wide because the corpus is split into
  /// length terciles and the clue count steps with it.
  static const Map<TierId, (int, int)> bands = {
    'easy': (0, 849),
    'medium': (850, 1099),
    'hard': (1100, 1000000),
  };

  static const Map<TierId, Duration> pars = {
    'easy': Duration(minutes: 4),
    'medium': Duration(minutes: 7),
    'hard': Duration(minutes: 11),
  };

  final Future<String> Function() loadCorpus;
  CryptogramCorpus? _corpus;

  CryptogramGenerator({required this.loadCorpus});

  Future<CryptogramCorpus> corpus() async =>
      _corpus ??= CryptogramCorpus.parse(await loadCorpus());

  @override
  String get gameId => 'cryptogram';

  @override
  int get generatorVersion => version;

  @override
  List<Tier> get tiers => tierList;

  @override
  Duration par(TierId tier) => pars[tier] ?? pars['easy']!;

  @override
  (int, int) difficultyBandFor(TierId tier) => bands[tier] ?? bands['easy']!;

  @override
  Future<PuzzleData> generate(TierId tier, int seed) async {
    final pool = (await corpus()).byTier[tier] ?? const <CryptogramText>[];
    if (pool.isEmpty) {
      throw StateError('cryptogram: no texts for tier "$tier"');
    }

    final prng = Prng.stream(seed, generatorVersion, tier);
    final text = pool[prng.nextInt(pool.length)];
    final cipher = _derangement(prng);
    final clues = cluesFor[tier] ?? 0;

    // Give away the most common letters. Frequency is where a solver starts,
    // so handing over the top few is a real head start rather than a token one.
    final counts = <String, int>{};
    for (final ch in text.text.toLowerCase().split('')) {
      if (alphabet.contains(ch)) counts[ch] = (counts[ch] ?? 0) + 1;
    }
    final byFrequency = counts.keys.toList()
      ..sort((a, b) {
        final diff = counts[b]!.compareTo(counts[a]!);
        return diff != 0 ? diff : a.compareTo(b); // ties broken stably
      });

    final revealed = [
      for (final plain in byFrequency.take(clues)) cipher[plain]!,
    ];

    return CryptogramPuzzle(
      source: text,
      cipher: cipher,
      revealed: revealed,
    );
  }

  /// A substitution where no letter maps to itself. A fixed point would show
  /// the player a letter that is already correct without telling them, which is
  /// confusing rather than generous.
  static Map<String, String> _derangement(Prng prng) {
    final letters = alphabet.split('');
    while (true) {
      final shuffled = [...letters];
      prng.shuffle(shuffled);
      var ok = true;
      for (var i = 0; i < letters.length; i++) {
        if (shuffled[i] == letters[i]) {
          ok = false;
          break;
        }
      }
      if (ok) {
        return {
          for (var i = 0; i < letters.length; i++) letters[i]: shuffled[i],
        };
      }
    }
  }

  /// §13's generation spec for a usable cryptogram text. Returns the reasons a
  /// text is unusable, or an empty list when it is fine.
  static List<String> textProblems(String text) {
    final issues = <String>[];

    if (text.length < 60 || text.length > 140) {
      issues.add('length ${text.length} is outside 60-140');
    }

    if (text.codeUnits.any((u) => u > 127)) {
      issues.add('contains a non-ascii character');
    }

    final lower = text.toLowerCase();
    final distinct = <String>{
      for (final ch in lower.split('')) if (alphabet.contains(ch)) ch,
    };
    if (distinct.length < 14) {
      issues.add('only ${distinct.length} distinct letters, needs 14');
    }

    // Proper nouns: approximate by "no capital after the first character". The
    // corpus is original text, so this is a rule the author can simply follow.
    for (var i = 1; i < text.length; i++) {
      final ch = text[i];
      if (ch.toUpperCase() == ch && ch.toLowerCase() != ch) {
        issues.add('capital letter mid-sentence suggests a proper noun');
        break;
      }
    }

    for (final word in text.split(RegExp(r'[^A-Za-z]+'))) {
      if (word.isEmpty) continue;
      if (word.length < 2 && word != 'a' && word != 'A' && word != 'I') {
        issues.add('one-letter word "$word"');
        break;
      }
    }

    // Letter-frequency sanity: English leans hard on etaoin shrdlu. A line that
    // does not is either a tongue twister or a typo, and either way it solves
    // badly.
    final letters = [
      for (final ch in lower.split('')) if (alphabet.contains(ch)) ch,
    ];
    if (letters.isNotEmpty) {
      const common = 'etaoinshrdlu';
      final commonCount =
          letters.where((c) => common.contains(c)).length / letters.length;
      if (commonCount < 0.62) {
        issues.add('unusual letter mix (${(commonCount * 100).round()}% common)');
      }
    }

    return issues;
  }

  /// Splits a corpus into tiers by length, so each tier gets an equal share
  /// regardless of how the texts were authored. Used by the corpus builder.
  static List<Map<String, dynamic>> assignTiers(List<String> texts) {
    final sorted = [...texts]..sort((a, b) {
        final diff = a.length.compareTo(b.length);
        return diff != 0 ? diff : a.compareTo(b);
      });
    final third = (sorted.length / 3).ceil();
    return [
      for (var i = 0; i < sorted.length; i++)
        {
          'text': sorted[i],
          'tier': i < third
              ? 'easy'
              : i < third * 2
                  ? 'medium'
                  : 'hard',
        },
    ];
  }

  @override
  Future<ValidationResult> validate(PuzzleData puzzle) async {
    final p = puzzle as CryptogramPuzzle;

    final issues = textProblems(p.source.text);
    if (issues.isNotEmpty) {
      return ValidationResult(
        uniqueSolution: false,
        difficultyScore: -1,
        hardestTechnique: issues.first,
      );
    }

    // The cipher must be a genuine permutation with no fixed point, or the
    // puzzle is either unsolvable or accidentally gives letters away.
    if (p.cipher.length != 26 ||
        p.cipher.values.toSet().length != 26 ||
        p.cipher.entries.any((e) => e.key == e.value)) {
      return const ValidationResult(
        uniqueSolution: false,
        difficultyScore: -1,
        hardestTechnique: 'cipher is not a derangement',
      );
    }

    // Round-trip: deciphering with the inverse map must return the text
    // exactly. This is what makes "exactly one solution" true here.
    final inverse = {for (final e in p.cipher.entries) e.value: e.key};
    final decoded = [
      for (final ch in p.cipherText.split(''))
        alphabet.contains(ch) ? inverse[ch]! : ch,
    ].join();
    if (decoded != p.source.text.toLowerCase()) {
      return const ValidationResult(
        uniqueSolution: false,
        difficultyScore: -1,
        hardestTechnique: 'cipher does not round-trip',
      );
    }

    return ValidationResult(
      uniqueSolution: true,
      // §4: tier is text length plus the clue count. Both push the same way —
      // longer text and fewer letters given means harder — so the score adds
      // them rather than subtracting, which is what an earlier version got
      // wrong badly enough that every tier scored into "easy".
      difficultyScore:
          p.source.text.length * 10 + (4 - p.revealed.length) * 120,
      hardestTechnique: '${p.revealed.length} letters given',
    );
  }
}
