import 'package:tagkin_desktop/api/api_client.dart';
import 'package:tagkin_desktop/contract/contract.dart';

/// Typed client for person linking (D9).
///
/// Surfaces cross-item person suggestions and honor human confirm/correct.
/// Never sends media bytes or likeness vectors (R1); never sends
/// `ownerUserId` (R10); never implements similarity matching (R8/§4 — server).
class PersonsRepository {
  PersonsRepository(this._client);

  final ApiClient _client;

  /// `GET /persons` — owner-scoped (R10).
  Future<List<Person>> listPersons() async {
    final response = await _client.get('/persons');
    final json = _client.decodeList(response, '/persons');
    return json.map((e) => Person.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// `GET /persons/{id}` — foreign ids surface as [ApiException] 404 (R10).
  /// Never returns likeness vectors (R1).
  Future<PersonDetail> getPerson(String personId) async {
    final response = await _client.get('/persons/$personId');
    final json = _client.decodeMap(response, '/persons/{id}');
    return PersonDetail.fromJson(json);
  }

  /// `PATCH /persons/{id}` — rename a person (human-authored; R6). Name must
  /// be a non-empty string (Person.name is always required, R2).
  Future<Person> renamePerson(String personId, String name) async {
    final response = await _client.patch(
      '/persons/$personId',
      body: RenamePerson(name: name).toJson(),
    );
    final json = _client.decodeMap(response, 'rename-person');
    return Person.fromJson(json);
  }

  /// `POST /persons/appearances/{id}/unlink` — clear personId / faceGroupId,
  /// back to loose Unassigned (R6).
  Future<PersonAppearance> unlinkAppearance(String appearanceId) async {
    final response = await _client.post(
      '/persons/appearances/$appearanceId/unlink',
    );
    final json = _client.decodeMap(response, 'unlink-appearance');
    return PersonAppearance.fromJson(json);
  }

  /// `POST /persons/appearances/{id}/reassign` — move to another person (R6).
  /// Pass an existing [personId], or [name] to create a new named person then
  /// assign. Exactly one of [personId] / [name] is required.
  ///
  /// Alike faces still on the previous person are swept onto the target as
  /// unconfirmed unless [propagateAlike] is false (undo).
  Future<ReassignAppearanceResponse> reassignAppearance(
    String appearanceId, {
    String? personId,
    String? name,
    bool? propagateAlike,
  }) async {
    assert(
      personId != null || name != null,
      'reassignAppearance requires personId or name',
    );
    final response = await _client.post(
      '/persons/appearances/$appearanceId/reassign',
      body: ReassignAppearance(
        personId: personId,
        name: name,
        propagateAlike: propagateAlike,
      ).toJson(),
    );
    final json = _client.decodeMap(response, 'reassign-appearance');
    return ReassignAppearanceResponse.fromJson(json);
  }

  /// `POST /persons/appearances/{id}/confirm` — mark an unconfirmed
  /// auto-assignment as confirmed (R6).
  Future<PersonAppearance> confirmAppearanceAssignment(
    String appearanceId,
  ) async {
    final response = await _client.post(
      '/persons/appearances/$appearanceId/confirm',
    );
    final json = _client.decodeMap(response, 'confirm-appearance');
    return PersonAppearance.fromJson(json);
  }

  /// `POST /persons/appearances/{id}/decline-auto-assign` — reject an
  /// auto-assignment ("Not this person"); clears personId (R6).
  Future<PersonAppearance> declineAutoAssignAppearance(
    String appearanceId,
  ) async {
    final response = await _client.post(
      '/persons/appearances/$appearanceId/decline-auto-assign',
    );
    final json = _client.decodeMap(response, 'decline-auto-assign');
    return PersonAppearance.fromJson(json);
  }

  /// `POST /persons/appearances/decline-auto-assign` — reject auto-assignment
  /// ("Not this person") for one or more appearances. Two or more declined
  /// together are restored as one GroupFA in Unassigned, matching how they
  /// existed before being auto-assigned; a single face becomes loose (R6).
  Future<List<PersonAppearance>> declineAutoAssignAppearances(
    List<String> appearanceIds,
  ) async {
    final response = await _client.post(
      '/persons/appearances/decline-auto-assign',
      body: DeclineAutoAssignAppearances(appearanceIds: appearanceIds).toJson(),
    );
    final json = _client.decodeMap(response, 'decline-auto-assign');
    return DeclineAutoAssignAppearancesResponse.fromJson(json).appearances;
  }

  /// `POST /persons/appearances/{id}/unconfirm` — restore unconfirmed after
  /// Confirm undo (D12).
  Future<PersonAppearance> tryRestoreUnconfirmedAssignment(
    String appearanceId,
  ) async {
    final response = await _client.post(
      '/persons/appearances/$appearanceId/unconfirm',
    );
    final json = _client.decodeMap(response, 'unconfirm-appearance');
    return PersonAppearance.fromJson(json);
  }

  /// `POST /persons/face-groups/{id}/assign` — promote a GroupFA/GroupFM into
  /// a named Person (GroupP when ≥2 faces). Prior FaceGroup is deleted (R6).
  /// Exactly one of [personId] / [name] is required. Same-photo extras are
  /// returned in [AssignFaceGroupResponse.skippedAppearances].
  Future<AssignFaceGroupResponse> assignFaceGroup(
    String faceGroupId, {
    String? personId,
    String? name,
  }) async {
    assert(
      personId != null || name != null,
      'assignFaceGroup requires personId or name',
    );
    final response = await _client.post(
      '/persons/face-groups/$faceGroupId/assign',
      body: AssignFaceGroup(personId: personId, name: name).toJson(),
    );
    final json = _client.decodeMap(response, 'assign-face-group');
    return AssignFaceGroupResponse.fromJson(json);
  }

  /// `POST /persons/appearances/unassign` — move appearances to Unassigned.
  /// Two or more become GroupFM; a single face becomes loose (R6).
  Future<List<PersonAppearance>> unassignAppearances(
    List<String> appearanceIds,
  ) async {
    final response = await _client.post(
      '/persons/appearances/unassign',
      body: UnassignAppearances(appearanceIds: appearanceIds).toJson(),
    );
    final json = _client.decodeMap(response, 'unassign-appearances');
    return UnassignAppearancesResponse.fromJson(json).appearances;
  }

  /// `POST /persons/appearances/assemble` — ≥2 loose faces → one GroupFM.
  Future<AssembleAppearancesResponse> assembleAppearances(
    List<String> appearanceIds,
  ) async {
    final response = await _client.post(
      '/persons/appearances/assemble',
      body: AssembleAppearances(appearanceIds: appearanceIds).toJson(),
    );
    final json = _client.decodeMap(response, 'assemble-appearances');
    return AssembleAppearancesResponse.fromJson(json);
  }

  /// `POST /persons/exclusions/assemble` — ≥2 loose exclusions → one GroupFM.
  Future<AssembleExclusionsResponse> assembleExclusions(
    List<String> exclusionIds,
  ) async {
    final response = await _client.post(
      '/persons/exclusions/assemble',
      body: AssembleExclusions(exclusionIds: exclusionIds).toJson(),
    );
    final json = _client.decodeMap(response, 'assemble-exclusions');
    return AssembleExclusionsResponse.fromJson(json);
  }

  /// `POST /persons/face-groups/{id}/ungroup` — dissolve GroupFM → loose faces.
  Future<UngroupFaceGroupResponse> ungroupFaceGroup(String faceGroupId) async {
    final response = await _client.post(
      '/persons/face-groups/$faceGroupId/ungroup',
    );
    final json = _client.decodeMap(response, 'ungroup-face-group');
    return UngroupFaceGroupResponse.fromJson(json);
  }

  /// `GET /persons/appearances/unassigned` — Unassigned tray (R1: no embeddings).
  Future<UnassignedAppearancesPage> listUnassignedAppearances({
    int limit = 100,
    int offset = 0,
  }) async {
    final response = await _client.get(
      '/persons/appearances/unassigned',
      query: {'limit': '$limit', 'offset': '$offset'},
    );
    final json = _client.decodeMap(response, 'unassigned-appearances');
    return UnassignedAppearancesPage.fromJson(json);
  }

  /// `GET /persons/appearances/assigned` — Assigned tray overview (R1: no embeddings).
  Future<AssignedAppearancesPage> listAssignedAppearances({
    int limit = 100,
    int offset = 0,
  }) async {
    final response = await _client.get(
      '/persons/appearances/assigned',
      query: {'limit': '$limit', 'offset': '$offset'},
    );
    final json = _client.decodeMap(response, 'assigned-appearances');
    return AssignedAppearancesPage.fromJson(json);
  }

  /// `GET /persons/exclusions` — Excluded tray across all items.
  Future<AccountWhoExclusionsPage> listAccountWhoExclusions({
    int limit = 100,
    int offset = 0,
  }) async {
    final response = await _client.get(
      '/persons/exclusions',
      query: {'limit': '$limit', 'offset': '$offset'},
    );
    final json = _client.decodeMap(response, 'account-exclusions');
    return AccountWhoExclusionsPage.fromJson(json);
  }

  /// `DELETE /persons/{id}` — dissolve person; appearances become unassigned (R6).
  Future<void> deletePerson(String personId) async {
    await _client.delete('/persons/$personId');
  }

  /// `POST /persons/{id}/merge` — move every appearance onto [targetPersonId],
  /// then delete this person (R6). Does not unassign faces.
  Future<PersonDetail> mergePerson(
    String personId,
    String targetPersonId,
  ) async {
    final response = await _client.post(
      '/persons/$personId/merge',
      body: MergePerson(targetPersonId: targetPersonId).toJson(),
    );
    final json = _client.decodeMap(response, 'merge-person');
    return PersonDetail.fromJson(json);
  }
}

/// Server tray GETs cap at 500 rows; Faces still filters client-side by
/// folder, so one page can hide in-folder faces. Walk [offset] until a short
/// page (or [kFacesTrayFetchMaxPages]) so the folder filter sees the full set.
const kFacesTrayFetchPageSize = 500;
const kFacesTrayFetchMaxPages = 40;

/// Page size actually requested: the smaller of the caller's page, the
/// built-in 500, and the server tray max from `GET /limits`.
int facesTrayRequestLimit({
  required int pageSize,
  required int serverMax,
}) {
  final ceiling = serverMax < kFacesTrayFetchPageSize
      ? serverMax
      : kFacesTrayFetchPageSize;
  final limit = pageSize < ceiling ? pageSize : ceiling;
  return limit < 1 ? 1 : limit;
}

extension PersonsRepositoryTrayPages on PersonsRepository {
  Future<List<PersonAppearance>> listAllUnassignedAppearances({
    int pageSize = kFacesTrayFetchPageSize,
    int serverMax = kFacesTrayFetchPageSize,
  }) async {
    final limit = facesTrayRequestLimit(
      pageSize: pageSize,
      serverMax: serverMax,
    );
    final all = <PersonAppearance>[];
    var offset = 0;
    for (var i = 0; i < kFacesTrayFetchMaxPages; i++) {
      final page = await listUnassignedAppearances(
        limit: limit,
        offset: offset,
      );
      all.addAll(page.appearances);
      if (page.appearances.length < page.limit) break;
      offset += page.limit;
    }
    return all;
  }

  Future<List<PersonAppearance>> listAllAssignedAppearances({
    int pageSize = kFacesTrayFetchPageSize,
    int serverMax = kFacesTrayFetchPageSize,
  }) async {
    final limit = facesTrayRequestLimit(
      pageSize: pageSize,
      serverMax: serverMax,
    );
    final all = <PersonAppearance>[];
    var offset = 0;
    for (var i = 0; i < kFacesTrayFetchMaxPages; i++) {
      final page = await listAssignedAppearances(
        limit: limit,
        offset: offset,
      );
      all.addAll(page.appearances);
      if (page.appearances.length < page.limit) break;
      offset += page.limit;
    }
    return all;
  }

  Future<List<WhoExclusion>> listAllAccountWhoExclusions({
    int pageSize = kFacesTrayFetchPageSize,
    int serverMax = kFacesTrayFetchPageSize,
  }) async {
    final limit = facesTrayRequestLimit(
      pageSize: pageSize,
      serverMax: serverMax,
    );
    final all = <WhoExclusion>[];
    var offset = 0;
    for (var i = 0; i < kFacesTrayFetchMaxPages; i++) {
      final page = await listAccountWhoExclusions(
        limit: limit,
        offset: offset,
      );
      all.addAll(page.exclusions);
      if (page.exclusions.length < page.limit) break;
      offset += page.limit;
    }
    return all;
  }

  Future<PersonAppearance?> findUnassignedAppearanceByTagId(String tagId) async {
    var offset = 0;
    for (var i = 0; i < kFacesTrayFetchMaxPages; i++) {
      final page = await listUnassignedAppearances(
        limit: kFacesTrayFetchPageSize,
        offset: offset,
      );
      for (final a in page.appearances) {
        if (a.tagId == tagId) return a;
      }
      if (page.appearances.length < page.limit) return null;
      offset += page.limit;
    }
    return null;
  }

  Future<PersonAppearance?> findAssignedAppearanceByTagId(String tagId) async {
    var offset = 0;
    for (var i = 0; i < kFacesTrayFetchMaxPages; i++) {
      final page = await listAssignedAppearances(
        limit: kFacesTrayFetchPageSize,
        offset: offset,
      );
      for (final a in page.appearances) {
        if (a.tagId == tagId) return a;
      }
      if (page.appearances.length < page.limit) return null;
      offset += page.limit;
    }
    return null;
  }

  Future<WhoExclusion?> findExclusionByCreatedFromTagId(String tagId) async {
    var offset = 0;
    for (var i = 0; i < kFacesTrayFetchMaxPages; i++) {
      final page = await listAccountWhoExclusions(
        limit: kFacesTrayFetchPageSize,
        offset: offset,
      );
      for (final e in page.exclusions) {
        if (e.createdFromTagId == tagId) return e;
      }
      if (page.exclusions.length < page.limit) return null;
      offset += page.limit;
    }
    return null;
  }
}
