import 'package:actpod_studio/features/family/contract_display.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'accepted contract distinguishes effective from not currently effective',
    () {
      expect(
        contractStatus({'status': 'accepted', 'isEffective': true}),
        '已簽署・生效中',
      );
      expect(
        contractStatus({'status': 'accepted', 'isEffective': false}),
        '已簽署・目前未生效',
      );
    },
  );

  test('dates display in Taipei time independent of input offset', () {
    expect(contractDate('2026-12-31T16:00:00Z'), '2027/01/01 00:00');
    expect(contractDate('2027-01-01T00:00:00+08:00'), '2027/01/01 00:00');
  });
}
