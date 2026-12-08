// GENERATED — do not edit by hand.
// Regenerate via tool/gen_contract.dart (mac/102_codegen.sh · win/102_codegen.ps1).
// Single source of truth: @tagkin/contract OpenAPI (R2).
// ignore_for_file: type=lint

class Account {
  const Account({
    required this.id,
    this.email,
    required this.createdAt,
    this.clientSupport,
  });

  final String id;
  final String? email;
  final String createdAt;
  final ClientSupport? clientSupport;

  factory Account.fromJson(Map<String, dynamic> json) => Account(
        id: json['id'] as String,
        email: json['email'] == null ? null : json['email'] as String,
        createdAt: json['createdAt'] as String,
        clientSupport: json['clientSupport'] == null ? null : ClientSupport.fromJson(json['clientSupport'] as Map<String, dynamic>),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['id'] = id;
    if (email != null) json['email'] = email;
    json['createdAt'] = createdAt;
    if (clientSupport != null) json['clientSupport'] = clientSupport?.toJson();
    return json;
  }
}

class AccountWhoExclusionsPage {
  const AccountWhoExclusionsPage({
    required this.exclusions,
    required this.limit,
    required this.offset,
  });

  final List<WhoExclusion> exclusions;
  final int limit;
  final int offset;

  factory AccountWhoExclusionsPage.fromJson(Map<String, dynamic> json) => AccountWhoExclusionsPage(
        exclusions: (json['exclusions'] as List<dynamic>).map((e) => WhoExclusion.fromJson(e as Map<String, dynamic>)).toList(),
        limit: (json['limit'] as num).toInt(),
        offset: (json['offset'] as num).toInt(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['exclusions'] = exclusions.map((e) => e.toJson()).toList();
    json['limit'] = limit;
    json['offset'] = offset;
    return json;
  }
}

class AddTag {
  const AddTag({
    required this.dimension,
    required this.value,
    this.keyPeriodId,
    this.placeKind,
    this.personId,
  });

  final String dimension;
  final String value;
  final String? keyPeriodId;
  final PlaceKind? placeKind;
  final String? personId;

  factory AddTag.fromJson(Map<String, dynamic> json) => AddTag(
        dimension: json['dimension'] as String,
        value: json['value'] as String,
        keyPeriodId: json['keyPeriodId'] == null ? null : json['keyPeriodId'] as String,
        placeKind: json['placeKind'] == null ? null : PlaceKind.fromWire(json['placeKind'] as String),
        personId: json['personId'] == null ? null : json['personId'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['dimension'] = dimension;
    json['value'] = value;
    if (keyPeriodId != null) json['keyPeriodId'] = keyPeriodId;
    if (placeKind != null) json['placeKind'] = placeKind?.wire;
    if (personId != null) json['personId'] = personId;
    return json;
  }
}

enum AnalysisRefState {
  pending('pending'),
  ready('ready'),
  expired('expired'),
  deleted('deleted'),
  unavailable('unavailable');

  const AnalysisRefState(this.wire);

  final String wire;

  static AnalysisRefState fromWire(String value) {
    for (final e in values) {
      if (e.wire == value) return e;
    }
    throw FormatException('Unknown AnalysisRefState: $value');
  }

  @override
  String toString() => wire;
}

class AnalyzeResultResponse {
  const AnalyzeResultResponse({
    required this.item,
    required this.tagIds,
    required this.provider,
    required this.modelId,
    required this.escalated,
  });

  final Item item;
  final List<String> tagIds;
  final String provider;
  final String modelId;
  final bool escalated;

  factory AnalyzeResultResponse.fromJson(Map<String, dynamic> json) => AnalyzeResultResponse(
        item: Item.fromJson(json['item'] as Map<String, dynamic>),
        tagIds: (json['tagIds'] as List<dynamic>).map((e) => e as String).toList(),
        provider: json['provider'] as String,
        modelId: json['modelId'] as String,
        escalated: json['escalated'] as bool,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['item'] = item.toJson();
    json['tagIds'] = tagIds.map((e) => e).toList();
    json['provider'] = provider;
    json['modelId'] = modelId;
    json['escalated'] = escalated;
    return json;
  }
}

class ApiLimits {
  const ApiLimits({
    required this.maxFramesPerItem,
    required this.facesTrayPageLimitMax,
    required this.autoConfirmMinConfidencePercentMin,
    required this.autoConfirmMinConfidencePercentMax,
  });

  final int maxFramesPerItem;
  final int facesTrayPageLimitMax;
  final int autoConfirmMinConfidencePercentMin;
  final int autoConfirmMinConfidencePercentMax;

  factory ApiLimits.fromJson(Map<String, dynamic> json) => ApiLimits(
        maxFramesPerItem: (json['maxFramesPerItem'] as num).toInt(),
        facesTrayPageLimitMax: (json['facesTrayPageLimitMax'] as num).toInt(),
        autoConfirmMinConfidencePercentMin: (json['autoConfirmMinConfidencePercentMin'] as num).toInt(),
        autoConfirmMinConfidencePercentMax: (json['autoConfirmMinConfidencePercentMax'] as num).toInt(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['maxFramesPerItem'] = maxFramesPerItem;
    json['facesTrayPageLimitMax'] = facesTrayPageLimitMax;
    json['autoConfirmMinConfidencePercentMin'] = autoConfirmMinConfidencePercentMin;
    json['autoConfirmMinConfidencePercentMax'] = autoConfirmMinConfidencePercentMax;
    return json;
  }
}

class AssembleAppearances {
  const AssembleAppearances({
    required this.appearanceIds,
  });

  final List<String> appearanceIds;

  factory AssembleAppearances.fromJson(Map<String, dynamic> json) => AssembleAppearances(
        appearanceIds: (json['appearanceIds'] as List<dynamic>).map((e) => e as String).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['appearanceIds'] = appearanceIds.map((e) => e).toList();
    return json;
  }
}

class AssembleAppearancesResponse {
  const AssembleAppearancesResponse({
    required this.faceGroupId,
    required this.appearances,
  });

  final String faceGroupId;
  final List<PersonAppearance> appearances;

  factory AssembleAppearancesResponse.fromJson(Map<String, dynamic> json) => AssembleAppearancesResponse(
        faceGroupId: json['faceGroupId'] as String,
        appearances: (json['appearances'] as List<dynamic>).map((e) => PersonAppearance.fromJson(e as Map<String, dynamic>)).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['faceGroupId'] = faceGroupId;
    json['appearances'] = appearances.map((e) => e.toJson()).toList();
    return json;
  }
}

class AssembleExclusions {
  const AssembleExclusions({
    required this.exclusionIds,
  });

  final List<String> exclusionIds;

  factory AssembleExclusions.fromJson(Map<String, dynamic> json) => AssembleExclusions(
        exclusionIds: (json['exclusionIds'] as List<dynamic>).map((e) => e as String).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['exclusionIds'] = exclusionIds.map((e) => e).toList();
    return json;
  }
}

class AssembleExclusionsResponse {
  const AssembleExclusionsResponse({
    required this.faceGroupId,
    required this.exclusions,
  });

  final String faceGroupId;
  final List<WhoExclusion> exclusions;

  factory AssembleExclusionsResponse.fromJson(Map<String, dynamic> json) => AssembleExclusionsResponse(
        faceGroupId: json['faceGroupId'] as String,
        exclusions: (json['exclusions'] as List<dynamic>).map((e) => WhoExclusion.fromJson(e as Map<String, dynamic>)).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['faceGroupId'] = faceGroupId;
    json['exclusions'] = exclusions.map((e) => e.toJson()).toList();
    return json;
  }
}

class AssignFaceGroup {
  const AssignFaceGroup({
    this.personId,
    this.name,
  });

  final String? personId;
  final String? name;

  factory AssignFaceGroup.fromJson(Map<String, dynamic> json) => AssignFaceGroup(
        personId: json['personId'] == null ? null : json['personId'] as String,
        name: json['name'] == null ? null : json['name'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    if (personId != null) json['personId'] = personId;
    if (name != null) json['name'] = name;
    return json;
  }
}

class AssignFaceGroupResponse {
  const AssignFaceGroupResponse({
    required this.person,
    required this.skippedAppearances,
  });

  final PersonDetail person;
  final List<PersonAppearance> skippedAppearances;

  factory AssignFaceGroupResponse.fromJson(Map<String, dynamic> json) => AssignFaceGroupResponse(
        person: PersonDetail.fromJson(json['person'] as Map<String, dynamic>),
        skippedAppearances: (json['skippedAppearances'] as List<dynamic>).map((e) => PersonAppearance.fromJson(e as Map<String, dynamic>)).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['person'] = person.toJson();
    json['skippedAppearances'] = skippedAppearances.map((e) => e.toJson()).toList();
    return json;
  }
}

class AssignPerson {
  const AssignPerson({
    this.personId,
    this.name,
    this.tagId,
    this.propagateAlike,
  });

  final String? personId;
  final String? name;
  final String? tagId;
  final bool? propagateAlike;

  factory AssignPerson.fromJson(Map<String, dynamic> json) => AssignPerson(
        personId: json['personId'] == null ? null : json['personId'] as String,
        name: json['name'] == null ? null : json['name'] as String,
        tagId: json['tagId'] == null ? null : json['tagId'] as String,
        propagateAlike: json['propagateAlike'] == null ? null : json['propagateAlike'] as bool,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    if (personId != null) json['personId'] = personId;
    if (name != null) json['name'] = name;
    if (tagId != null) json['tagId'] = tagId;
    if (propagateAlike != null) json['propagateAlike'] = propagateAlike;
    return json;
  }
}

class AssignPersonResponse {
  const AssignPersonResponse({
    required this.appearance,
    required this.alsoMoved,
  });

  final PersonAppearance appearance;
  final List<PersonAppearance> alsoMoved;

  factory AssignPersonResponse.fromJson(Map<String, dynamic> json) => AssignPersonResponse(
        appearance: PersonAppearance.fromJson(json['appearance'] as Map<String, dynamic>),
        alsoMoved: (json['alsoMoved'] as List<dynamic>).map((e) => PersonAppearance.fromJson(e as Map<String, dynamic>)).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['appearance'] = appearance.toJson();
    json['alsoMoved'] = alsoMoved.map((e) => e.toJson()).toList();
    return json;
  }
}

class AssignedAppearancesPage {
  const AssignedAppearancesPage({
    required this.appearances,
    required this.limit,
    required this.offset,
  });

  final List<PersonAppearance> appearances;
  final int limit;
  final int offset;

  factory AssignedAppearancesPage.fromJson(Map<String, dynamic> json) => AssignedAppearancesPage(
        appearances: (json['appearances'] as List<dynamic>).map((e) => PersonAppearance.fromJson(e as Map<String, dynamic>)).toList(),
        limit: (json['limit'] as num).toInt(),
        offset: (json['offset'] as num).toInt(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['appearances'] = appearances.map((e) => e.toJson()).toList();
    json['limit'] = limit;
    json['offset'] = offset;
    return json;
  }
}

class AuthBootstrap {
  const AuthBootstrap({
    required this.providerId,
    this.clerk,
    this.firebase,
  });

  final String providerId;
  final AuthBootstrapClerk? clerk;
  final AuthBootstrapFirebase? firebase;

