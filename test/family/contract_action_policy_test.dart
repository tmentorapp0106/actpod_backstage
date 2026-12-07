import 'package:actpod_studio/features/family/contract_action_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final base = <String, dynamic>{
    'createdByUserId': 'owner',
    'creatorUserId': 'creator',
    'agentUserId': 'agent',
  };
  ContractActionPolicy policy(String user, Map<String, dynamic> data) =>
      ContractActionPolicy.forUser(data, user);

  test(
    'draft submit belongs only to original author, never signs for parties',
    () {
      final draft = {...base, 'status': 'draft'};
      expect(policy('owner', draft).canSubmit, isTrue);
      expect(policy('creator', draft).canSubmit, isFalse);
      expect(policy('agent', draft).canRespond, isFalse);
      expect(policy('', draft).canSubmit, isFalse);
    },
  );

  test('both parties sign separately; nonparty owner cannot sign', () {
    final pending = {...base, 'status': 'pending'};
    expect(policy('owner', pending).canWithdraw, isTrue);
    expect(policy('owner', pending).canRespond, isFalse);
    expect(policy('creator', pending).canRespond, isTrue);
    expect(policy('agent', pending).canRespond, isTrue);
    final firstSigned = {
      ...pending,
      'creatorAcceptedAt': '2027-01-01T00:00:00Z',
    };
    expect(policy('creator', firstSigned).canRespond, isFalse);
    expect(policy('agent', firstSigned).canRespond, isTrue);
    expect(policy('owner', firstSigned).canWithdraw, isTrue);
    final accepted = {
      ...firstSigned,
      'agentAcceptedAt': '2027-01-01T00:01:00Z',
      'status': 'accepted',
    };
    expect(policy('creator', accepted).canRespond, isFalse);
    expect(policy('owner', accepted).canWithdraw, isFalse);
  });

  test(
    'withdraw and resubmit clears signatures and allows both to respond again',
    () {
      final draft = {...base, 'status': 'draft'};
      expect(policy('owner', draft).canSubmit, isTrue);
      final resubmitted = {...draft, 'status': 'pending'};
      expect(policy('creator', resubmitted).canRespond, isTrue);
      expect(policy('agent', resubmitted).canRespond, isTrue);
      final rejected = {...resubmitted, 'status': 'rejected'};
      expect(policy('creator', rejected).canRespond, isFalse);
      expect(policy('owner', rejected).canWithdraw, isFalse);
    },
  );

  test(
    'author who is also agent has separate author and party permissions',
    () {
      final pending = {
        ...base,
        'createdByUserId': 'agent',
        'status': 'pending',
      };
      expect(policy('agent', pending).canWithdraw, isTrue);
      expect(policy('agent', pending).canRespond, isTrue);
      final signed = {...pending, 'agentAcceptedAt': '2027-01-01T00:00:00Z'};
      expect(policy('agent', signed).canRespond, isFalse);
      expect(policy('agent', signed).canWithdraw, isTrue);
    },
  );
}
