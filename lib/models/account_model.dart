class AccountModel {
  final String id;
  final String name;
  final AccountType type;
  final String serverUrl;
  final String username;
  final bool isEnabled;
  final SyncStatus syncStatus;
  final DateTime? lastSyncAt;
  final String? errorMessage;

  const AccountModel({
    required this.id,
    required this.name,
    required this.type,
    required this.serverUrl,
    required this.username,
    this.isEnabled = true,
    this.syncStatus = SyncStatus.idle,
    this.lastSyncAt,
    this.errorMessage,
  });

  AccountModel copyWith({
    String? id,
    String? name,
    AccountType? type,
    String? serverUrl,
    String? username,
    bool? isEnabled,
    SyncStatus? syncStatus,
    DateTime? lastSyncAt,
    String? errorMessage,
  }) {
    return AccountModel(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      serverUrl: serverUrl ?? this.serverUrl,
      username: username ?? this.username,
      isEnabled: isEnabled ?? this.isEnabled,
      syncStatus: syncStatus ?? this.syncStatus,
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}

enum AccountType {
  caldav,
  icloud,
  icsSubscription,
}

enum SyncStatus {
  idle,
  syncing,
  success,
  error,
}
