import '../../core/constants/roles.dart';

class UserProfile {
  const UserProfile({
    required this.id,
    required this.username,
    required this.firstName,
    required this.lastName,
    required this.role,
    this.roomIds = const [],
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final rawRooms = json['room_ids'];
    final parsedRooms = <int>[];
    if (rawRooms is List) {
      for (final item in rawRooms) {
        final parsed = int.tryParse(item.toString());
        if (parsed != null && parsed > 0 && !parsedRooms.contains(parsed)) {
          parsedRooms.add(parsed);
        }
      }
    }

    return UserProfile(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      username: (json['username'] ?? '').toString(),
      firstName: (json['first_name'] ?? '').toString(),
      lastName: (json['last_name'] ?? '').toString(),
      role: normalizeRole(json['role']?.toString()),
      roomIds: List.unmodifiable(parsedRooms),
    );
  }

  final int id;
  final String username;
  final String firstName;
  final String lastName;
  final String role;
  final List<int> roomIds;

  String get normalizedRole => normalizeRole(role);

  String get displayName {
    final combined = [firstName.trim(), lastName.trim()]
        .where((part) => part.isNotEmpty)
        .join(' ');
    return combined.isNotEmpty ? combined : username;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'first_name': firstName,
        'last_name': lastName,
        'role': role,
        'room_ids': roomIds,
      };
}
