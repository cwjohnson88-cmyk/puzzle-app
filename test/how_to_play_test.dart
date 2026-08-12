import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/shell/registry/registry.dart';

/// Every game a player can open has to explain itself.
///
/// The rules are part of shipping a game, not a nicety: this suite has seven
/// games and several of them (Kakuro, Nonogram, Cryptogram) are ones a player
/// may genuinely never have seen.
void main() {
  test('every installed game has an objective and rules', () {
    for (final module in installedModules) {
      expect(module.objective, isNotEmpty,
          reason: '${module.id} has no one-line objective');
      expect(module.howToPlay.length, greaterThanOrEqualTo(3),
          reason: '${module.id} needs enough steps to actually teach it');

      for (final line in [
        module.objective,
        ...module.howToPlay,
        ...module.tips,
      ]) {
        expect(line.trim(), line, reason: '${module.id}: stray whitespace');
        expect(line.endsWith('.'), isTrue,
            reason: '${module.id}: "$line" should read as a sentence');
        // Written for someone who has never played. Jargon the app itself
        // invented has no place here.
        for (final word in ['tier', 'seed', 'module', 'generator', 'widget']) {
          expect(line.toLowerCase(), isNot(contains(word)),
              reason: '${module.id}: "$line" uses the word "$word"');
        }
      }
    }
  });
}
