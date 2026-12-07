import 'package:actpod_studio/api/api.dart';
import 'package:dio/dio.dart';

/// Family contract endpoints return the complete API envelope. Callers must
/// check `code`, including for HTTP 200 business errors.
class FamilyContractApi {
  /// [memberId] is the creator's family membership ID. [agentShareBps] is an
  /// integer from 0 to 10000. Dates are ISO 8601 strings with a timezone.
  Future<Response> createContract({
    required String familyId,
    required String memberId,
    required String agentUserId,
    required String title,
    required String terms,
    required int agentShareBps,
    required String effectiveFrom,
    String? effectiveUntil,
  }) {
    return DioClient.handelPostWithToken(
      '/families/${Uri.encodeComponent(familyId)}/contracts',
      _contractBody(
        memberId: memberId,
        agentUserId: agentUserId,
        title: title,
        terms: terms,
        agentShareBps: agentShareBps,
        effectiveFrom: effectiveFrom,
        effectiveUntil: effectiveUntil,
      ),
    );
  }

  /// Sends the complete draft, including null [effectiveUntil] for no end date.
  Future<Response> updateContract({
    required String contractId,
    required String memberId,
    required String agentUserId,
    required String title,
    required String terms,
    required int agentShareBps,
    required String effectiveFrom,
    String? effectiveUntil,
  }) {
    return DioClient.handelPostWithToken(
      '/family-contracts/${Uri.encodeComponent(contractId)}',
      _contractBody(
        memberId: memberId,
        agentUserId: agentUserId,
        title: title,
        terms: terms,
        agentShareBps: agentShareBps,
        effectiveFrom: effectiveFrom,
        effectiveUntil: effectiveUntil,
      ),
    );
  }

  Future<Response> submitContract(String contractId) =>
      DioClient.handelPostWithToken(
        '/family-contracts/${Uri.encodeComponent(contractId)}/submit',
        {},
      );

  /// [decision] is `accept` or `reject`; each party uses their own token.
  Future<Response> respondToContract({
    required String contractId,
    required String decision,
  }) => DioClient.handelPostWithToken(
    '/family-contracts/${Uri.encodeComponent(contractId)}/respond',
    {'decision': decision},
  );

  Future<Response> withdrawContract(String contractId) =>
      DioClient.handelPostWithToken(
        '/family-contracts/${Uri.encodeComponent(contractId)}/withdraw',
        {},
      );

  Future<Response> getContract(String contractId) =>
      DioClient.handelGetWithToken(
        '/family-contracts/${Uri.encodeComponent(contractId)}',
        {},
      );

  Future<Response> getFamilyContracts({
    required String familyId,
    String? status,
    String? scope,
    String? creatorUserId,
    String? agentUserId,
    int? limit,
    String? cursor,
  }) => DioClient.handelGetWithToken(
    '/families/${Uri.encodeComponent(familyId)}/contracts',
    _query(
      status: status,
      scope: scope,
      creatorUserId: creatorUserId,
      agentUserId: agentUserId,
      limit: limit,
      cursor: cursor,
    ),
  );

  Future<Response> getMyContracts({
    String? status,
    String? scope,
    String? creatorUserId,
    String? agentUserId,
    int? limit,
    String? cursor,
  }) => DioClient.handelGetWithToken(
    '/me/family-contracts',
    _query(
      status: status,
      scope: scope,
      creatorUserId: creatorUserId,
      agentUserId: agentUserId,
      limit: limit,
      cursor: cursor,
    ),
  );

  Map<String, dynamic> _contractBody({
    required String memberId,
    required String agentUserId,
    required String title,
    required String terms,
    required int agentShareBps,
    required String effectiveFrom,
    String? effectiveUntil,
  }) => {
    'memberId': memberId,
    'agentUserId': agentUserId,
    'title': title,
    'terms': terms,
    'agentShareBps': agentShareBps,
    'effectiveFrom': effectiveFrom,
    'effectiveUntil': effectiveUntil,
  };

  Map<String, dynamic> _query({
    String? status,
    String? scope,
    String? creatorUserId,
    String? agentUserId,
    int? limit,
    String? cursor,
  }) => {
    if (status != null) 'status': status,
    if (scope != null) 'scope': scope,
    if (creatorUserId != null) 'creatorUserId': creatorUserId,
    if (agentUserId != null) 'agentUserId': agentUserId,
    if (limit != null) 'limit': limit,
    if (cursor != null) 'cursor': cursor,
  };
}
