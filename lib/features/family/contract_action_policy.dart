/// Controls visibility only; the server remains authoritative for permissions.
class ContractActionPolicy {
  const ContractActionPolicy({
    required this.canSubmit,
    required this.canWithdraw,
    required this.canRespond,
  });
  final bool canSubmit;
  final bool canWithdraw;
  final bool canRespond;

  factory ContractActionPolicy.forUser(
    Map<String, dynamic> contract,
    String userId,
  ) {
    if (userId.isEmpty) {
      return const ContractActionPolicy(
        canSubmit: false,
        canWithdraw: false,
        canRespond: false,
      );
    }
    final status = contract['status'];
    final author = contract['createdByUserId'] == userId;
    final creator = contract['creatorUserId'] == userId;
    final agent = contract['agentUserId'] == userId;
    final unsigned =
        (creator && contract['creatorAcceptedAt'] == null) ||
        (agent && contract['agentAcceptedAt'] == null);
    return ContractActionPolicy(
      canSubmit: author && status == 'draft',
      canWithdraw: author && status == 'pending',
      canRespond: status == 'pending' && unsigned,
    );
  }
}
