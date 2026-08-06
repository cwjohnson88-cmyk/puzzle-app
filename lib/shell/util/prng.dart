/// Seeded PRNG for deterministic puzzle generation.
///
/// Deliberately NOT `dart:math`'s `Random(seed)`: that algorithm is not
/// contractually stable across Dart versions, and level 47 of Sudoku Hard has
/// to be the same grid forever, on every platform.
///
/// The core is xorshift32. Every operation is a shift or xor masked to 32 bits,
/// which is the only arithmetic that behaves identically on the native VM
/// (64-bit ints) and on the web (dart2js normalises bitwise results to unsigned
/// 32-bit). Anything involving a 32x32 multiply would silently lose precision in
/// JavaScript once the product passed 2^53 and break cross-platform identity.
library;

const int _mask32 = 0xFFFFFFFF;

class Prng {
  int _s;

  /// [seed] may be any integer; it is folded into a non-zero 32-bit state,
  /// since xorshift32 has a fixed point at zero.
  Prng(int seed) : _s = _normalise(seed);

  /// Derives an independent stream from a level's identity. Two modules using
  /// the same seed, or one module needing several streams for one puzzle,
  /// stay decorrelated without coordinating.
  factory Prng.stream(int seed, int generatorVersion, [String salt = '']) {
    var h = _normalise(seed);
    h = _mix(h ^ _normalise(generatorVersion * 0x2545F491));
    for (final unit in salt.codeUnits) {
      h = _mix(h ^ (unit & _mask32));
    }
    return Prng(h);
  }

  static int _normalise(int seed) {
    final v = seed & _mask32;
    return v == 0 ? 0x9E3779B9 : v;
  }

  static int _mix(int x) {
    var v = _normalise(x);
    v ^= (v << 13) & _mask32;
    v ^= v >>> 17;
    v ^= (v << 5) & _mask32;
    return v & _mask32;
  }

  /// Next raw value in [0, 2^32).
  int nextUint32() {
    _s = _mix(_s);
    return _s;
  }

  /// Uniform integer in [0, bound). Rejection-sampled, so the result is not
  /// biased by a bound that does not divide 2^32.
  int nextInt(int bound) {
    if (bound <= 0) {
      throw RangeError.value(bound, 'bound', 'must be positive');
    }
    if (bound > 0x100000000) {
      throw RangeError.value(bound, 'bound', 'must be <= 2^32');
    }
    final limit = 0x100000000 - (0x100000000 % bound);
    int v;
    do {
      v = nextUint32();
    } while (v >= limit);
    return v % bound;
  }

  /// Uniform integer in [min, max], inclusive.
  int nextIntRange(int min, int max) => min + nextInt(max - min + 1);

  bool nextBool() => nextUint32() & 1 == 1;

  /// Uniform double in [0, 1). 32 bits of precision is ample here and keeps the
  /// value bit-identical across platforms.
  double nextDouble() => nextUint32() / 4294967296.0;

  /// Fisher-Yates, in place.
  void shuffle<T>(List<T> items) {
    for (var i = items.length - 1; i > 0; i--) {
      final j = nextInt(i + 1);
      final tmp = items[i];
      items[i] = items[j];
      items[j] = tmp;
    }
  }

  T pick<T>(List<T> items) => items[nextInt(items.length)];
}
