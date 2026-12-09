class SyncStatus {
  const SyncStatus({
    required this.isOnline,
    required this.mode,
  });

  factory SyncStatus.fromJson(Map<String, dynamic> json) {
    return SyncStatus(
      isOnline: json['isOnline'] == true,
      mode: (json['mode'] ?? 'unknown').toString(),
    );
  }

  final bool isOnline;
  final String mode;
}
