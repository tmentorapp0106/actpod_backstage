import 'package:actpod_studio/features/family/contract_visibility.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final draft = {
    'status': 'draft',
    'creatorUserId': 'creator',
    'agentUserId': 'agent',
  };
  final pending = {...draft, 'status': 'pending'};
  bool visible(
    Map<String, dynamic> contract,
    String userId,
    String? role, {
    bool active = true,
  }) => canViewContractInList(
    contract: contract,
    userId: userId,
    role: role,
    active: active,
  );

  test('owner sees all family contracts including drafts', () {
    expect(visible(draft, 'owner', 'owner'), isTrue);
    expect(visible(pending, 'owner', 'owner'), isTrue);
  });
  test('agent sees own drafts and contracts, not other parties', () {
    expect(visible(draft, 'agent', 'agent'), isTrue);
    expect(visible(pending, 'another-agent', 'agent'), isFalse);
  });
  test('creator sees own submitted contracts but no draft', () {
    expect(visible(draft, 'creator', 'member'), isFalse);
    expect(visible(pending, 'creator', 'member'), isTrue);
    expect(visible(pending, 'someone-else', 'member'), isFalse);
  });
  test('inactive manager does not gain manager visibility', () {
    expect(visible(draft, 'agent', 'agent', active: false), isFalse);
    expect(visible(pending, 'owner', 'owner', active: false), isFalse);
    expect(visible(pending, '', 'owner'), isFalse);
  });
}
