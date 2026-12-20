import 'package:flutter_test/flutter_test.dart';

import '../tool/ocr_report.dart' show calculateCer, calculateWer;

void main() {
  group('OCR Evaluation Metrics Unit Tests (CER & WER)', () {
    test('Identical strings yield exactly 0.0 CER and 0.0 WER', () {
      const text = 'The mitochondria is the powerhouse of the cell.';
      expect(calculateCer(text, text), equals(0.0));
      expect(calculateWer(text, text), equals(0.0));
    });

    test('Single character substitution computes expected CER', () {
      const ref = 'cat';
      const hyp = 'cot'; // 1 substitution out of 3 chars -> 1/3
      expect(calculateCer(ref, hyp), closeTo(1.0 / 3.0, 0.001));
    });

    test('Single character insertion and deletion compute expected CER', () {
      const ref = 'test';
      const hypInsert = 'tests'; // 1 insertion out of 4 -> 0.25
      const hypDelete = 'tes'; // 1 deletion out of 4 -> 0.25
      expect(calculateCer(ref, hypInsert), equals(0.25));
      expect(calculateCer(ref, hypDelete), equals(0.25));
    });

    test('Single word substitution computes expected WER', () {
      const ref = 'red green blue';
      const hyp = 'red yellow blue'; // 1 word substitution out of 3 -> 1/3
      expect(calculateWer(ref, hyp), closeTo(1.0 / 3.0, 0.001));
    });

    test('Single word insertion and deletion compute expected WER', () {
      const ref = 'one two three';
      const hypInsert = 'one two three four'; // 1 insertion out of 3 -> 1/3
      const hypDelete = 'one two'; // 1 deletion out of 3 -> 1/3
      expect(calculateWer(ref, hypInsert), closeTo(1.0 / 3.0, 0.001));
      expect(calculateWer(ref, hypDelete), closeTo(1.0 / 3.0, 0.001));
    });

    test('Empty OCR output counts every missing word', () {
      expect(calculateWer('one two three', ''), 1.0);
      expect(calculateCer('a🙂', 'a'), 0.5);
    });

    test('Empty reference handling edge cases', () {
      expect(calculateCer('', ''), equals(0.0));
      expect(calculateCer('', 'abc'), equals(1.0));
      expect(calculateWer('', ''), equals(0.0));
      expect(calculateWer('', 'word'), equals(1.0));
    });
  });
}
