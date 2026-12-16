/// Струны от шестой к первой. -1 — заглушить, 0 — открытая.
class ChordShape {
  final List<int> frets;
  final List<int> fingers;
  final int firstFret;

  ChordShape(String pattern, String digits, [int offset = 0])
      : frets = pattern
            .split('')
            .map((s) => s == 'x' ? -1 : int.parse(s) + offset)
            .toList(),
        fingers = digits.split('').map(int.parse).toList(),
        firstFret = offset == 0 ? 1 : offset;

  static const roots = [
    'C',
    'C#',
    'D',
    'D#',
    'E',
    'F',
    'F#',
    'G',
    'G#',
    'A',
    'A#',
    'B'
  ];
  static const flats = {
    'Db': 'C#',
    'Eb': 'D#',
    'Gb': 'F#',
    'Ab': 'G#',
    'Bb': 'A#',
    'H': 'B'
  };
  static const types = ['', 'm', '7', 'm7', 'maj7', 'sus2', 'sus4', '5'];

  // Подвижные формы от шестой и пятой струны. Одинаковые цифры — баррэ.
  static const _six = {
    '': ('022100', '134211'),
    'm': ('022000', '134111'),
    '7': ('020100', '131211'),
    'm7': ('020000', '131111'),
    'maj7': ('0x110x', '102310'),
    'sus4': ('022200', '123411'),
    '5': ('022xxx', '134000'),
  };
  static const _five = {
    '': ('x02220', '012341'),
    'm': ('x02210', '013421'),
    '7': ('x02020', '012131'),
    'm7': ('x02010', '013121'),
    'maj7': ('x02120', '013241'),
    'sus2': ('x02200', '013411'),
    'sus4': ('x02230', '012341'),
    '5': ('x022xx', '013400'),
  };
  static final _open = {
    'C': ChordShape('x32010', '032010'),
    'C7': ChordShape('x32310', '032410'),
    'Cmaj7': ChordShape('x32000', '032000'),
    'D': ChordShape('xx0232', '000132'),
    'Dm': ChordShape('xx0231', '000231'),
    'D7': ChordShape('xx0212', '000213'),
    'Dm7': ChordShape('xx0211', '000211'),
    'Dmaj7': ChordShape('xx0222', '000111'),
    'Dsus2': ChordShape('xx0230', '000130'),
    'Dsus4': ChordShape('xx0233', '000134'),
    'D5': ChordShape('xx023x', '000130'),
    'E': ChordShape('022100', '023100'),
    'Em': ChordShape('022000', '023000'),
    'E7': ChordShape('020100', '020100'),
    'Em7': ChordShape('020000', '020000'),
    'Emaj7': ChordShape('021100', '031200'),
    'Esus4': ChordShape('022200', '012300'),
    'E5': ChordShape('022xxx', '012000'),
    'G': ChordShape('320003', '210003'),
    'G7': ChordShape('320001', '320001'),
    'Gmaj7': ChordShape('320002', '210003'),
    'A': ChordShape('x02220', '001230'),
    'Am': ChordShape('x02210', '002310'),
    'A7': ChordShape('x02020', '001020'),
    'Am7': ChordShape('x02010', '002010'),
    'Amaj7': ChordShape('x02120', '002130'),
    'Asus2': ChordShape('x02200', '001200'),
    'Asus4': ChordShape('x02230', '001230'),
    'A5': ChordShape('x022xx', '001200'),
    'B7': ChordShape('x21202', '021304'),
  };

  static final names = [
    for (final type in types)
      for (final root in [
        'A',
        'B',
        'C',
        'D',
        'E',
        'F',
        'G',
        'C#',
        'D#',
        'F#',
        'G#',
        'A#'
      ])
        root + type,
  ];

  static String normalize(String name) {
    final s = name.trim().replaceAll('♭', 'b').replaceAll('♯', '#');
    if (s.isEmpty) return s;
    final key = s[0].toUpperCase() + s.substring(1);
    return key.replaceFirstMapped(
        RegExp(r'^(Db|Eb|Gb|Ab|Bb|H)'), (m) => flats[m[0]]!);
  }

  static ChordShape? lookup(String name) {
    final key = normalize(name);
    if (_open.containsKey(key)) return _open[key];
    final root = RegExp(r'^[A-G]#?').stringMatch(key);
    if (root == null || !roots.contains(root)) return null;
    final type = key.substring(root.length);
    if (!types.contains(type)) return null;
    final pitch = roots.indexOf(root);
    final e = (pitch - 4) % 12;
    final a = (pitch - 9) % 12;
    final useA = type == 'sus2' || a < e;
    final shape = (useA ? _five : _six)[type]!;
    return ChordShape(shape.$1, shape.$2, useA ? a : e);
  }
}
