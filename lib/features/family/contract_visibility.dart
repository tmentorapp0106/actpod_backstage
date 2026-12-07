/// Presentation rules; the API must independently enforce data access.
bool canViewContractInList({
  required Map<String, dynamic> contract,
  required String userId,
  required String? role,
  required bool active,
}) {
  if (userId.isEmpty) return false;
  final owner = active && role == 'owner';
  final manager = active && (role == 'owner' || role == 'agent');
  if (!manager && contract['status'] == 'draft') return false;
  if (owner) return true;
  return contract['creatorUserId'] == userId ||
      contract['agentUserId'] == userId;
}
