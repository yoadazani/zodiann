import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/src/ooxml/cells.dart';
import 'package:shared_export_xlsx/src/ooxml/sheet.dart';
import 'package:xml/xml.dart';

import '../support/xml_support.dart';

XmlElement validation(XlsxSheet s) =>
    parseOoxml(s.toXml()).findAllElements('dataValidation').single;

void main() {
  group('addValidation', () {
    for (final type in XlsxValidationType.values) {
      test('${type.name} is written as type="${type.name}"', () {
        final s = XlsxSheet('S')
          ..addValidation(
            type: type,
            range: 'B2',
            formula1: '1',
            formula2: '9',
            errorTitle: 'Bad',
            error: 'Not allowed',
          );
        final v = validation(s);
        expect(v.getAttribute('type'), type.name);
        expect(v.getAttribute('operator'), 'between');
        expect(v.getAttribute('allowBlank'), '1');
        expect(v.getAttribute('showErrorMessage'), '1');
        expect(v.getAttribute('errorTitle'), 'Bad');
        expect(v.getAttribute('error'), 'Not allowed');
        expect(v.getAttribute('sqref'), 'B2');
        expect(v.getAttribute('showInputMessage'), isNull);
        expect(v.childElements.map((e) => e.name.local).toList(), [
          'formula1',
          'formula2',
        ]);
        expect(v.getElement('formula1')!.innerText, '1');
        expect(v.getElement('formula2')!.innerText, '9');
      });
    }

    test('an input message adds showInputMessage, promptTitle and prompt', () {
      final s = XlsxSheet('S')
        ..addValidation(
          type: XlsxValidationType.date,
          range: 'C3',
          formula1: '61',
          formula2: '2958465',
          errorTitle: 'Not a date',
          error: 'Enter a date',
          promptTitle: 'Anchor',
          prompt: 'Change here',
        );
      final v = validation(s);
      expect(v.getAttribute('showInputMessage'), '1');
      expect(v.getAttribute('promptTitle'), 'Anchor');
      expect(v.getAttribute('prompt'), 'Change here');
    });

    test('the dataValidations count is the number of validations', () {
      final s = XlsxSheet('S')
        ..addValidation(
          type: XlsxValidationType.whole,
          range: 'A1',
          formula1: '1',
          formula2: '24',
          errorTitle: 'a',
          error: 'b',
        )
        ..addValidation(
          type: XlsxValidationType.decimal,
          range: 'A2',
          formula1: '0',
          formula2: '1',
          errorTitle: 'a',
          error: 'b',
        );
      final root = parseOoxml(s.toXml()).findAllElements('dataValidations');
      expect(root.single.getAttribute('count'), '2');
    });

    test(
      'Excel limits throw: title 32, message 255, prompt title 32, prompt 255',
      () {
        void add({
          String errorTitle = 't',
          String error = 'e',
          String? promptTitle,
          String? prompt,
        }) => XlsxSheet('S').addValidation(
          type: XlsxValidationType.decimal,
          range: 'A1',
          formula1: '0',
          formula2: '1',
          errorTitle: errorTitle,
          error: error,
          promptTitle: promptTitle,
          prompt: prompt,
        );
        expect(() => add(errorTitle: 'x' * 33), throwsArgumentError);
        expect(() => add(error: 'x' * 256), throwsArgumentError);
        expect(
          () => add(promptTitle: 'x' * 33, prompt: 'p'),
          throwsArgumentError,
        );
        expect(
          () => add(promptTitle: 't', prompt: 'x' * 256),
          throwsArgumentError,
        );
        add(
          errorTitle: 'x' * 32,
          error: 'x' * 255,
          promptTitle: 'x' * 32,
          prompt: 'x' * 255,
        );
      },
    );
  });

  group('addDecimalValidation', () {
    test('keeps its exact probe output', () {
      final s = XlsxSheet('S')
        ..addDecimalValidation(
          range: 'B1',
          errorTitle: 'Not a number',
          error: 'Enter a number',
        );
      expect(
        s.toXml(),
        contains(
          '<dataValidations count="1"><dataValidation type="decimal" '
          'operator="between" allowBlank="1" showErrorMessage="1" '
          'errorTitle="Not a number" error="Enter a number" sqref="B1">'
          '<formula1>-1E+15</formula1><formula2>1E+15</formula2>'
          '</dataValidation></dataValidations>',
        ),
      );
    });
  });
}
