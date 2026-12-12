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
      expect(canBrowseRepairAssetPicker(UserRole.teacher), isFalse);
      expect(
        canEditAssetStatusForUser(
          role: UserRole.teacher,
          assignedRoomIds: const [1],
          assetRoomId: 1,
        ),
        isFalse,
      );
    });

    test('room-scoped and repair lookup helpers enforce role boundaries', () {
      expect(isRoomScopedRole(UserRole.office), isTrue);
      expect(isRoomScopedRole(UserRole.staff), isFalse);
      expect(isRoomScopedRole(UserRole.admin), isFalse);
      expect(canAccessInventoryRole(''), isFalse);
      expect(canAccessInventoryRole(null), isFalse);

      expect(canBrowseRepairAssetPicker(UserRole.admin), isTrue);
      expect(canBrowseRepairAssetPicker(UserRole.staff), isTrue);
      expect(canBrowseRepairAssetPicker(UserRole.office), isTrue);
      expect(canBrowseRepairAssetPicker(UserRole.studentAssistant), isFalse);

      expect(
        canViewRoomForUser(
          role: UserRole.office,
          assignedRoomIds: const [10],
          roomId: 10,
        ),
        isTrue,
      );
      expect(
        canViewRoomForUser(
          role: UserRole.office,
          assignedRoomIds: const [10],
          roomId: 99,
        ),
        isFalse,
      );
      expect(
        canViewRoomForUser(
          role: UserRole.teacher,
          assignedRoomIds: const [10],
          roomId: 10,
        ),
        isFalse,
      );

      expect(
        canSelectRepairRoomForUser(
          role: UserRole.teacher,
          assignedRoomIds: const [],
          roomId: 99,
        ),
        isTrue,
      );
      expect(
        canSelectRepairRoomForUser(
          role: UserRole.office,
          assignedRoomIds: const [10],
          roomId: 99,
        ),
        isFalse,
      );

      expect(
        canLookupAssetForRepair(
          role: UserRole.teacher,
          assignedRoomIds: const [],
          assetRoomId: 99,
        ),
        isTrue,
      );
      expect(
        canLookupAssetForRepair(
          role: UserRole.office,
          assignedRoomIds: const [10],
          assetRoomId: 99,
        ),
        isFalse,
      );
    });
  });
}
