import 'package:actpod_studio/api/api.dart';
import 'package:dio/dio.dart';

/// Family endpoints use the current user's token and return the API envelope.
class FamilyApi {
  Future<Response> createFamily({
    required String name,
    String? description,
    String? imageUrl,
  }) {
    return DioClient.handelPostWithToken('/families', {
      'name': name,
      if (description != null) 'description': description,
      if (imageUrl != null) 'imageUrl': imageUrl,
    });
  }

  Future<Response> inviteMember({
    required String familyId,
    required String userId,
    String? role,
    String? assignedAgentUserId,
  }) {
    return DioClient.handelPostWithToken(
      '/families/${Uri.encodeComponent(familyId)}/invitations',
      {
        'userId': userId,
        if (role != null) 'role': role,
        if (assignedAgentUserId != null)
          'assignedAgentUserId': assignedAgentUserId,
      },
    );
  }

  /// [memberId] is the membership ID, not the user's ID.
  /// Supply [assignedAgentUserId] only when accepting a pending application.
  Future<Response> respondToMembership({
    required String memberId,
    required String decision,
    String? assignedAgentUserId,
  }) {
    return DioClient.handelPostWithToken(
      '/family-members/${Uri.encodeComponent(memberId)}/respond',
      {
        'decision': decision,
        if (assignedAgentUserId != null)
          'assignedAgentUserId': assignedAgentUserId,
      },
    );
  }

  Future<Response> joinFamily(String familyId) {
    return DioClient.handelPostWithToken(
      '/families/${Uri.encodeComponent(familyId)}/join',
      {},
    );
  }

  Future<Response> getMyFamily() {
    return DioClient.handelGetWithToken('/me/family', {});
  }

  Future<Response> getFamily(String familyId) {
    return DioClient.handelGetWithToken(
      '/families/${Uri.encodeComponent(familyId)}',
      {},
    );
  }

  Future<Response> getFamilyMembers({
    required String familyId,
    String? status,
    String? role,
    int? limit,
    String? cursor,
  }) {
    return DioClient.handelGetWithToken(
      '/families/${Uri.encodeComponent(familyId)}/members',
      {
        if (status != null) 'status': status,
        if (role != null) 'role': role,
        if (limit != null) 'limit': limit,
        if (cursor != null) 'cursor': cursor,
      },
    );
  }

  Future<Response> getMyFamilyMemberships({
    String? status,
    int? limit,
    String? cursor,
  }) {
    return DioClient.handelGetWithToken('/me/family-memberships', {
      if (status != null) 'status': status,
      if (limit != null) 'limit': limit,
      if (cursor != null) 'cursor': cursor,
    });
  }

  /// Pass an empty string to clear the assigned agent.
  Future<Response> assignAgent({
    required String memberId,
    required String assignedAgentUserId,
  }) {
    return DioClient.handelPatchWithToken(
      '/family-members/${Uri.encodeComponent(memberId)}/agent',
      {'assignedAgentUserId': assignedAgentUserId},
    );
  }
}
