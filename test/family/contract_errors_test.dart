import 'package:actpod_studio/features/family/contract_errors.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('contract business errors return actionable messages', () {
    expect(contractError('FAMILY_CONTRACT_CONFLICT', null), contains('重新載入'));
    expect(
      contractError('FAMILY_CONTRACT_PERIOD_OVERLAP', null),
      contains('重疊'),
    );
    expect(contractError('FAMILY_CONTRACT_FORBIDDEN', null), contains('權限'));
    expect(
      contractError('FAMILY_CONTRACT_INVALID_PERIOD', null),
      contains('期間'),
    );
    expect(contractError('FAMILY_INVALID_AGENT', null), contains('經紀'));
    expect(contractError('unknown', '伺服器錯誤'), '伺服器錯誤');
  });
}
