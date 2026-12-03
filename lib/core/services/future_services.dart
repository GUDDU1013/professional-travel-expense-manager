// Future-ready offline-first service abstractions.
//
// These interfaces isolate Cloud Sync, Auth, OCR Receipt Parsing, and
// Subscription Entitlements from UI/Database logic so Firebase / ML Kit /
// Play Billing can be plugged in later without rewriting features.

abstract interface class AuthGateway {
  String get currentUserId;
  bool get isSignedInCloud;
  Future<void> signOut();
}

class LocalOfflineAuthGateway implements AuthGateway {
  @override
  String get currentUserId => 'local_primary_user';

  @override
  bool get isSignedInCloud => false;

  @override
  Future<void> signOut() async {}
}

enum SyncState { idle, syncing, synced, offlineOnly, error }

abstract interface class CloudSyncEngine {
  bool get isConfigured;
  SyncState get currentState;
  Future<void> enqueueLocalChange({
    required String entityType,
    required String entityId,
    required String operation,
  });
  Future<SyncState> syncPendingChanges();
}

class OfflineFirstCloudSyncEngine implements CloudSyncEngine {
  @override
  bool get isConfigured => false;

  @override
  SyncState get currentState => SyncState.offlineOnly;

  @override
  Future<void> enqueueLocalChange({
    required String entityType,
    required String entityId,
    required String operation,
  }) async {
    // Sync metadata is persisted on each SQLite row via syncStatus & updatedAt.
  }

  @override
  Future<SyncState> syncPendingChanges() async => SyncState.offlineOnly;
}

class OcrExtractedReceiptData {
  const OcrExtractedReceiptData({
    this.amount,
    this.date,
    this.merchantName,
    this.rawText,
  });

  final double? amount;
  final DateTime? date;
  final String? merchantName;
  final String? rawText;
}

abstract interface class OcrReceiptParser {
  bool get isAvailable;
  Future<OcrExtractedReceiptData?> parseImage(String filePath);
}

class StubOcrReceiptParser implements OcrReceiptParser {
  @override
  bool get isAvailable => false;

  @override
  Future<OcrExtractedReceiptData?> parseImage(String filePath) async => null;
}

enum AppPlanTier { free, pro }

abstract interface class SubscriptionEntitlementService {
  AppPlanTier get currentTier;
  bool get hasCloudBackupAccess;
  bool get hasOcrAccess;
  bool get hasAiInsightsAccess;
}

class LocalFreeEntitlementService implements SubscriptionEntitlementService {
  @override
  AppPlanTier get currentTier => AppPlanTier.free;

  @override
  bool get hasCloudBackupAccess => false;

  @override
  bool get hasOcrAccess => false;

  @override
  bool get hasAiInsightsAccess => false;
}
