import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/cryptogram/cryptogram_generator.dart';
import 'package:puzzle_app/games/cryptogram/cryptogram_module.dart';
import 'package:puzzle_app/shell/progression/seed_manifest.dart';
import 'package:puzzle_app/shell/registry/game_module.dart';

CryptogramGenerator makeGenerator() => CryptogramGenerator(
      loadCorpus: () =>
          File('assets/cryptogram_texts/texts.json').readAsString(),
    );

void main() {
  final gen = makeGenerator();

  group('text rules (§13)', () {
    test('accepts a text that meets every constraint', () {
      expect(
        CryptogramGenerator.textProblems(
          'A locked door teaches patience to everyone except the person '
          'holding a key.',
        ),
        isEmpty,
      );
    });

    test('rejects a text that is too short or too long', () {
      expect(
        CryptogramGenerator.textProblems('Too short entirely.'),
        contains(startsWith('length')),
      );
      expect(
        CryptogramGenerator.textProblems('word ' * 40),
        contains(startsWith('length')),
      );
    });

    test('rejects a one-letter word that is not "a" or "I"', () {
      expect(
        CryptogramGenerator.textProblems(
          'The quick brown fox jumps over b lazy dog and then keeps running on.',
        ),
        contains(contains('one-letter word')),
      );
    });

    test('rejects a mid-sentence capital, as a proper-noun proxy', () {
      expect(
        CryptogramGenerator.textProblems(
          'The quiet town of Springfield has a bakery that opens before dawn.',
        ),
        contains(contains('proper noun')),
      );
    });

    test('rejects too few distinct letters', () {
      expect(
        CryptogramGenerator.textProblems(
          'aaaa bbbb aaaa bbbb aaaa bbbb aaaa bbbb aaaa bbbb aaaa bbbb aaaa bb.',
        ),
        contains(contains('distinct letters')),
      );
    });

    test('rejects non-ascii', () {
      expect(
        CryptogramGenerator.textProblems(
          'A locked door teaches patience to everyone except the persøn with keys.',
        ),
        contains(contains('non-ascii')),
      );
    });
  });

  group('shipped corpus', () {
    late List<CryptogramText> texts;

    setUpAll(() {
      texts = (jsonDecode(
        File('assets/cryptogram_texts/texts.json').readAsStringSync(),
      ) as List)
          .map((e) => CryptogramText.fromJson(e as Map<String, dynamic>))
          .toList();
    });

    test('every shipped text obeys the generation spec', () {
      expect(texts, isNotEmpty);
      for (final t in texts) {
        expect(
          CryptogramGenerator.textProblems(t.text),
          isEmpty,
          reason: '${t.id}: "${t.text}"',
        );
      }
    });

    test('texts are unique, so no level repeats another', () {
      final bodies = texts.map((t) => t.text.toLowerCase()).toList();
      expect(bodies.toSet().length, bodies.length);
      expect(texts.map((t) => t.id).toSet().length, texts.length);
    });

    test('each tier has at least one text per level', () {
      final byTier = <String, int>{};
      for (final t in texts) {
        byTier[t.tier] = (byTier[t.tier] ?? 0) + 1;
      }
      for (final tier in gen.tiers) {
        expect(byTier[tier.id] ?? 0, greaterThanOrEqualTo(tier.levelCount),
            reason: tier.id);
      }
    });

    test('everything is original, so nothing needs attribution', () {
      for (final t in texts) {
        expect(t.source, anyOf('original', 'public_domain'));
        if (t.source == 'public_domain') {
          expect(t.attribution, isNotNull, reason: '${t.id} needs attribution');
        }
      }
    });
  });

  group('generator', () {
    test('is deterministic', () async {
      final a = await gen.generate('hard', 8642) as CryptogramPuzzle;
      final b = await makeGenerator().generate('hard', 8642) as CryptogramPuzzle;
      expect(a.source.id, b.source.id);
      expect(a.cipher, b.cipher);
      expect(a.revealed, b.revealed);
    });

    test('the cipher is a derangement', () async {
      for (final tier in gen.tiers) {
        for (var seed = 1; seed < 40; seed++) {
          final p = await gen.generate(tier.id, seed * 977) as CryptogramPuzzle;
          expect(p.cipher.length, 26);
          expect(p.cipher.values.toSet().length, 26);
          for (final e in p.cipher.entries) {
            expect(e.key, isNot(e.value), reason: 'no letter maps to itself');
          }
        }
      }
    });

    test('the ciphertext decodes back to the original text', () async {
      for (final tier in gen.tiers) {
        final p = await gen.generate(tier.id, 4242) as CryptogramPuzzle;
        final inverse = {for (final e in p.cipher.entries) e.value: e.key};
        final decoded = [
          for (final ch in p.cipherText.split(''))
            alphabet.contains(ch) ? inverse[ch]! : ch,
        ].join();
        expect(decoded, p.source.text.toLowerCase());
      }
    });

    test('gives away exactly the tier clue count', () async {
      for (final tier in gen.tiers) {
        final p = await gen.generate(tier.id, 5150) as CryptogramPuzzle;
        expect(p.revealed.length, CryptogramGenerator.cluesFor[tier.id]);
      }
    });

    test('punctuation and spacing survive unchanged', () async {
      final p = await gen.generate('easy', 606) as CryptogramPuzzle;
      final original = p.source.text.toLowerCase();
      final cipher = p.cipherText;
      expect(cipher.length, original.length);
      for (var i = 0; i < original.length; i++) {
        if (!alphabet.contains(original[i])) {
          expect(cipher[i], original[i]);
        }
      }
    });
  });

  group('shipped manifest', () {
    late SeedManifest manifest;

    setUpAll(() {
      manifest = SeedManifest.fromJson(
        jsonDecode(File('assets/manifests/cryptogram.json').readAsStringSync())
            as Map<String, dynamic>,
      );
    });

    test('covers every declared level', () {
      expect(manifest.generatorVersion, CryptogramGenerator.version);
      for (final tier in gen.tiers) {
        expect(manifest.levelCountFor(tier.id), tier.levelCount);
      }
    });

    test('every shipped level validates and is filed correctly', () async {
      for (final tier in gen.tiers) {
        final band = gen.difficultyBandFor(tier.id);
        for (var level = 0; level < tier.levelCount; level++) {
          final seed = manifest.seedFor(tier.id, level);
          final p = await gen.generate(tier.id, seed) as CryptogramPuzzle;
          final where = '${tier.id} level ${level + 1} (seed $seed)';

          expect(p.source.tier, tier.id,
              reason: '$where drew a text from another tier');

          final result = await gen.validate(p);
          expect(result.uniqueSolution, isTrue, reason: where);
          expect(result.difficultyScore, inInclusiveRange(band.$1, band.$2),
              reason: '$where is filed in the wrong tier');
        }
      }
    }, timeout: const Timeout(Duration(minutes: 3)));
  });

  group('module', () {
    final module = CryptogramModule();

    Future<GameSession> session(String tier, int seed) async =>
        module.createSession(
          puzzle: await makeGenerator().generate(tier, seed),
          tier: tier,
          levelIndex: 0,
          seed: seed,
          sessionId: 's1',
        );

    test('a fresh easy board already shows its given letters', () async {
      final s = await session('easy', 111);
      final state = s.boardState as CryptogramState;
      expect(state.revealed.length, 4);
      expect(state.guesses.length, 4);
      for (final entry in state.guesses.entries) {
        final index = state.cipherText.indexOf(entry.key);
        expect(state.plainText[index], entry.value,
            reason: 'a given letter must be correct');
      }
      expect(state.isSolved, isFalse);
    });

    test('a hard board gives nothing away', () async {
      final s = await session('hard', 222);
      final state = s.boardState as CryptogramState;
      expect(state.revealed, isEmpty);
      expect(state.guesses, isEmpty);
    });

    test('filling in the true mapping solves it', () async {
      final s = await session('medium', 333);
      final state = s.boardState as CryptogramState;
      for (final cipherLetter in state.cipherLetters) {
        final index = state.cipherText.indexOf(cipherLetter);
        state.guesses[cipherLetter] = state.plainText[index];
      }
      expect(state.isSolved, isTrue);
    });

    test('round-trips board state', () async {
      final s = await session('medium', 444);
      final state = s.boardState as CryptogramState;
      state.guesses['q'] = 'z';
      state.selected = 'q';

      final restored =
          module.deserialize(s.identityJson(module.serialize(s)));
      final r = restored.boardState as CryptogramState;
      expect(r.cipherText, state.cipherText);
      expect(r.plainText, state.plainText);
      expect(r.guesses, state.guesses);
      expect(r.revealed, state.revealed);
      expect(r.selected, 'q');
    });

    test('a hint reveals a correct mapping', () async {
      final s = await session('hard', 555);
      final state = s.boardState as CryptogramState;
      expect(module.applyHint(s), isNotNull);
      expect(state.guesses.length, 1);
      final entry = state.guesses.entries.single;
      final index = state.cipherText.indexOf(entry.key);
      expect(state.plainText[index], entry.value);
    });

    test('a hint clears a wrong guess before revealing anything', () async {
      final s = await session('hard', 666);
      final state = s.boardState as CryptogramState;
      final letter = state.cipherLetters.first;
      final index = state.cipherText.indexOf(letter);
      final correct = state.plainText[index];
      state.guesses[letter] = correct == 'z' ? 'q' : 'z';

      final result = module.applyHint(s);
      expect(result!.description, contains('not right'));
      expect(state.guesses.containsKey(letter), isFalse);
    });

    test('a solved board offers no hint', () async {
      final s = await session('easy', 777);
      final state = s.boardState as CryptogramState;
      for (final cipherLetter in state.cipherLetters) {
        final index = state.cipherText.indexOf(cipherLetter);
        state.guesses[cipherLetter] = state.plainText[index];
      }
      expect(module.applyHint(s), isNull);
    });
  });
}
