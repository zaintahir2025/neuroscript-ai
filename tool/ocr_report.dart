import 'dart:convert';
import 'dart:io';
import 'dart:math';

double _errorRate<T>(List<T> reference, List<T> observed) {
  if (reference.isEmpty) return observed.isEmpty ? 0 : 1;
  var previous = List.generate(observed.length + 1, (i) => i);
  var current = List.filled(previous.length, 0);
  for (var i = 1; i <= reference.length; i++) {
    current[0] = i;
    for (var j = 1; j <= observed.length; j++) {
      final substitution =
          previous[j - 1] + (reference[i - 1] == observed[j - 1] ? 0 : 1);
      current[j] = min(substitution, 1 + min(previous[j], current[j - 1]));
    }
    final temp = previous;
    previous = current;
    current = temp;
  }
  return previous.last / reference.length;
}

double calculateCer(String reference, String observed) =>
    _errorRate(reference.runes.toList(), observed.runes.toList());

List<String> _words(String value) =>
    value.trim().isEmpty ? [] : value.trim().split(RegExp(r'\s+'));

double calculateWer(String reference, String observed) =>
    _errorRate(_words(reference), _words(observed));

void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln(
      'Usage: dart tool/ocr_report.dart dataset.json observations.json',
    );
    exitCode = 64;
    return;
  }
  final samples =
      jsonDecode(File(args.first).readAsStringSync())['samples'] as List;
  final observations =
      jsonDecode(File(args.last).readAsStringSync()) as Map<String, dynamic>;
  final rows = <String>['id\tlighting\tvariant\tCER\tWER'];
  final seen = <String>{};
  for (final sample in samples) {
    final id = sample['id'] as String;
    final reference = (sample['groundTruthLines'] as List).cast<String>().join(
      '\n',
    );
    if (!seen.add(id) || reference.trim().isEmpty) {
      throw FormatException('Invalid reference for $id');
    }
    for (final variant in ['raw', 'processed']) {
      final value = observations[id]?[variant];
      if (value is! String) {
        throw FormatException('Missing $variant observation for $id');
      }
      rows.add(
        [
          id,
          sample['lighting'],
          variant,
          calculateCer(reference, value),
          calculateWer(reference, value),
        ].join('\t'),
      );
    }
  }
  if (seen.isEmpty || observations.length != seen.length) {
    throw const FormatException('Observation IDs must match the dataset.');
  }
  stdout.writeln(rows.join('\n'));
}
