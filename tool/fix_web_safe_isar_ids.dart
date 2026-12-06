import 'dart:io';

const _radix = 10000;
final _maxSafe = BigInt.parse('9007199254740991');
final _pattern = RegExp(r'(\bid:\s*)(-?\d+)(\s*,)');

String _rewrite(String source) => source.replaceAllMapped(_pattern, (match) {
  final value = BigInt.parse(match.group(2)!);
  if (value.abs() <= _maxSafe) return match[0]!;
  final quotient = value.abs() ~/ BigInt.from(_radix);
  final remainder = value.abs() % BigInt.from(_radix);
  final expression = '$quotient * $_radix + $remainder';
  return '${match.group(1)}${value.isNegative ? '-($expression)' : expression}${match.group(3)}';
});

void main() {
  final models = Directory('lib/models');
  if (!models.existsSync()) throw StateError('Run from the project root.');
  var changed = 0;
  for (final file in models.listSync().whereType<File>()) {
    if (!file.path.endsWith('.g.dart')) continue;
    final before = file.readAsStringSync();
    final after = _rewrite(before);
    if (before == after) continue;
    file.writeAsStringSync(after);
    changed++;
  }
  stdout.writeln('Rewrote wide generated schema IDs in $changed file(s).');
}