  factory AuthBootstrap.fromJson(Map<String, dynamic> json) => AuthBootstrap(
        providerId: json['providerId'] as String,
        clerk: json['clerk'] == null ? null : AuthBootstrapClerk.fromJson(json['clerk'] as Map<String, dynamic>),
        firebase: json['firebase'] == null ? null : AuthBootstrapFirebase.fromJson(json['firebase'] as Map<String, dynamic>),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['providerId'] = providerId;
    if (clerk != null) json['clerk'] = clerk?.toJson();
    if (firebase != null) json['firebase'] = firebase?.toJson();
    return json;
  }
}

class AuthBootstrapClerk {
  const AuthBootstrapClerk({
    required this.publishableKey,
  });

  final String publishableKey;

  factory AuthBootstrapClerk.fromJson(Map<String, dynamic> json) => AuthBootstrapClerk(
        publishableKey: json['publishableKey'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['publishableKey'] = publishableKey;
    return json;
  }
}

class AuthBootstrapFirebase {
  const AuthBootstrapFirebase({
    required this.apiKey,
    required this.authDomain,
    required this.projectId,
    this.googleClientId,
  });

  final String apiKey;
  final String authDomain;
  final String projectId;
  final String? googleClientId;

  factory AuthBootstrapFirebase.fromJson(Map<String, dynamic> json) => AuthBootstrapFirebase(
        apiKey: json['apiKey'] as String,
        authDomain: json['authDomain'] as String,
        projectId: json['projectId'] as String,
        googleClientId: json['googleClientId'] == null ? null : json['googleClientId'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['apiKey'] = apiKey;
    json['authDomain'] = authDomain;
    json['projectId'] = projectId;
    if (googleClientId != null) json['googleClientId'] = googleClientId;
    return json;
  }
}

class CancelItemResponse {
  const CancelItemResponse({
    required this.item,
    this.job,
  });

  final Item item;
  final Job? job;

  factory CancelItemResponse.fromJson(Map<String, dynamic> json) => CancelItemResponse(
        item: Item.fromJson(json['item'] as Map<String, dynamic>),
        job: json['job'] == null ? null : Job.fromJson(json['job'] as Map<String, dynamic>),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['item'] = item.toJson();
    if (job != null) json['job'] = job?.toJson();
    return json;
  }
}

class CapturedAtMutationResult {
  const CapturedAtMutationResult({
    required this.item,
    required this.correction,
  });

  final Item item;
  final Correction correction;

  factory CapturedAtMutationResult.fromJson(Map<String, dynamic> json) => CapturedAtMutationResult(
        item: Item.fromJson(json['item'] as Map<String, dynamic>),
        correction: Correction.fromJson(json['correction'] as Map<String, dynamic>),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['item'] = item.toJson();
    json['correction'] = correction.toJson();
    return json;
  }
}

class ClientSupport {
  const ClientSupport({
    required this.status,
    this.minVersion,
    this.latestVersion,
    this.downloadUrl,
  });

  final ClientSupportStatus status;
  final String? minVersion;
  final String? latestVersion;
  final String? downloadUrl;

  factory ClientSupport.fromJson(Map<String, dynamic> json) => ClientSupport(
        status: ClientSupportStatus.fromWire(json['status'] as String),
        minVersion: json['minVersion'] == null ? null : json['minVersion'] as String,
        latestVersion: json['latestVersion'] == null ? null : json['latestVersion'] as String,
        downloadUrl: json['downloadUrl'] == null ? null : json['downloadUrl'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['status'] = status.wire;
    if (minVersion != null) json['minVersion'] = minVersion;
    if (latestVersion != null) json['latestVersion'] = latestVersion;
    if (downloadUrl != null) json['downloadUrl'] = downloadUrl;
    return json;
  }
}

enum ClientSupportStatus {
  ok('ok'),
  warn('warn'),
  blocked('blocked');

  const ClientSupportStatus(this.wire);

  final String wire;

  static ClientSupportStatus fromWire(String value) {
    for (final e in values) {
      if (e.wire == value) return e;
    }
    throw FormatException('Unknown ClientSupportStatus: $value');
  }

