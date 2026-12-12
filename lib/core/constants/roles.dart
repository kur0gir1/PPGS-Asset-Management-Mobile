/// Canonical institutional roles and permission helpers mirroring backend RBAC.
class UserRole {
  UserRole._();

  static const String admin = 'admin';
  static const String staff = 'staff';
  static const String office = 'office';
  static const String studentAssistant = 'student_assistant';
  static const String teacher = 'teacher';

  static const List<({String value, String label})> signupOptions = [
    (value: office, label: 'Office'),
    (value: staff, label: 'Staff / NTP'),
    (value: teacher, label: 'Teacher'),
    (value: studentAssistant, label: 'SA'),
  ];
}

/// Normalizes any role string using the same precedence as `backend/middleware/auth.js`.
String normalizeRole(String? raw) {
  final s = (raw ?? '')
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[\s/-]+'), '_');
  if (s.isEmpty) return '';
  if (s.contains('admin')) return UserRole.admin;
  if (s.contains('student') || s == 'sa') return UserRole.studentAssistant;
  if (s.contains('teacher') || s.contains('faculty')) return UserRole.teacher;
  if (s.contains('staff') ||
      s.contains('ntp') ||
      s.contains('non_teaching') ||
      s.contains('nonteaching') ||
      s.contains('personnel') ||
      s.contains('janitor') ||
      s == 'other') {
    return UserRole.staff;
  }
  if (s.contains('office') ||
      s.endsWith('_user') ||
      s.contains('department') ||
      s == 'user') {
    return UserRole.office;
  }
  return UserRole.office;
}

String formatRoleLabel(String? raw) {
  switch (normalizeRole(raw)) {
    case UserRole.admin:
      return 'Admin';
    case UserRole.staff:
      return 'Staff / NTP';
    case UserRole.teacher:
      return 'Teacher';
    case UserRole.studentAssistant:
      return 'Student Assistant';
    case UserRole.office:
      return 'Office';
    default:
      return raw?.trim().isNotEmpty == true ? raw!.trim() : 'Office';
  }
}

bool isAdminRole(String? role) => normalizeRole(role) == UserRole.admin;

bool isStaffRole(String? role) => normalizeRole(role) == UserRole.staff;

bool isOfficeRole(String? role) => normalizeRole(role) == UserRole.office;

bool isStudentAssistantRole(String? role) =>
    normalizeRole(role) == UserRole.studentAssistant;

bool isTeacherRole(String? role) => normalizeRole(role) == UserRole.teacher;

bool isReadOnlyRole(String? role) => isStudentAssistantRole(role);

bool isRoomScopedRole(String? role) => normalizeRole(role) == UserRole.office;

/// Explicit allowlist for inventory browsing (blocks `teacher` and unknown roles).
bool canAccessInventoryRole(String? role) {
  final r = normalizeRole(role);
  return r == UserRole.admin ||
      r == UserRole.staff ||
      r == UserRole.office ||
      r == UserRole.studentAssistant;
}

/// Mirrors backend `POST /api/notification` role guard (blocks Student Assistant).
bool canSubmitRepairRequestRole(String? role) {
  final r = normalizeRole(role);
  return r == UserRole.admin ||
      r == UserRole.staff ||
      r == UserRole.office ||
      r == UserRole.teacher;
}

bool canBrowseRepairAssetPicker(String? role) {
  final r = normalizeRole(role);
  return r == UserRole.admin || r == UserRole.staff || r == UserRole.office;
}

bool canViewRoomForUser({
  required String? role,
  required List<int> assignedRoomIds,
  required int? roomId,
}) {
  if (roomId == null || roomId <= 0) return false;
  final r = normalizeRole(role);
  if (r == UserRole.admin ||
      r == UserRole.staff ||
      r == UserRole.studentAssistant) {
    return true;
  }
  if (r == UserRole.office) {
    return assignedRoomIds.contains(roomId);
  }
  return false;
}

bool canSelectRepairRoomForUser({
  required String? role,
  required List<int> assignedRoomIds,
  required int? roomId,
}) {
  if (roomId == null || roomId <= 0) return false;
  final r = normalizeRole(role);
  if (r == UserRole.admin || r == UserRole.staff || r == UserRole.teacher) {
    return true;
  }
  if (r == UserRole.office) {
    return assignedRoomIds.contains(roomId);
  }
  return false;
}

bool canLookupAssetForRepair({
  required String? role,
  required List<int> assignedRoomIds,
  int? assetRoomId,
}) {
  final r = normalizeRole(role);
  if (r == UserRole.admin || r == UserRole.staff || r == UserRole.teacher) {
    return true;
  }
  if (r == UserRole.office && assetRoomId != null) {
    return assignedRoomIds.contains(assetRoomId);
  }
  return false;
}

bool canViewAssetForUser({
  required String? role,
  required List<int> assignedRoomIds,
  int? assetRoomId,
}) {
  final r = normalizeRole(role);
  if (r == UserRole.admin ||
      r == UserRole.staff ||
      r == UserRole.studentAssistant) {
    return true;
  }
  if (r == UserRole.office && assetRoomId != null) {
    return assignedRoomIds.contains(assetRoomId);
  }
  return false;
}

bool canEditAssetStatusForUser({
  required String? role,
  required List<int> assignedRoomIds,
  int? assetRoomId,
}) {
  final r = normalizeRole(role);
  if (r == UserRole.admin || r == UserRole.staff) return true;
  if (r == UserRole.office && assetRoomId != null) {
    return assignedRoomIds.contains(assetRoomId);
  }
  return false;
}
