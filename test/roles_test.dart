import 'package:flutter_test/flutter_test.dart';
import 'package:ppgs_asset_management_mobile/core/constants/roles.dart';

void main() {
  group('normalizeRole', () {
    test('normalizes role aliases consistently with backend', () {
      expect(normalizeRole('Admin'), UserRole.admin);
      expect(normalizeRole('Staff / NTP'), UserRole.staff);
      expect(normalizeRole('Non-Teaching Personnel'), UserRole.staff);
      expect(normalizeRole('SA'), UserRole.studentAssistant);
      expect(normalizeRole('Student Assistant'), UserRole.studentAssistant);
      expect(normalizeRole('Faculty'), UserRole.teacher);
      expect(normalizeRole('Teacher'), UserRole.teacher);
      expect(normalizeRole('Office'), UserRole.office);
      expect(normalizeRole('user'), UserRole.office);
    });
  });

  group('RBAC permission matrix', () {
    test('admin and staff have global view, edit, and repair submit', () {
      for (final role in [UserRole.admin, UserRole.staff]) {
        expect(canAccessInventoryRole(role), isTrue);
        expect(canSubmitRepairRequestRole(role), isTrue);
        expect(
          canViewAssetForUser(role: role, assignedRoomIds: const [], assetRoomId: 99),
          isTrue,
        );
        expect(
          canEditAssetStatusForUser(
            role: role,
            assignedRoomIds: const [],
            assetRoomId: 99,
          ),
          isTrue,
        );
      }
    });

    test('office is strictly scoped to assigned room_ids', () {
      expect(canAccessInventoryRole(UserRole.office), isTrue);
      expect(canSubmitRepairRequestRole(UserRole.office), isTrue);
      expect(
        canViewAssetForUser(
          role: UserRole.office,
          assignedRoomIds: const [10, 20],
          assetRoomId: 10,
        ),
        isTrue,
      );
      expect(
        canViewAssetForUser(
          role: UserRole.office,
          assignedRoomIds: const [10, 20],
          assetRoomId: 99,
        ),
        isFalse,
      );
      expect(
        canEditAssetStatusForUser(
          role: UserRole.office,
          assignedRoomIds: const [10, 20],
          assetRoomId: 20,
        ),
        isTrue,
      );
      expect(
        canEditAssetStatusForUser(
          role: UserRole.office,
          assignedRoomIds: const [10, 20],
          assetRoomId: 99,
        ),
        isFalse,
      );
    });

    test('student_assistant is view-only and cannot edit or submit repair', () {
      expect(canAccessInventoryRole(UserRole.studentAssistant), isTrue);
      expect(isReadOnlyRole(UserRole.studentAssistant), isTrue);
      expect(canSubmitRepairRequestRole(UserRole.studentAssistant), isFalse);
      expect(
        canViewAssetForUser(
          role: UserRole.studentAssistant,
          assignedRoomIds: const [],
          assetRoomId: 1,
        ),
        isTrue,
      );
      expect(
        canEditAssetStatusForUser(
          role: UserRole.studentAssistant,
          assignedRoomIds: const [1],
          assetRoomId: 1,
        ),
        isFalse,
      );
    });

    test('teacher can only submit repair requests', () {
      expect(canAccessInventoryRole(UserRole.teacher), isFalse);
      expect(canSubmitRepairRequestRole(UserRole.teacher), isTrue);
      expect(
        canEditAssetStatusForUser(
          role: UserRole.teacher,
          assignedRoomIds: const [1],
          assetRoomId: 1,
        ),
        isFalse,
      );
    });
  });
}