  @override
  String toString() => wire;
}

class Comment {
  const Comment({
    required this.id,
    this.itemId,
    this.keyPeriodId,
    required this.authorUserId,
    required this.body,
    this.deletedAt,
    required this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String? itemId;
  final String? keyPeriodId;
  final String authorUserId;
  final String body;
  final String? deletedAt;
  final String createdAt;
  final String? updatedAt;

  factory Comment.fromJson(Map<String, dynamic> json) => Comment(
        id: json['id'] as String,
        itemId: json['itemId'] == null ? null : json['itemId'] as String,
        keyPeriodId: json['keyPeriodId'] == null ? null : json['keyPeriodId'] as String,
        authorUserId: json['authorUserId'] as String,
        body: json['body'] as String,
        deletedAt: json['deletedAt'] == null ? null : json['deletedAt'] as String,
        createdAt: json['createdAt'] as String,
        updatedAt: json['updatedAt'] == null ? null : json['updatedAt'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['id'] = id;
    if (itemId != null) json['itemId'] = itemId;
    if (keyPeriodId != null) json['keyPeriodId'] = keyPeriodId;
    json['authorUserId'] = authorUserId;
    json['body'] = body;
    if (deletedAt != null) json['deletedAt'] = deletedAt;
    json['createdAt'] = createdAt;
    if (updatedAt != null) json['updatedAt'] = updatedAt;
    return json;
  }
}

class CorrectCapturedAt {
  const CorrectCapturedAt({
    this.capturedAt,
  });

  final String? capturedAt;

  factory CorrectCapturedAt.fromJson(Map<String, dynamic> json) => CorrectCapturedAt(
        capturedAt: json['capturedAt'] == null ? null : json['capturedAt'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    if (capturedAt != null) json['capturedAt'] = capturedAt;
    return json;
  }
}

class CorrectKeyPeriodBounds {
  const CorrectKeyPeriodBounds({
    required this.startMs,
    required this.endMs,
  });

  final int startMs;
  final int endMs;

  factory CorrectKeyPeriodBounds.fromJson(Map<String, dynamic> json) => CorrectKeyPeriodBounds(
        startMs: (json['startMs'] as num).toInt(),
        endMs: (json['endMs'] as num).toInt(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['startMs'] = startMs;
    json['endMs'] = endMs;
    return json;
  }
}

class Correction {
  const Correction({
    required this.id,
    required this.targetType,
    required this.targetId,
    this.previousValue,
    this.newValue,
    required this.source,
    required this.createdAt,
  });

  final String id;
  final String targetType;
  final String targetId;
  final Object? previousValue;
  final Object? newValue;
  final KnowledgeSource source;
  final String createdAt;

  factory Correction.fromJson(Map<String, dynamic> json) => Correction(
        id: json['id'] as String,
        targetType: json['targetType'] as String,
        targetId: json['targetId'] as String,
        previousValue: json['previousValue'] == null ? null : json['previousValue'],
        newValue: json['newValue'] == null ? null : json['newValue'],
        source: KnowledgeSource.fromWire(json['source'] as String),
        createdAt: json['createdAt'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['id'] = id;
    json['targetType'] = targetType;
    json['targetId'] = targetId;
    if (previousValue != null) json['previousValue'] = previousValue;
    if (newValue != null) json['newValue'] = newValue;
    json['source'] = source.wire;
    json['createdAt'] = createdAt;
    return json;
  }
}

class CreateComment {
  const CreateComment({
    required this.body,
  });

  final String body;

  factory CreateComment.fromJson(Map<String, dynamic> json) => CreateComment(
        body: json['body'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['body'] = body;
    return json;
  }
}

class CreateItem {
  const CreateItem({
    required this.type,
    required this.sourceType,
    this.sourceRef,
    this.contentHash,
    this.capturedAt,
  });

  final ItemType type;
  final SourceType sourceType;
  final String? sourceRef;
  final String? contentHash;
  final String? capturedAt;

  factory CreateItem.fromJson(Map<String, dynamic> json) => CreateItem(
        type: ItemType.fromWire(json['type'] as String),
        sourceType: SourceType.fromWire(json['sourceType'] as String),
        sourceRef: json['sourceRef'] == null ? null : json['sourceRef'] as String,
        contentHash: json['contentHash'] == null ? null : json['contentHash'] as String,
        capturedAt: json['capturedAt'] == null ? null : json['capturedAt'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['type'] = type.wire;
    json['sourceType'] = sourceType.wire;
    if (sourceRef != null) json['sourceRef'] = sourceRef;
    if (contentHash != null) json['contentHash'] = contentHash;
    if (capturedAt != null) json['capturedAt'] = capturedAt;
    return json;
  }
}

class CreateUploadGrant {
  const CreateUploadGrant({
    required this.mimeType,
  });

  final String mimeType;

  factory CreateUploadGrant.fromJson(Map<String, dynamic> json) => CreateUploadGrant(
        mimeType: json['mimeType'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['mimeType'] = mimeType;
    return json;
  }
}

class CreateWhoExclusionRequest {
  const CreateWhoExclusionRequest({
    required this.tagId,
  });

  final String tagId;

  factory CreateWhoExclusionRequest.fromJson(Map<String, dynamic> json) => CreateWhoExclusionRequest(
        tagId: json['tagId'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['tagId'] = tagId;
    return json;
  }
}

class CreateWhoExclusionResult {
  const CreateWhoExclusionResult({
    required this.exclusion,
    required this.removedTagId,
  });

  final WhoExclusion exclusion;
  final String removedTagId;

  factory CreateWhoExclusionResult.fromJson(Map<String, dynamic> json) => CreateWhoExclusionResult(
        exclusion: WhoExclusion.fromJson(json['exclusion'] as Map<String, dynamic>),
        removedTagId: json['removedTagId'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['exclusion'] = exclusion.toJson();
    json['removedTagId'] = removedTagId;
    return json;
  }
}

class CreditLot {
  const CreditLot({
    required this.expiresAt,
    required this.remainingCredits,
  });

  final String expiresAt;
  final int remainingCredits;

  factory CreditLot.fromJson(Map<String, dynamic> json) => CreditLot(
        expiresAt: json['expiresAt'] as String,
        remainingCredits: (json['remainingCredits'] as num).toInt(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['expiresAt'] = expiresAt;
    json['remainingCredits'] = remainingCredits;
    return json;
  }
}

class CreditLotList {
  const CreditLotList({
    required this.creditExpiryDays,
    required this.lots,
  });

  final int creditExpiryDays;
  final List<CreditLot> lots;

  factory CreditLotList.fromJson(Map<String, dynamic> json) => CreditLotList(
        creditExpiryDays: (json['creditExpiryDays'] as num).toInt(),
        lots: (json['lots'] as List<dynamic>).map((e) => CreditLot.fromJson(e as Map<String, dynamic>)).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['creditExpiryDays'] = creditExpiryDays;
    json['lots'] = lots.map((e) => e.toJson()).toList();
    return json;
  }
}

class CreditPackOffer {
  const CreditPackOffer({
    required this.packId,
    required this.priceUsdCents,
    required this.credits,
    required this.debtCreditsToClear,
    required this.netCredits,
  });

  final String packId;
  final int priceUsdCents;
  final int credits;
  final int debtCreditsToClear;
  final int netCredits;

  factory CreditPackOffer.fromJson(Map<String, dynamic> json) => CreditPackOffer(
        packId: json['packId'] as String,
        priceUsdCents: (json['priceUsdCents'] as num).toInt(),
        credits: (json['credits'] as num).toInt(),
        debtCreditsToClear: (json['debtCreditsToClear'] as num).toInt(),
        netCredits: (json['netCredits'] as num).toInt(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['packId'] = packId;
    json['priceUsdCents'] = priceUsdCents;
    json['credits'] = credits;
    json['debtCreditsToClear'] = debtCreditsToClear;
    json['netCredits'] = netCredits;
    return json;
  }
}

class CreditPackOfferList {
  const CreditPackOfferList({
    required this.packs,
  });

  final List<CreditPackOffer> packs;

  factory CreditPackOfferList.fromJson(Map<String, dynamic> json) => CreditPackOfferList(
        packs: (json['packs'] as List<dynamic>).map((e) => CreditPackOffer.fromJson(e as Map<String, dynamic>)).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['packs'] = packs.map((e) => e.toJson()).toList();
    return json;
  }
}

class CreditPurchaseCreate {
  const CreditPurchaseCreate({
    required this.packId,
  });

  final String packId;

  factory CreditPurchaseCreate.fromJson(Map<String, dynamic> json) => CreditPurchaseCreate(
        packId: json['packId'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['packId'] = packId;
    return json;
  }
}

enum CreditPurchaseStatus {
  pending('pending'),
  paid('paid'),
  expired('expired'),
  partiallyrefunded('partiallyRefunded'),
  refunded('refunded');

  const CreditPurchaseStatus(this.wire);

  final String wire;

  static CreditPurchaseStatus fromWire(String value) {
    for (final e in values) {
      if (e.wire == value) return e;
    }
    throw FormatException('Unknown CreditPurchaseStatus: $value');
  }

  @override
  String toString() => wire;
}

class CreditPurchaseView {
  const CreditPurchaseView({
    required this.purchaseId,
    required this.status,
    required this.packId,
    required this.priceUsdCents,
    required this.currency,
    required this.credits,
    required this.maxDebtCreditsToClear,
    required this.quotedNetCredits,
    this.checkoutUrl,
    required this.remainingCredits,
  });

  final String purchaseId;
  final CreditPurchaseStatus status;
  final String packId;
  final int priceUsdCents;
  final String currency;
  final int credits;
  final int maxDebtCreditsToClear;
  final int quotedNetCredits;
  final String? checkoutUrl;
  final int remainingCredits;

  factory CreditPurchaseView.fromJson(Map<String, dynamic> json) => CreditPurchaseView(
        purchaseId: json['purchaseId'] as String,
        status: CreditPurchaseStatus.fromWire(json['status'] as String),
        packId: json['packId'] as String,
        priceUsdCents: (json['priceUsdCents'] as num).toInt(),
        currency: json['currency'] as String,
        credits: (json['credits'] as num).toInt(),
        maxDebtCreditsToClear: (json['maxDebtCreditsToClear'] as num).toInt(),
        quotedNetCredits: (json['quotedNetCredits'] as num).toInt(),
        checkoutUrl: json['checkoutUrl'] == null ? null : json['checkoutUrl'] as String,
        remainingCredits: (json['remainingCredits'] as num).toInt(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['purchaseId'] = purchaseId;
    json['status'] = status.wire;
    json['packId'] = packId;
    json['priceUsdCents'] = priceUsdCents;
    json['currency'] = currency;
    json['credits'] = credits;
    json['maxDebtCreditsToClear'] = maxDebtCreditsToClear;
    json['quotedNetCredits'] = quotedNetCredits;
    if (checkoutUrl != null) json['checkoutUrl'] = checkoutUrl;
    json['remainingCredits'] = remainingCredits;
    return json;
  }
}

class DeclineAutoAssignAppearances {
  const DeclineAutoAssignAppearances({
    required this.appearanceIds,
  });

  final List<String> appearanceIds;

  factory DeclineAutoAssignAppearances.fromJson(Map<String, dynamic> json) => DeclineAutoAssignAppearances(
        appearanceIds: (json['appearanceIds'] as List<dynamic>).map((e) => e as String).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['appearanceIds'] = appearanceIds.map((e) => e).toList();
    return json;
  }
}

class DeclineAutoAssignAppearancesResponse {
  const DeclineAutoAssignAppearancesResponse({
    required this.appearances,
  });

  final List<PersonAppearance> appearances;

  factory DeclineAutoAssignAppearancesResponse.fromJson(Map<String, dynamic> json) => DeclineAutoAssignAppearancesResponse(
        appearances: (json['appearances'] as List<dynamic>).map((e) => PersonAppearance.fromJson(e as Map<String, dynamic>)).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['appearances'] = appearances.map((e) => e.toJson()).toList();
    return json;
  }
}

class DeleteMyAccount {
  const DeleteMyAccount({
    required this.confirmEmail,
    required this.requestId,
  });

  final String confirmEmail;
  final String requestId;

  factory DeleteMyAccount.fromJson(Map<String, dynamic> json) => DeleteMyAccount(
        confirmEmail: json['confirmEmail'] as String,
        requestId: json['requestId'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['confirmEmail'] = confirmEmail;
    json['requestId'] = requestId;
    return json;
  }
}

class DeleteMyAccountResult {
  const DeleteMyAccountResult({
    required this.deleted,
    required this.remoteFailed,
  });

  final bool deleted;
  final int remoteFailed;

  factory DeleteMyAccountResult.fromJson(Map<String, dynamic> json) => DeleteMyAccountResult(
        deleted: json['deleted'] as bool,
        remoteFailed: (json['remoteFailed'] as num).toInt(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['deleted'] = deleted;
    json['remoteFailed'] = remoteFailed;
    return json;
  }
}

class EditComment {
  const EditComment({
    required this.body,
  });

  final String body;

  factory EditComment.fromJson(Map<String, dynamic> json) => EditComment(
        body: json['body'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['body'] = body;
    return json;
  }
}

class EditTag {
  const EditTag({
    required this.value,
    this.personId,
  });

  final String value;
  final String? personId;

  factory EditTag.fromJson(Map<String, dynamic> json) => EditTag(
        value: json['value'] as String,
        personId: json['personId'] == null ? null : json['personId'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['value'] = value;
    if (personId != null) json['personId'] = personId;
    return json;
  }
}

class EmailSignInCodeStart {
  const EmailSignInCodeStart({
    required this.emailMasked,
  });

  final String emailMasked;

  factory EmailSignInCodeStart.fromJson(Map<String, dynamic> json) => EmailSignInCodeStart(
        emailMasked: json['emailMasked'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['emailMasked'] = emailMasked;
    return json;
  }
}

class EmailSignInCodeStartRequest {
  const EmailSignInCodeStartRequest({
    required this.email,
  });

  final String email;

  factory EmailSignInCodeStartRequest.fromJson(Map<String, dynamic> json) => EmailSignInCodeStartRequest(
        email: json['email'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['email'] = email;
    return json;
  }
}

class EmailSignInCodeVerifyRequest {
  const EmailSignInCodeVerifyRequest({
    required this.email,
    required this.code,
  });

  final String email;
  final String code;

  factory EmailSignInCodeVerifyRequest.fromJson(Map<String, dynamic> json) => EmailSignInCodeVerifyRequest(
        email: json['email'] as String,
        code: json['code'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['email'] = email;
    json['code'] = code;
    return json;
  }
}

class EmailSignInCodeVerifyResponse {
  const EmailSignInCodeVerifyResponse({
    required this.oobCode,
  });

  final String oobCode;

  factory EmailSignInCodeVerifyResponse.fromJson(Map<String, dynamic> json) => EmailSignInCodeVerifyResponse(
        oobCode: json['oobCode'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['oobCode'] = oobCode;
    return json;
  }
}

class Error {
  const Error({
    required this.code,
    required this.message,
  });

  final String code;
  final String message;

  factory Error.fromJson(Map<String, dynamic> json) => Error(
        code: json['code'] as String,
        message: json['message'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['code'] = code;
    json['message'] = message;
    return json;
  }
}

class EstimateMusicRequest {
  const EstimateMusicRequest({
    required this.durationMs,
  });

  final int durationMs;

  factory EstimateMusicRequest.fromJson(Map<String, dynamic> json) => EstimateMusicRequest(
        durationMs: (json['durationMs'] as num).toInt(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['durationMs'] = durationMs;
    return json;
  }
}

class EstimateMusicResponse {
  const EstimateMusicResponse({
    required this.creditsUsed,
  });

  final int creditsUsed;

  factory EstimateMusicResponse.fromJson(Map<String, dynamic> json) => EstimateMusicResponse(
        creditsUsed: (json['creditsUsed'] as num).toInt(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['creditsUsed'] = creditsUsed;
    return json;
  }
}

enum FaceGroupKind {
  fa('FA'),
  fm('FM');

  const FaceGroupKind(this.wire);

  final String wire;

  static FaceGroupKind fromWire(String value) {
    for (final e in values) {
      if (e.wire == value) return e;
    }
    throw FormatException('Unknown FaceGroupKind: $value');
  }

  @override
  String toString() => wire;
}

class GenerateMusicRequest {
  const GenerateMusicRequest({
    required this.durationMs,
    required this.prompt,
    this.avoidSoundtrackIds,
    this.maxLoops,
  });

  final int durationMs;
  final String prompt;
  final List<String>? avoidSoundtrackIds;
  final int? maxLoops;

  factory GenerateMusicRequest.fromJson(Map<String, dynamic> json) => GenerateMusicRequest(
        durationMs: (json['durationMs'] as num).toInt(),
        prompt: json['prompt'] as String,
        avoidSoundtrackIds: json['avoidSoundtrackIds'] == null ? null : (json['avoidSoundtrackIds'] as List<dynamic>).map((e) => e as String).toList(),
        maxLoops: json['maxLoops'] == null ? null : (json['maxLoops'] as num).toInt(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['durationMs'] = durationMs;
    json['prompt'] = prompt;
    if (avoidSoundtrackIds != null) json['avoidSoundtrackIds'] = avoidSoundtrackIds?.map((e) => e).toList();
    if (maxLoops != null) json['maxLoops'] = maxLoops;
    return json;
  }
}

class GenerateMusicResponse {
  const GenerateMusicResponse({
    required this.audioBase64,
    required this.mimeType,
    required this.generatedMs,
    required this.creditsUsed,
    required this.soundtrackId,
  });

  final String audioBase64;
  final String mimeType;
  final int generatedMs;
  final int creditsUsed;
  final String soundtrackId;

  factory GenerateMusicResponse.fromJson(Map<String, dynamic> json) => GenerateMusicResponse(
        audioBase64: json['audioBase64'] as String,
        mimeType: json['mimeType'] as String,
        generatedMs: (json['generatedMs'] as num).toInt(),
        creditsUsed: (json['creditsUsed'] as num).toInt(),
        soundtrackId: json['soundtrackId'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['audioBase64'] = audioBase64;
    json['mimeType'] = mimeType;
    json['generatedMs'] = generatedMs;
    json['creditsUsed'] = creditsUsed;
    json['soundtrackId'] = soundtrackId;
    return json;
  }
}

class GoogleCodeExchangeRequest {
  const GoogleCodeExchangeRequest({
    required this.code,
    required this.codeVerifier,
    required this.redirectUri,
  });

  final String code;
  final String codeVerifier;
  final String redirectUri;

  factory GoogleCodeExchangeRequest.fromJson(Map<String, dynamic> json) => GoogleCodeExchangeRequest(
        code: json['code'] as String,
        codeVerifier: json['codeVerifier'] as String,
        redirectUri: json['redirectUri'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['code'] = code;
    json['codeVerifier'] = codeVerifier;
    json['redirectUri'] = redirectUri;
    return json;
  }
}

class GoogleCodeExchangeResponse {
  const GoogleCodeExchangeResponse({
    required this.idToken,
  });

  final String idToken;

  factory GoogleCodeExchangeResponse.fromJson(Map<String, dynamic> json) => GoogleCodeExchangeResponse(
        idToken: json['idToken'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['idToken'] = idToken;
    return json;
  }
}

class Health {
  const Health({
    required this.status,
    this.version,
  });

  final String status;
  final String? version;

  factory Health.fromJson(Map<String, dynamic> json) => Health(
        status: json['status'] as String,
        version: json['version'] == null ? null : json['version'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['status'] = status;
    if (version != null) json['version'] = version;
    return json;
  }
}

class Item {
  const Item({
    required this.id,
    required this.type,
    required this.sourceType,
    this.sourceRef,
    this.analysisRef,
    required this.analysisRefState,
    this.contentHash,
    this.perceptualHash,
    this.dedupOfItemId,
    this.capturedAt,
    required this.processingStatus,
    this.processingError,
    this.refusalReason,
    required this.schemaVersion,
    required this.createdAt,
    required this.isHidden,
  });

  final String id;
  final ItemType type;
  final SourceType sourceType;
  final String? sourceRef;
  final String? analysisRef;
  final AnalysisRefState analysisRefState;
  final String? contentHash;
  final String? perceptualHash;
  final String? dedupOfItemId;
  final String? capturedAt;
  final ProcessingStatus processingStatus;
  final String? processingError;
  final RefusalReason? refusalReason;
  final int schemaVersion;
  final String createdAt;
  final bool isHidden;

  factory Item.fromJson(Map<String, dynamic> json) => Item(
        id: json['id'] as String,
        type: ItemType.fromWire(json['type'] as String),
        sourceType: SourceType.fromWire(json['sourceType'] as String),
        sourceRef: json['sourceRef'] == null ? null : json['sourceRef'] as String,
        analysisRef: json['analysisRef'] == null ? null : json['analysisRef'] as String,
        analysisRefState: AnalysisRefState.fromWire(json['analysisRefState'] as String),
        contentHash: json['contentHash'] == null ? null : json['contentHash'] as String,
        perceptualHash: json['perceptualHash'] == null ? null : json['perceptualHash'] as String,
        dedupOfItemId: json['dedupOfItemId'] == null ? null : json['dedupOfItemId'] as String,
        capturedAt: json['capturedAt'] == null ? null : json['capturedAt'] as String,
        processingStatus: ProcessingStatus.fromWire(json['processingStatus'] as String),
        processingError: json['processingError'] == null ? null : json['processingError'] as String,
        refusalReason: json['refusalReason'] == null ? null : RefusalReason.fromWire(json['refusalReason'] as String),
        schemaVersion: (json['schemaVersion'] as num).toInt(),
        createdAt: json['createdAt'] as String,
        isHidden: json['isHidden'] as bool,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['id'] = id;
    json['type'] = type.wire;
    json['sourceType'] = sourceType.wire;
    if (sourceRef != null) json['sourceRef'] = sourceRef;
    if (analysisRef != null) json['analysisRef'] = analysisRef;
    json['analysisRefState'] = analysisRefState.wire;
    if (contentHash != null) json['contentHash'] = contentHash;
    if (perceptualHash != null) json['perceptualHash'] = perceptualHash;
    if (dedupOfItemId != null) json['dedupOfItemId'] = dedupOfItemId;
    if (capturedAt != null) json['capturedAt'] = capturedAt;
    json['processingStatus'] = processingStatus.wire;
    if (processingError != null) json['processingError'] = processingError;
    if (refusalReason != null) json['refusalReason'] = refusalReason?.wire;
    json['schemaVersion'] = schemaVersion;
    json['createdAt'] = createdAt;
    json['isHidden'] = isHidden;
    return json;
  }
}

class ItemKnowledge {
  const ItemKnowledge({
    required this.item,
    required this.tags,
    required this.keyPeriods,
    required this.appearances,
    required this.corrections,
    required this.whoExclusions,
  });

  final Item item;
  final List<Tag> tags;
  final List<KeyPeriodKnowledge> keyPeriods;
  final List<PersonAppearance> appearances;
  final List<Correction> corrections;
  final List<WhoExclusion> whoExclusions;

  factory ItemKnowledge.fromJson(Map<String, dynamic> json) => ItemKnowledge(
        item: Item.fromJson(json['item'] as Map<String, dynamic>),
        tags: (json['tags'] as List<dynamic>).map((e) => Tag.fromJson(e as Map<String, dynamic>)).toList(),
        keyPeriods: (json['keyPeriods'] as List<dynamic>).map((e) => KeyPeriodKnowledge.fromJson(e as Map<String, dynamic>)).toList(),
        appearances: (json['appearances'] as List<dynamic>).map((e) => PersonAppearance.fromJson(e as Map<String, dynamic>)).toList(),
        corrections: (json['corrections'] as List<dynamic>).map((e) => Correction.fromJson(e as Map<String, dynamic>)).toList(),
        whoExclusions: (json['whoExclusions'] as List<dynamic>).map((e) => WhoExclusion.fromJson(e as Map<String, dynamic>)).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['item'] = item.toJson();
    json['tags'] = tags.map((e) => e.toJson()).toList();
    json['keyPeriods'] = keyPeriods.map((e) => e.toJson()).toList();
    json['appearances'] = appearances.map((e) => e.toJson()).toList();
    json['corrections'] = corrections.map((e) => e.toJson()).toList();
    json['whoExclusions'] = whoExclusions.map((e) => e.toJson()).toList();
    return json;
  }
}

class ItemList {
  const ItemList({
    required this.entries,
  });

  final List<ItemListEntry> entries;

  factory ItemList.fromJson(Map<String, dynamic> json) => ItemList(
        entries: (json['entries'] as List<dynamic>).map((e) => ItemListEntry.fromJson(e as Map<String, dynamic>)).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['entries'] = entries.map((e) => e.toJson()).toList();
    return json;
  }
}

class ItemListEntry {
  const ItemListEntry({
    required this.kind,
    required this.itemId,
    this.keyPeriodId,
    this.startMs,
    this.endMs,
    this.when,
    required this.who,
    required this.what,
    required this.where,
  });

  final ItemListEntryKind kind;
  final String itemId;
  final String? keyPeriodId;
  final int? startMs;
  final int? endMs;
  final String? when;
  final List<String> who;
  final List<String> what;
  final List<String> where;

  factory ItemListEntry.fromJson(Map<String, dynamic> json) => ItemListEntry(
        kind: ItemListEntryKind.fromWire(json['kind'] as String),
        itemId: json['itemId'] as String,
        keyPeriodId: json['keyPeriodId'] == null ? null : json['keyPeriodId'] as String,
        startMs: json['startMs'] == null ? null : (json['startMs'] as num).toInt(),
        endMs: json['endMs'] == null ? null : (json['endMs'] as num).toInt(),
        when: json['when'] == null ? null : json['when'] as String,
        who: (json['who'] as List<dynamic>).map((e) => e as String).toList(),
        what: (json['what'] as List<dynamic>).map((e) => e as String).toList(),
        where: (json['where'] as List<dynamic>).map((e) => e as String).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['kind'] = kind.wire;
    json['itemId'] = itemId;
    if (keyPeriodId != null) json['keyPeriodId'] = keyPeriodId;
    if (startMs != null) json['startMs'] = startMs;
    if (endMs != null) json['endMs'] = endMs;
    if (when != null) json['when'] = when;
    json['who'] = who.map((e) => e).toList();
    json['what'] = what.map((e) => e).toList();
    json['where'] = where.map((e) => e).toList();
    return json;
  }
}

enum ItemListEntryKind {
  photo('photo'),
  keyperiod('keyPeriod');

  const ItemListEntryKind(this.wire);

  final String wire;

  static ItemListEntryKind fromWire(String value) {
    for (final e in values) {
      if (e.wire == value) return e;
    }
    throw FormatException('Unknown ItemListEntryKind: $value');
  }

  @override
  String toString() => wire;
}

class ItemListExport {
  const ItemListExport({
    required this.id,
    required this.format,
    required this.photoCount,
    required this.keyPeriodCount,
    required this.outputDurationMs,
    this.encodeWallMs,
  });

  final String id;
  final ItemListExportFormat format;
  final int photoCount;
  final int keyPeriodCount;
  final int outputDurationMs;
  final int? encodeWallMs;

  factory ItemListExport.fromJson(Map<String, dynamic> json) => ItemListExport(
        id: json['id'] as String,
        format: ItemListExportFormat.fromWire(json['format'] as String),
        photoCount: (json['photoCount'] as num).toInt(),
        keyPeriodCount: (json['keyPeriodCount'] as num).toInt(),
        outputDurationMs: (json['outputDurationMs'] as num).toInt(),
        encodeWallMs: json['encodeWallMs'] == null ? null : (json['encodeWallMs'] as num).toInt(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['id'] = id;
    json['format'] = format.wire;
    json['photoCount'] = photoCount;
    json['keyPeriodCount'] = keyPeriodCount;
    json['outputDurationMs'] = outputDurationMs;
    if (encodeWallMs != null) json['encodeWallMs'] = encodeWallMs;
    return json;
  }
}

enum ItemListExportFormat {
  json('json'),
  fcp7xml('fcp7Xml'),
  fcpxml('fcpxml'),
  mp4withmusic('mp4WithMusic'),
  mp4withoutmusic('mp4WithoutMusic');

  const ItemListExportFormat(this.wire);

  final String wire;

  static ItemListExportFormat fromWire(String value) {
    for (final e in values) {
      if (e.wire == value) return e;
    }
    throw FormatException('Unknown ItemListExportFormat: $value');
  }

  @override
  String toString() => wire;
}

class ItemListFacets {
  const ItemListFacets({
    required this.who,
    required this.what,
    required this.where,
  });

  final List<String> who;
  final List<String> what;
  final List<String> where;

  factory ItemListFacets.fromJson(Map<String, dynamic> json) => ItemListFacets(
        who: (json['who'] as List<dynamic>).map((e) => e as String).toList(),
        what: (json['what'] as List<dynamic>).map((e) => e as String).toList(),
        where: (json['where'] as List<dynamic>).map((e) => e as String).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['who'] = who.map((e) => e).toList();
    json['what'] = what.map((e) => e).toList();
    json['where'] = where.map((e) => e).toList();
    return json;
  }
}

class ItemListFilter {
  const ItemListFilter({
    this.who,
    this.what,
    this.where,
    this.whenFrom,
    this.whenTo,
    this.limit,
  });

  final List<String>? who;
  final List<String>? what;
  final List<String>? where;
  final String? whenFrom;
  final String? whenTo;
  final int? limit;

  factory ItemListFilter.fromJson(Map<String, dynamic> json) => ItemListFilter(
        who: json['who'] == null ? null : (json['who'] as List<dynamic>).map((e) => e as String).toList(),
        what: json['what'] == null ? null : (json['what'] as List<dynamic>).map((e) => e as String).toList(),
        where: json['where'] == null ? null : (json['where'] as List<dynamic>).map((e) => e as String).toList(),
        whenFrom: json['whenFrom'] == null ? null : json['whenFrom'] as String,
        whenTo: json['whenTo'] == null ? null : json['whenTo'] as String,
        limit: json['limit'] == null ? null : (json['limit'] as num).toInt(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    if (who != null) json['who'] = who?.map((e) => e).toList();
    if (what != null) json['what'] = what?.map((e) => e).toList();
    if (where != null) json['where'] = where?.map((e) => e).toList();
    if (whenFrom != null) json['whenFrom'] = whenFrom;
    if (whenTo != null) json['whenTo'] = whenTo;
    if (limit != null) json['limit'] = limit;
    return json;
  }
}

enum ItemType {
  photo('photo'),
  video('video');

  const ItemType(this.wire);

  final String wire;

  static ItemType fromWire(String value) {
    for (final e in values) {
      if (e.wire == value) return e;
    }
    throw FormatException('Unknown ItemType: $value');
  }

  @override
  String toString() => wire;
}

class Job {
  const Job({
    required this.id,
    this.itemId,
    required this.kind,
    required this.state,
    required this.attempts,
    required this.pipelineVersion,
    this.errorMessage,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String? itemId;
  final JobKind kind;
  final JobState state;
  final int attempts;
  final int pipelineVersion;
  final String? errorMessage;
  final String createdAt;
  final String updatedAt;

  factory Job.fromJson(Map<String, dynamic> json) => Job(
        id: json['id'] as String,
        itemId: json['itemId'] == null ? null : json['itemId'] as String,
        kind: JobKind.fromWire(json['kind'] as String),
        state: JobState.fromWire(json['state'] as String),
        attempts: (json['attempts'] as num).toInt(),
        pipelineVersion: (json['pipelineVersion'] as num).toInt(),
        errorMessage: json['errorMessage'] == null ? null : json['errorMessage'] as String,
        createdAt: json['createdAt'] as String,
        updatedAt: json['updatedAt'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['id'] = id;
    if (itemId != null) json['itemId'] = itemId;
    json['kind'] = kind.wire;
    json['state'] = state.wire;
    json['attempts'] = attempts;
    json['pipelineVersion'] = pipelineVersion;
    if (errorMessage != null) json['errorMessage'] = errorMessage;
    json['createdAt'] = createdAt;
    json['updatedAt'] = updatedAt;
    return json;
  }
}

enum JobKind {
  analyze('analyze');

  const JobKind(this.wire);

  final String wire;

  static JobKind fromWire(String value) {
    for (final e in values) {
      if (e.wire == value) return e;
    }
    throw FormatException('Unknown JobKind: $value');
  }

  @override
  String toString() => wire;
}

enum JobState {
  queued('queued'),
  awaitingModelAccess('awaiting_model_access'),
  reserved('reserved'),
  processing('processing'),
  pausedForBudget('paused_for_budget'),
  completed('completed'),
  failed('failed'),
  cancelled('cancelled');

  const JobState(this.wire);

  final String wire;

  static JobState fromWire(String value) {
    for (final e in values) {
      if (e.wire == value) return e;
    }
    throw FormatException('Unknown JobState: $value');
  }

  @override
  String toString() => wire;
}

class KeyPeriod {
  const KeyPeriod({
    required this.id,
    required this.itemId,
    required this.startMs,
    required this.endMs,
    this.sampleTimestampMs,
    this.refusalReason,
  });

  final String id;
  final String itemId;
  final int startMs;
  final int endMs;
  final int? sampleTimestampMs;
  final RefusalReason? refusalReason;

  factory KeyPeriod.fromJson(Map<String, dynamic> json) => KeyPeriod(
        id: json['id'] as String,
        itemId: json['itemId'] as String,
        startMs: (json['startMs'] as num).toInt(),
        endMs: (json['endMs'] as num).toInt(),
        sampleTimestampMs: json['sampleTimestampMs'] == null ? null : (json['sampleTimestampMs'] as num).toInt(),
        refusalReason: json['refusalReason'] == null ? null : RefusalReason.fromWire(json['refusalReason'] as String),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['id'] = id;
    json['itemId'] = itemId;
    json['startMs'] = startMs;
    json['endMs'] = endMs;
    if (sampleTimestampMs != null) json['sampleTimestampMs'] = sampleTimestampMs;
    if (refusalReason != null) json['refusalReason'] = refusalReason?.wire;
    return json;
  }
}

class KeyPeriodAnalysisRef {
  const KeyPeriodAnalysisRef({
    required this.keyPeriodId,
    required this.analysisRef,
    this.sampleTimestampMs,
  });

  final String keyPeriodId;
  final String analysisRef;
  final int? sampleTimestampMs;

  factory KeyPeriodAnalysisRef.fromJson(Map<String, dynamic> json) => KeyPeriodAnalysisRef(
        keyPeriodId: json['keyPeriodId'] as String,
        analysisRef: json['analysisRef'] as String,
        sampleTimestampMs: json['sampleTimestampMs'] == null ? null : (json['sampleTimestampMs'] as num).toInt(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['keyPeriodId'] = keyPeriodId;
    json['analysisRef'] = analysisRef;
    if (sampleTimestampMs != null) json['sampleTimestampMs'] = sampleTimestampMs;
    return json;
  }
}

class KeyPeriodKnowledge {
  const KeyPeriodKnowledge({
    required this.id,
    required this.itemId,
    required this.startMs,
    required this.endMs,
    this.sampleTimestampMs,
    this.refusalReason,
    required this.tags,
  });

  final String id;
  final String itemId;
  final int startMs;
  final int endMs;
  final int? sampleTimestampMs;
  final RefusalReason? refusalReason;
  final List<Tag> tags;

  factory KeyPeriodKnowledge.fromJson(Map<String, dynamic> json) => KeyPeriodKnowledge(
        id: json['id'] as String,
        itemId: json['itemId'] as String,
        startMs: (json['startMs'] as num).toInt(),
        endMs: (json['endMs'] as num).toInt(),
        sampleTimestampMs: json['sampleTimestampMs'] == null ? null : (json['sampleTimestampMs'] as num).toInt(),
        refusalReason: json['refusalReason'] == null ? null : RefusalReason.fromWire(json['refusalReason'] as String),
        tags: (json['tags'] as List<dynamic>).map((e) => Tag.fromJson(e as Map<String, dynamic>)).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['id'] = id;
    json['itemId'] = itemId;
    json['startMs'] = startMs;
    json['endMs'] = endMs;
    if (sampleTimestampMs != null) json['sampleTimestampMs'] = sampleTimestampMs;
    if (refusalReason != null) json['refusalReason'] = refusalReason?.wire;
    json['tags'] = tags.map((e) => e.toJson()).toList();
    return json;
  }
}

class KeyPeriodMutationResult {
  const KeyPeriodMutationResult({
    required this.keyPeriod,
    required this.correction,
  });

  final KeyPeriodKnowledge keyPeriod;
  final Correction correction;

  factory KeyPeriodMutationResult.fromJson(Map<String, dynamic> json) => KeyPeriodMutationResult(
        keyPeriod: KeyPeriodKnowledge.fromJson(json['keyPeriod'] as Map<String, dynamic>),
        correction: Correction.fromJson(json['correction'] as Map<String, dynamic>),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['keyPeriod'] = keyPeriod.toJson();
    json['correction'] = correction.toJson();
    return json;
  }
}

class KillSwitchState {
  const KillSwitchState({
    required this.enabled,
    this.reason,
  });

  final bool enabled;
  final String? reason;

  factory KillSwitchState.fromJson(Map<String, dynamic> json) => KillSwitchState(
        enabled: json['enabled'] as bool,
        reason: json['reason'] == null ? null : json['reason'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['enabled'] = enabled;
    if (reason != null) json['reason'] = reason;
    return json;
  }
}

enum KnowledgeSource {
  metadata('metadata'),
  model('model'),
  human('human');

  const KnowledgeSource(this.wire);

  final String wire;

  static KnowledgeSource fromWire(String value) {
    for (final e in values) {
      if (e.wire == value) return e;
    }
    throw FormatException('Unknown KnowledgeSource: $value');
  }

  @override
  String toString() => wire;
}

class LinkPeopleResponse {
  const LinkPeopleResponse({
    required this.appearances,
  });

  final List<PersonAppearance> appearances;

  factory LinkPeopleResponse.fromJson(Map<String, dynamic> json) => LinkPeopleResponse(
        appearances: (json['appearances'] as List<dynamic>).map((e) => PersonAppearance.fromJson(e as Map<String, dynamic>)).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['appearances'] = appearances.map((e) => e.toJson()).toList();
    return json;
  }
}

class MergePerson {
  const MergePerson({
    required this.targetPersonId,
  });

  final String targetPersonId;

  factory MergePerson.fromJson(Map<String, dynamic> json) => MergePerson(
        targetPersonId: json['targetPersonId'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['targetPersonId'] = targetPersonId;
    return json;
  }
}

class Person {
  const Person({
    required this.id,
    required this.name,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String createdAt;

  factory Person.fromJson(Map<String, dynamic> json) => Person(
        id: json['id'] as String,
        name: json['name'] as String,
        createdAt: json['createdAt'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['id'] = id;
    json['name'] = name;
    json['createdAt'] = createdAt;
    return json;
  }
}

class PersonAppearance {
  const PersonAppearance({
    required this.id,
    this.personId,
    this.faceGroupId,
    this.faceGroupKind,
    this.assignmentState,
    this.itemId,
    this.keyPeriodId,
    this.tagId,
    this.region,
    required this.createdAt,
  });

  final String id;
  final String? personId;
  final String? faceGroupId;
  final FaceGroupKind? faceGroupKind;
  final String? assignmentState;
  final String? itemId;
  final String? keyPeriodId;
  final String? tagId;
  final TagRegion? region;
  final String createdAt;

  factory PersonAppearance.fromJson(Map<String, dynamic> json) => PersonAppearance(
        id: json['id'] as String,
        personId: json['personId'] == null ? null : json['personId'] as String,
        faceGroupId: json['faceGroupId'] == null ? null : json['faceGroupId'] as String,
        faceGroupKind: json['faceGroupKind'] == null ? null : FaceGroupKind.fromWire(json['faceGroupKind'] as String),
        assignmentState: json['assignmentState'] == null ? null : json['assignmentState'] as String,
        itemId: json['itemId'] == null ? null : json['itemId'] as String,
        keyPeriodId: json['keyPeriodId'] == null ? null : json['keyPeriodId'] as String,
        tagId: json['tagId'] == null ? null : json['tagId'] as String,
        region: json['region'] == null ? null : TagRegion.fromJson(json['region'] as Map<String, dynamic>),
        createdAt: json['createdAt'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['id'] = id;
    if (personId != null) json['personId'] = personId;
    if (faceGroupId != null) json['faceGroupId'] = faceGroupId;
    if (faceGroupKind != null) json['faceGroupKind'] = faceGroupKind?.wire;
    if (assignmentState != null) json['assignmentState'] = assignmentState;
    if (itemId != null) json['itemId'] = itemId;
    if (keyPeriodId != null) json['keyPeriodId'] = keyPeriodId;
    if (tagId != null) json['tagId'] = tagId;
    if (region != null) json['region'] = region?.toJson();
    json['createdAt'] = createdAt;
    return json;
  }
}

class PersonDetail {
  const PersonDetail({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.appearances,
  });

  final String id;
  final String name;
  final String createdAt;
  final List<PersonAppearance> appearances;

  factory PersonDetail.fromJson(Map<String, dynamic> json) => PersonDetail(
        id: json['id'] as String,
        name: json['name'] as String,
        createdAt: json['createdAt'] as String,
        appearances: (json['appearances'] as List<dynamic>).map((e) => PersonAppearance.fromJson(e as Map<String, dynamic>)).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['id'] = id;
    json['name'] = name;
    json['createdAt'] = createdAt;
    json['appearances'] = appearances.map((e) => e.toJson()).toList();
    return json;
  }
}

enum PlaceKind {
  city('city'),
  scene('scene');

  const PlaceKind(this.wire);

  final String wire;

  static PlaceKind fromWire(String value) {
    for (final e in values) {
      if (e.wire == value) return e;
    }
    throw FormatException('Unknown PlaceKind: $value');
  }

  @override
  String toString() => wire;
}

class PrePassAppearanceInput {
  const PrePassAppearanceInput({
    this.keyPeriodIndex,
    required this.embedding,
    required this.embeddingModelId,
  });

  final int? keyPeriodIndex;
  final List<double> embedding;
  final String embeddingModelId;

  factory PrePassAppearanceInput.fromJson(Map<String, dynamic> json) => PrePassAppearanceInput(
        keyPeriodIndex: json['keyPeriodIndex'] == null ? null : (json['keyPeriodIndex'] as num).toInt(),
        embedding: (json['embedding'] as List<dynamic>).map((e) => (e as num).toDouble()).toList(),
        embeddingModelId: json['embeddingModelId'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    if (keyPeriodIndex != null) json['keyPeriodIndex'] = keyPeriodIndex;
    json['embedding'] = embedding.map((e) => e).toList();
    json['embeddingModelId'] = embeddingModelId;
    return json;
  }
}

class PrePassKeyPeriodInput {
  const PrePassKeyPeriodInput({
    required this.startMs,
    required this.endMs,
  });

  final int startMs;
  final int endMs;

  factory PrePassKeyPeriodInput.fromJson(Map<String, dynamic> json) => PrePassKeyPeriodInput(
        startMs: (json['startMs'] as num).toInt(),
        endMs: (json['endMs'] as num).toInt(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['startMs'] = startMs;
    json['endMs'] = endMs;
    return json;
  }
}

class PrePassResult {
  const PrePassResult({
    this.contentHash,
    this.perceptualHash,
    this.capturedAt,
    this.where,
    this.durationMs,
    this.keyPeriods,
    this.appearances,
  });

  final String? contentHash;
  final String? perceptualHash;
  final String? capturedAt;
  final PrePassWhere? where;
  final int? durationMs;
  final List<PrePassKeyPeriodInput>? keyPeriods;
  final List<PrePassAppearanceInput>? appearances;

  factory PrePassResult.fromJson(Map<String, dynamic> json) => PrePassResult(
        contentHash: json['contentHash'] == null ? null : json['contentHash'] as String,
        perceptualHash: json['perceptualHash'] == null ? null : json['perceptualHash'] as String,
        capturedAt: json['capturedAt'] == null ? null : json['capturedAt'] as String,
        where: json['where'] == null ? null : PrePassWhere.fromJson(json['where'] as Map<String, dynamic>),
        durationMs: json['durationMs'] == null ? null : (json['durationMs'] as num).toInt(),
        keyPeriods: json['keyPeriods'] == null ? null : (json['keyPeriods'] as List<dynamic>).map((e) => PrePassKeyPeriodInput.fromJson(e as Map<String, dynamic>)).toList(),
        appearances: json['appearances'] == null ? null : (json['appearances'] as List<dynamic>).map((e) => PrePassAppearanceInput.fromJson(e as Map<String, dynamic>)).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    if (contentHash != null) json['contentHash'] = contentHash;
    if (perceptualHash != null) json['perceptualHash'] = perceptualHash;
    if (capturedAt != null) json['capturedAt'] = capturedAt;
    if (where != null) json['where'] = where?.toJson();
    if (durationMs != null) json['durationMs'] = durationMs;
    if (keyPeriods != null) json['keyPeriods'] = keyPeriods?.map((e) => e.toJson()).toList();
    if (appearances != null) json['appearances'] = appearances?.map((e) => e.toJson()).toList();
    return json;
  }
}

class PrePassResultResponse {
  const PrePassResultResponse({
    required this.item,
    required this.keyPeriodIds,
    required this.appearanceIds,
    required this.tagIds,
  });

  final Item item;
  final List<String> keyPeriodIds;
  final List<String> appearanceIds;
  final List<String> tagIds;

  factory PrePassResultResponse.fromJson(Map<String, dynamic> json) => PrePassResultResponse(
        item: Item.fromJson(json['item'] as Map<String, dynamic>),
        keyPeriodIds: (json['keyPeriodIds'] as List<dynamic>).map((e) => e as String).toList(),
        appearanceIds: (json['appearanceIds'] as List<dynamic>).map((e) => e as String).toList(),
        tagIds: (json['tagIds'] as List<dynamic>).map((e) => e as String).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['item'] = item.toJson();
    json['keyPeriodIds'] = keyPeriodIds.map((e) => e).toList();
    json['appearanceIds'] = appearanceIds.map((e) => e).toList();
    json['tagIds'] = tagIds.map((e) => e).toList();
    return json;
  }
}

class PrePassWhere {
  const PrePassWhere({
    required this.lat,
    required this.lng,
  });

  final double lat;
  final double lng;

  factory PrePassWhere.fromJson(Map<String, dynamic> json) => PrePassWhere(
        lat: (json['lat'] as num).toDouble(),
        lng: (json['lng'] as num).toDouble(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['lat'] = lat;
    json['lng'] = lng;
    return json;
  }
}

enum ProcessingStatus {
  pending('pending'),
  awaitingModelAccess('awaiting_model_access'),
  processing('processing'),
  tagged('tagged'),
  failed('failed'),
  cancelled('cancelled'),
  refused('refused');

  const ProcessingStatus(this.wire);

  final String wire;

  static ProcessingStatus fromWire(String value) {
    for (final e in values) {
      if (e.wire == value) return e;
    }
    throw FormatException('Unknown ProcessingStatus: $value');
  }

  @override
  String toString() => wire;
}

class ReassignAppearance {
  const ReassignAppearance({
    this.personId,
    this.name,
    this.propagateAlike,
  });

  final String? personId;
  final String? name;
  final bool? propagateAlike;

  factory ReassignAppearance.fromJson(Map<String, dynamic> json) => ReassignAppearance(
        personId: json['personId'] == null ? null : json['personId'] as String,
        name: json['name'] == null ? null : json['name'] as String,
        propagateAlike: json['propagateAlike'] == null ? null : json['propagateAlike'] as bool,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    if (personId != null) json['personId'] = personId;
    if (name != null) json['name'] = name;
    if (propagateAlike != null) json['propagateAlike'] = propagateAlike;
    return json;
  }
}

class ReassignAppearanceResponse {
  const ReassignAppearanceResponse({
    required this.appearance,
    required this.alsoMoved,
  });

  final PersonAppearance appearance;
  final List<PersonAppearance> alsoMoved;

  factory ReassignAppearanceResponse.fromJson(Map<String, dynamic> json) => ReassignAppearanceResponse(
        appearance: PersonAppearance.fromJson(json['appearance'] as Map<String, dynamic>),
        alsoMoved: (json['alsoMoved'] as List<dynamic>).map((e) => PersonAppearance.fromJson(e as Map<String, dynamic>)).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['appearance'] = appearance.toJson();
    json['alsoMoved'] = alsoMoved.map((e) => e.toJson()).toList();
    return json;
  }
}

class RecordAnalysisRef {
  const RecordAnalysisRef({
    required this.analysisRef,
    this.keyPeriodRefs,
  });

  final String analysisRef;
  final List<KeyPeriodAnalysisRef>? keyPeriodRefs;

  factory RecordAnalysisRef.fromJson(Map<String, dynamic> json) => RecordAnalysisRef(
        analysisRef: json['analysisRef'] as String,
        keyPeriodRefs: json['keyPeriodRefs'] == null ? null : (json['keyPeriodRefs'] as List<dynamic>).map((e) => KeyPeriodAnalysisRef.fromJson(e as Map<String, dynamic>)).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['analysisRef'] = analysisRef;
    if (keyPeriodRefs != null) json['keyPeriodRefs'] = keyPeriodRefs?.map((e) => e.toJson()).toList();
    return json;
  }
}

class RecordItemListExport {
  const RecordItemListExport({
    required this.format,
    required this.photoCount,
    required this.keyPeriodCount,
    required this.outputDurationMs,
    this.encodeWallMs,
  });

  final ItemListExportFormat format;
  final int photoCount;
  final int keyPeriodCount;
  final int outputDurationMs;
  final int? encodeWallMs;

  factory RecordItemListExport.fromJson(Map<String, dynamic> json) => RecordItemListExport(
        format: ItemListExportFormat.fromWire(json['format'] as String),
        photoCount: (json['photoCount'] as num).toInt(),
        keyPeriodCount: (json['keyPeriodCount'] as num).toInt(),
        outputDurationMs: (json['outputDurationMs'] as num).toInt(),
        encodeWallMs: json['encodeWallMs'] == null ? null : (json['encodeWallMs'] as num).toInt(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['format'] = format.wire;
    json['photoCount'] = photoCount;
    json['keyPeriodCount'] = keyPeriodCount;
    json['outputDurationMs'] = outputDurationMs;
    if (encodeWallMs != null) json['encodeWallMs'] = encodeWallMs;
    return json;
  }
}

class RedeemCodeSubmit {
  const RedeemCodeSubmit({
    required this.code,
  });

  final String code;

  factory RedeemCodeSubmit.fromJson(Map<String, dynamic> json) => RedeemCodeSubmit(
        code: json['code'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['code'] = code;
    return json;
  }
}

class RedeemPreview {
  const RedeemPreview({
    required this.packId,
    required this.credits,
    required this.debtCreditsToClear,
    required this.netCredits,
    required this.expiresAt,
  });

  final String packId;
  final int credits;
  final int debtCreditsToClear;
  final int netCredits;
  final String expiresAt;

  factory RedeemPreview.fromJson(Map<String, dynamic> json) => RedeemPreview(
        packId: json['packId'] as String,
        credits: (json['credits'] as num).toInt(),
        debtCreditsToClear: (json['debtCreditsToClear'] as num).toInt(),
        netCredits: (json['netCredits'] as num).toInt(),
        expiresAt: json['expiresAt'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['packId'] = packId;
    json['credits'] = credits;
    json['debtCreditsToClear'] = debtCreditsToClear;
    json['netCredits'] = netCredits;
    json['expiresAt'] = expiresAt;
    return json;
  }
}

class RedeemResult {
  const RedeemResult({
    required this.packId,
    required this.credits,
    required this.debtPaidCredits,
    required this.netCredits,
    required this.remainingCredits,
    required this.creditDebt,
  });

  final String packId;
  final int credits;
  final int debtPaidCredits;
  final int netCredits;
  final int remainingCredits;
  final int creditDebt;

  factory RedeemResult.fromJson(Map<String, dynamic> json) => RedeemResult(
        packId: json['packId'] as String,
        credits: (json['credits'] as num).toInt(),
        debtPaidCredits: (json['debtPaidCredits'] as num).toInt(),
        netCredits: (json['netCredits'] as num).toInt(),
        remainingCredits: (json['remainingCredits'] as num).toInt(),
        creditDebt: (json['creditDebt'] as num).toInt(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['packId'] = packId;
    json['credits'] = credits;
    json['debtPaidCredits'] = debtPaidCredits;
    json['netCredits'] = netCredits;
    json['remainingCredits'] = remainingCredits;
    json['creditDebt'] = creditDebt;
    return json;
  }
}

class RedoCorrectionResult {
  const RedoCorrectionResult({
    required this.correction,
    required this.restored,
  });

  final Correction correction;
  final RedoCorrectionResultRestored restored;

  factory RedoCorrectionResult.fromJson(Map<String, dynamic> json) => RedoCorrectionResult(
        correction: Correction.fromJson(json['correction'] as Map<String, dynamic>),
        restored: RedoCorrectionResultRestored.fromJson(json['restored'] as Map<String, dynamic>),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['correction'] = correction.toJson();
    json['restored'] = restored.toJson();
    return json;
  }
}

class RedoCorrectionResultRestored {
  const RedoCorrectionResultRestored({
    required this.kind,
    this.tag,
    this.item,
    this.keyPeriod,
  });

  final String kind;
  final Tag? tag;
  final Item? item;
  final KeyPeriodKnowledge? keyPeriod;

  factory RedoCorrectionResultRestored.fromJson(Map<String, dynamic> json) => RedoCorrectionResultRestored(
        kind: json['kind'] as String,
        tag: json['tag'] == null ? null : Tag.fromJson(json['tag'] as Map<String, dynamic>),
        item: json['item'] == null ? null : Item.fromJson(json['item'] as Map<String, dynamic>),
        keyPeriod: json['keyPeriod'] == null ? null : KeyPeriodKnowledge.fromJson(json['keyPeriod'] as Map<String, dynamic>),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['kind'] = kind;
    if (tag != null) json['tag'] = tag?.toJson();
    if (item != null) json['item'] = item?.toJson();
    if (keyPeriod != null) json['keyPeriod'] = keyPeriod?.toJson();
    return json;
  }
}

enum RefusalReason {
  prohibited('prohibited'),
  blocked('blocked');

  const RefusalReason(this.wire);

  final String wire;

  static RefusalReason fromWire(String value) {
    for (final e in values) {
      if (e.wire == value) return e;
    }
    throw FormatException('Unknown RefusalReason: $value');
  }

  @override
  String toString() => wire;
}

class RenamePerson {
  const RenamePerson({
    required this.name,
  });

  final String name;

  factory RenamePerson.fromJson(Map<String, dynamic> json) => RenamePerson(
        name: json['name'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['name'] = name;
    return json;
  }
}

class SetItemHidden {
  const SetItemHidden({
    required this.isHidden,
  });

  final bool isHidden;

  factory SetItemHidden.fromJson(Map<String, dynamic> json) => SetItemHidden(
        isHidden: json['isHidden'] as bool,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['isHidden'] = isHidden;
    return json;
  }
}

enum SourceType {
  local('local');

  const SourceType(this.wire);

  final String wire;

  static SourceType fromWire(String value) {
    for (final e in values) {
      if (e.wire == value) return e;
    }
    throw FormatException('Unknown SourceType: $value');
  }

  @override
  String toString() => wire;
}

class SplitPerson {
  const SplitPerson({
    required this.appearanceIds,
    required this.name,
  });

  final List<String> appearanceIds;
  final String name;

  factory SplitPerson.fromJson(Map<String, dynamic> json) => SplitPerson(
        appearanceIds: (json['appearanceIds'] as List<dynamic>).map((e) => e as String).toList(),
        name: json['name'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['appearanceIds'] = appearanceIds.map((e) => e).toList();
    json['name'] = name;
    return json;
  }
}

class Tag {
  const Tag({
    required this.id,
    this.itemId,
    this.keyPeriodId,
    required this.dimension,
    required this.value,
    required this.source,
    required this.status,
    this.correctedFromTagId,
    this.confidence,
    this.provider,
    this.modelId,
    this.region,
    this.placeKind,
    this.personId,
    required this.schemaVersion,
    required this.createdAt,
  });

  final String id;
  final String? itemId;
  final String? keyPeriodId;
  final String dimension;
  final String value;
  final KnowledgeSource source;
  final TagStatus status;
  final String? correctedFromTagId;
  final double? confidence;
  final String? provider;
  final String? modelId;
  final TagRegion? region;
  final PlaceKind? placeKind;
  final String? personId;
  final int schemaVersion;
  final String createdAt;

  factory Tag.fromJson(Map<String, dynamic> json) => Tag(
        id: json['id'] as String,
        itemId: json['itemId'] == null ? null : json['itemId'] as String,
        keyPeriodId: json['keyPeriodId'] == null ? null : json['keyPeriodId'] as String,
        dimension: json['dimension'] as String,
        value: json['value'] as String,
        source: KnowledgeSource.fromWire(json['source'] as String),
        status: TagStatus.fromWire(json['status'] as String),
        correctedFromTagId: json['correctedFromTagId'] == null ? null : json['correctedFromTagId'] as String,
        confidence: json['confidence'] == null ? null : (json['confidence'] as num).toDouble(),
        provider: json['provider'] == null ? null : json['provider'] as String,
        modelId: json['modelId'] == null ? null : json['modelId'] as String,
        region: json['region'] == null ? null : TagRegion.fromJson(json['region'] as Map<String, dynamic>),
        placeKind: json['placeKind'] == null ? null : PlaceKind.fromWire(json['placeKind'] as String),
        personId: json['personId'] == null ? null : json['personId'] as String,
        schemaVersion: (json['schemaVersion'] as num).toInt(),
        createdAt: json['createdAt'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['id'] = id;
    if (itemId != null) json['itemId'] = itemId;
    if (keyPeriodId != null) json['keyPeriodId'] = keyPeriodId;
    json['dimension'] = dimension;
    json['value'] = value;
    json['source'] = source.wire;
    json['status'] = status.wire;
    if (correctedFromTagId != null) json['correctedFromTagId'] = correctedFromTagId;
    if (confidence != null) json['confidence'] = confidence;
    if (provider != null) json['provider'] = provider;
    if (modelId != null) json['modelId'] = modelId;
    if (region != null) json['region'] = region?.toJson();
    if (placeKind != null) json['placeKind'] = placeKind?.wire;
    if (personId != null) json['personId'] = personId;
    json['schemaVersion'] = schemaVersion;
    json['createdAt'] = createdAt;
    return json;
  }
}

class TagMutationResult {
  const TagMutationResult({
    required this.tag,
    required this.correction,
  });

  final Tag tag;
  final Correction correction;

  factory TagMutationResult.fromJson(Map<String, dynamic> json) => TagMutationResult(
        tag: Tag.fromJson(json['tag'] as Map<String, dynamic>),
        correction: Correction.fromJson(json['correction'] as Map<String, dynamic>),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['tag'] = tag.toJson();
    json['correction'] = correction.toJson();
    return json;
  }
}

class TagRegion {
  const TagRegion({
    required this.yMin,
    required this.xMin,
    required this.yMax,
    required this.xMax,
  });

  final double yMin;
  final double xMin;
  final double yMax;
  final double xMax;

  factory TagRegion.fromJson(Map<String, dynamic> json) => TagRegion(
        yMin: (json['yMin'] as num).toDouble(),
        xMin: (json['xMin'] as num).toDouble(),
        yMax: (json['yMax'] as num).toDouble(),
        xMax: (json['xMax'] as num).toDouble(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['yMin'] = yMin;
    json['xMin'] = xMin;
    json['yMax'] = yMax;
    json['xMax'] = xMax;
    return json;
  }
}

enum TagStatus {
  active('active'),
  superseded('superseded'),
  removed('removed');

  const TagStatus(this.wire);

  final String wire;

  static TagStatus fromWire(String value) {
    for (final e in values) {
      if (e.wire == value) return e;
    }
    throw FormatException('Unknown TagStatus: $value');
  }

  @override
  String toString() => wire;
}

class TrialGrantResult {
  const TrialGrantResult({
    required this.status,
    required this.creditsApplied,
    required this.remainingCredits,
  });

  final String status;
  final int creditsApplied;
  final int remainingCredits;

  factory TrialGrantResult.fromJson(Map<String, dynamic> json) => TrialGrantResult(
        status: json['status'] as String,
        creditsApplied: (json['creditsApplied'] as num).toInt(),
        remainingCredits: (json['remainingCredits'] as num).toInt(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['status'] = status;
    json['creditsApplied'] = creditsApplied;
    json['remainingCredits'] = remainingCredits;
    return json;
  }
}

enum TrialIntentKind {
  setupintent('setupIntent'),
  paymentintent('paymentIntent');

  const TrialIntentKind(this.wire);

  final String wire;

  static TrialIntentKind fromWire(String value) {
    for (final e in values) {
      if (e.wire == value) return e;
    }
    throw FormatException('Unknown TrialIntentKind: $value');
  }

  @override
  String toString() => wire;
}

enum TrialStatus {
  notstarted('notStarted'),
  pending('pending'),
  granted('granted'),
  blocked('blocked'),
  claimedelsewhere('claimedElsewhere');

  const TrialStatus(this.wire);

  final String wire;

  static TrialStatus fromWire(String value) {
    for (final e in values) {
      if (e.wire == value) return e;
    }
    throw FormatException('Unknown TrialStatus: $value');
  }

  @override
  String toString() => wire;
}

class TrialSummary {
  const TrialSummary({
    required this.status,
    required this.eligible,
    required this.available,
    required this.neverHadCredits,
    required this.publishableKey,
  });

  final TrialStatus status;
  final bool eligible;
  final bool available;
  final bool neverHadCredits;
  final String publishableKey;

  factory TrialSummary.fromJson(Map<String, dynamic> json) => TrialSummary(
        status: TrialStatus.fromWire(json['status'] as String),
        eligible: json['eligible'] as bool,
        available: json['available'] as bool,
        neverHadCredits: json['neverHadCredits'] as bool,
        publishableKey: json['publishableKey'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['status'] = status.wire;
    json['eligible'] = eligible;
    json['available'] = available;
    json['neverHadCredits'] = neverHadCredits;
    json['publishableKey'] = publishableKey;
    return json;
  }
}

class TrialVerificationCreated {
  const TrialVerificationCreated({
    required this.verificationId,
    required this.intentKind,
    this.clientSecret,
    required this.cardSetupUrl,
    required this.publishableKey,
  });

  final String verificationId;
  final TrialIntentKind intentKind;
  final String? clientSecret;
  final String cardSetupUrl;
  final String publishableKey;

  factory TrialVerificationCreated.fromJson(Map<String, dynamic> json) => TrialVerificationCreated(
        verificationId: json['verificationId'] as String,
        intentKind: TrialIntentKind.fromWire(json['intentKind'] as String),
        clientSecret: json['clientSecret'] == null ? null : json['clientSecret'] as String,
        cardSetupUrl: json['cardSetupUrl'] as String,
        publishableKey: json['publishableKey'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['verificationId'] = verificationId;
    json['intentKind'] = intentKind.wire;
    if (clientSecret != null) json['clientSecret'] = clientSecret;
    json['cardSetupUrl'] = cardSetupUrl;
    json['publishableKey'] = publishableKey;
    return json;
  }
}

class UnassignAppearances {
  const UnassignAppearances({
    required this.appearanceIds,
  });

  final List<String> appearanceIds;

  factory UnassignAppearances.fromJson(Map<String, dynamic> json) => UnassignAppearances(
        appearanceIds: (json['appearanceIds'] as List<dynamic>).map((e) => e as String).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['appearanceIds'] = appearanceIds.map((e) => e).toList();
    return json;
  }
}

class UnassignAppearancesResponse {
  const UnassignAppearancesResponse({
    required this.appearances,
  });

  final List<PersonAppearance> appearances;

  factory UnassignAppearancesResponse.fromJson(Map<String, dynamic> json) => UnassignAppearancesResponse(
        appearances: (json['appearances'] as List<dynamic>).map((e) => PersonAppearance.fromJson(e as Map<String, dynamic>)).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['appearances'] = appearances.map((e) => e.toJson()).toList();
    return json;
  }
}

class UnassignedAppearancesPage {
  const UnassignedAppearancesPage({
    required this.appearances,
    required this.limit,
    required this.offset,
  });

  final List<PersonAppearance> appearances;
  final int limit;
  final int offset;

  factory UnassignedAppearancesPage.fromJson(Map<String, dynamic> json) => UnassignedAppearancesPage(
        appearances: (json['appearances'] as List<dynamic>).map((e) => PersonAppearance.fromJson(e as Map<String, dynamic>)).toList(),
        limit: (json['limit'] as num).toInt(),
        offset: (json['offset'] as num).toInt(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['appearances'] = appearances.map((e) => e.toJson()).toList();
    json['limit'] = limit;
    json['offset'] = offset;
    return json;
  }
}

class UndoCorrectionResult {
  const UndoCorrectionResult({
    required this.correction,
    required this.restored,
  });

  final Correction correction;
  final UndoCorrectionResultRestored restored;

  factory UndoCorrectionResult.fromJson(Map<String, dynamic> json) => UndoCorrectionResult(
        correction: Correction.fromJson(json['correction'] as Map<String, dynamic>),
        restored: UndoCorrectionResultRestored.fromJson(json['restored'] as Map<String, dynamic>),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['correction'] = correction.toJson();
    json['restored'] = restored.toJson();
    return json;
  }
}

class UndoCorrectionResultRestored {
  const UndoCorrectionResultRestored({
    required this.kind,
    this.tag,
    this.item,
    this.keyPeriod,
  });

  final String kind;
  final Tag? tag;
  final Item? item;
  final KeyPeriodKnowledge? keyPeriod;

  factory UndoCorrectionResultRestored.fromJson(Map<String, dynamic> json) => UndoCorrectionResultRestored(
        kind: json['kind'] as String,
        tag: json['tag'] == null ? null : Tag.fromJson(json['tag'] as Map<String, dynamic>),
        item: json['item'] == null ? null : Item.fromJson(json['item'] as Map<String, dynamic>),
        keyPeriod: json['keyPeriod'] == null ? null : KeyPeriodKnowledge.fromJson(json['keyPeriod'] as Map<String, dynamic>),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['kind'] = kind;
    if (tag != null) json['tag'] = tag?.toJson();
    if (item != null) json['item'] = item?.toJson();
    if (keyPeriod != null) json['keyPeriod'] = keyPeriod?.toJson();
    return json;
  }
}

class UngroupFaceGroupResponse {
  const UngroupFaceGroupResponse({
    required this.faceGroupId,
    required this.appearances,
    required this.exclusions,
  });

  final String faceGroupId;
  final List<PersonAppearance> appearances;
  final List<WhoExclusion> exclusions;

  factory UngroupFaceGroupResponse.fromJson(Map<String, dynamic> json) => UngroupFaceGroupResponse(
        faceGroupId: json['faceGroupId'] as String,
        appearances: (json['appearances'] as List<dynamic>).map((e) => PersonAppearance.fromJson(e as Map<String, dynamic>)).toList(),
        exclusions: (json['exclusions'] as List<dynamic>).map((e) => WhoExclusion.fromJson(e as Map<String, dynamic>)).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['faceGroupId'] = faceGroupId;
    json['appearances'] = appearances.map((e) => e.toJson()).toList();
    json['exclusions'] = exclusions.map((e) => e.toJson()).toList();
    return json;
  }
}

class UploadGrant {
  const UploadGrant({
    required this.uploadUrl,
    required this.expiresAt,
  });

  final String uploadUrl;
  final String expiresAt;

  factory UploadGrant.fromJson(Map<String, dynamic> json) => UploadGrant(
        uploadUrl: json['uploadUrl'] as String,
        expiresAt: json['expiresAt'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['uploadUrl'] = uploadUrl;
    json['expiresAt'] = expiresAt;
    return json;
  }
}

class UsageSummary {
  const UsageSummary({
    required this.killSwitch,
    this.pauseReason,
    required this.remainingCredits,
    required this.reservedCredits,
    required this.lowCreditWarningCredits,
    required this.lowCreditWarning,
    required this.creditAdmission,
    required this.creditExpiryDays,
    this.nextExpiresAt,
  });

  final KillSwitchState killSwitch;
  final String? pauseReason;
  final int remainingCredits;
  final int reservedCredits;
  final int lowCreditWarningCredits;
  final bool lowCreditWarning;
  final bool creditAdmission;
  final int creditExpiryDays;
  final String? nextExpiresAt;

  factory UsageSummary.fromJson(Map<String, dynamic> json) => UsageSummary(
        killSwitch: KillSwitchState.fromJson(json['killSwitch'] as Map<String, dynamic>),
        pauseReason: json['pauseReason'] == null ? null : json['pauseReason'] as String,
        remainingCredits: (json['remainingCredits'] as num).toInt(),
        reservedCredits: (json['reservedCredits'] as num).toInt(),
        lowCreditWarningCredits: (json['lowCreditWarningCredits'] as num).toInt(),
        lowCreditWarning: json['lowCreditWarning'] as bool,
        creditAdmission: json['creditAdmission'] as bool,
        creditExpiryDays: (json['creditExpiryDays'] as num).toInt(),
        nextExpiresAt: json['nextExpiresAt'] == null ? null : json['nextExpiresAt'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['killSwitch'] = killSwitch.toJson();
    if (pauseReason != null) json['pauseReason'] = pauseReason;
    json['remainingCredits'] = remainingCredits;
    json['reservedCredits'] = reservedCredits;
    json['lowCreditWarningCredits'] = lowCreditWarningCredits;
    json['lowCreditWarning'] = lowCreditWarning;
    json['creditAdmission'] = creditAdmission;
    json['creditExpiryDays'] = creditExpiryDays;
    if (nextExpiresAt != null) json['nextExpiresAt'] = nextExpiresAt;
    return json;
  }
}

class WhoAppearanceInput {
  const WhoAppearanceInput({
    required this.tagId,
    required this.embedding,
    required this.embeddingModelId,
  });

  final String tagId;
  final List<double> embedding;
  final String embeddingModelId;

  factory WhoAppearanceInput.fromJson(Map<String, dynamic> json) => WhoAppearanceInput(
        tagId: json['tagId'] as String,
        embedding: (json['embedding'] as List<dynamic>).map((e) => (e as num).toDouble()).toList(),
        embeddingModelId: json['embeddingModelId'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['tagId'] = tagId;
    json['embedding'] = embedding.map((e) => e).toList();
    json['embeddingModelId'] = embeddingModelId;
    return json;
  }
}

class WhoAppearancesRequest {
  const WhoAppearancesRequest({
    required this.appearances,
    this.autoConfirmMinConfidencePercent,
  });

  final List<WhoAppearanceInput> appearances;
  final int? autoConfirmMinConfidencePercent;

  factory WhoAppearancesRequest.fromJson(Map<String, dynamic> json) => WhoAppearancesRequest(
        appearances: (json['appearances'] as List<dynamic>).map((e) => WhoAppearanceInput.fromJson(e as Map<String, dynamic>)).toList(),
        autoConfirmMinConfidencePercent: json['autoConfirmMinConfidencePercent'] == null ? null : (json['autoConfirmMinConfidencePercent'] as num).toInt(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['appearances'] = appearances.map((e) => e.toJson()).toList();
    if (autoConfirmMinConfidencePercent != null) json['autoConfirmMinConfidencePercent'] = autoConfirmMinConfidencePercent;
    return json;
  }
}

class WhoAppearancesResponse {
  const WhoAppearancesResponse({
    required this.appearanceIds,
    required this.appearances,
  });

  final List<String> appearanceIds;
  final List<PersonAppearance> appearances;

  factory WhoAppearancesResponse.fromJson(Map<String, dynamic> json) => WhoAppearancesResponse(
        appearanceIds: (json['appearanceIds'] as List<dynamic>).map((e) => e as String).toList(),
        appearances: (json['appearances'] as List<dynamic>).map((e) => PersonAppearance.fromJson(e as Map<String, dynamic>)).toList(),
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['appearanceIds'] = appearanceIds.map((e) => e).toList();
    json['appearances'] = appearances.map((e) => e.toJson()).toList();
    return json;
  }
}

class WhoExclusion {
  const WhoExclusion({
    required this.id,
    required this.itemId,
    required this.region,
    this.faceGroupId,
    this.faceGroupKind,
    this.createdFromTagId,
    required this.createdAt,
  });

  final String id;
  final String itemId;
  final TagRegion region;
  final String? faceGroupId;
  final FaceGroupKind? faceGroupKind;
  final String? createdFromTagId;
  final String createdAt;

  factory WhoExclusion.fromJson(Map<String, dynamic> json) => WhoExclusion(
        id: json['id'] as String,
        itemId: json['itemId'] as String,
        region: TagRegion.fromJson(json['region'] as Map<String, dynamic>),
        faceGroupId: json['faceGroupId'] == null ? null : json['faceGroupId'] as String,
        faceGroupKind: json['faceGroupKind'] == null ? null : FaceGroupKind.fromWire(json['faceGroupKind'] as String),
        createdFromTagId: json['createdFromTagId'] == null ? null : json['createdFromTagId'] as String,
        createdAt: json['createdAt'] as String,
      );

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['id'] = id;
    json['itemId'] = itemId;
    json['region'] = region.toJson();
    if (faceGroupId != null) json['faceGroupId'] = faceGroupId;
    if (faceGroupKind != null) json['faceGroupKind'] = faceGroupKind?.wire;
    if (createdFromTagId != null) json['createdFromTagId'] = createdFromTagId;
    json['createdAt'] = createdAt;
    return json;
  }
}

