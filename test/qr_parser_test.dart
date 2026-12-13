import 'package:flutter_test/flutter_test.dart';
import 'package:ppgs_asset_management_mobile/core/utils/qr_parser.dart';

void main() {
  group('parseScannedQrData', () {
    test('parses web asset table QR URL (?q=AC-0001)', () {
      final parsed = parseScannedQrData(
        'https://ppgs-assetory.vercel.app/dashboard/assets?q=AC-0001',
      );
      expect(parsed.isRoomQr, isFalse);
      expect(parsed.assetCode, 'AC-0001');
      expect(parsed.primaryCode, 'AC-0001');
      expect(parsed.candidateCodes, contains('AC-0001'));
    });

    test('parses individual asset printout URL (?q=AC-0001&assetId=42)', () {
      final parsed = parseScannedQrData(
        'https://ppgs-assetory.vercel.app/dashboard/assets?q=AC-0001&assetId=42',
      );
      expect(parsed.isRoomQr, isFalse);
      expect(parsed.assetCode, 'AC-0001');
      expect(parsed.assetId, 42);
      expect(parsed.candidateCodes, containsAll(['AC-0001', '42']));
    });

    test('parses room inventory printout URL (?roomId=191&qr=room&name=...)', () {
      final parsed = parseScannedQrData(
        'https://ppgs-assetory.vercel.app/dashboard/areas?roomId=191&qr=room&name=IT%20Lab%201&building=Main&floor=2nd',
      );
      expect(parsed.isRoomQr, isTrue);
      expect(parsed.roomId, 191);
      expect(parsed.roomName, 'IT Lab 1');
      expect(parsed.buildingName, 'Main');
      expect(parsed.floorName, '2nd');
    });

    test('parses backend /inventory/room/<id> path route', () {
      final parsed = parseScannedQrData(
        'https://ppgs-assetory.vercel.app/inventory/room/88',
      );
      expect(parsed.isRoomQr, isTrue);
      expect(parsed.roomId, 88);
    });

    test('parses custom deep links for asset and room', () {
      final assetLink = parseScannedQrData('ppgsassetmobile://asset/IT-0099');
      expect(assetLink.isRoomQr, isFalse);
      expect(assetLink.candidateCodes, contains('IT-0099'));

      final roomLink = parseScannedQrData('ppgsassetmobile://room/15');
      expect(roomLink.isRoomQr, isTrue);
      expect(roomLink.roomId, 15);
    });

    test('parses JSON QR payload with nested url', () {
      final parsed = parseScannedQrData(
        '{"asset_code":"IT-0010","id":10,"url":"https://ppgs-assetory.vercel.app/dashboard/assets?q=IT-0010&assetId=10"}',
      );
      expect(parsed.isRoomQr, isFalse);
      expect(parsed.assetCode, 'IT-0010');
      expect(parsed.assetId, 10);
    });

    test('parses JSON room QR payload', () {
      final parsed = parseScannedQrData(
        '{"room_id":191,"room_name":"AVR","building_name":"St. Augustine","floor_name":"3rd"}',
      );
      expect(parsed.isRoomQr, isTrue);
      expect(parsed.roomId, 191);
      expect(parsed.roomName, 'AVR');
      expect(parsed.buildingName, 'St. Augustine');
      expect(parsed.floorName, '3rd');
    });

    test('parses raw asset code and numeric DB ID fallback', () {
      final rawCode = parseScannedQrData('EL-0024');
      expect(rawCode.isRoomQr, isFalse);
      expect(rawCode.primaryCode, 'EL-0024');
      expect(rawCode.candidateCodes, ['EL-0024']);

      final rawId = parseScannedQrData('77');
      expect(rawId.isRoomQr, isFalse);
      expect(rawId.candidateCodes, ['77']);
    });

    test('parses manual room:<id> shorthand', () {
      final lower = parseScannedQrData('room:213');
      expect(lower.isRoomQr, isTrue);
      expect(lower.roomId, 213);

      final spaced = parseScannedQrData('ROOM: 12');
      expect(spaced.isRoomQr, isTrue);
      expect(spaced.roomId, 12);
    });
  });
}
