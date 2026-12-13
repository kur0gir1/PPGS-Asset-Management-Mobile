import 'dart:convert';

class ParsedQrData {
  const ParsedQrData({
    required this.primaryCode,
    required this.candidateCodes,
    this.assetId,
    this.assetCode,
    this.isRoomQr = false,
    this.roomId,
    this.roomName,
    this.buildingName,
    this.floorName,
  });

  final String primaryCode;
  final List<String> candidateCodes;
  final int? assetId;
  final String? assetCode;
  final bool isRoomQr;
  final int? roomId;
  final String? roomName;
  final String? buildingName;
  final String? floorName;
}

const Set<String> _skipPathSegments = {
  'assets',
  'asset',
  'dashboard',
  'details',
  'view',
  'edit',
  'show',
  'resource',
  'resources',
  'http:',
  'https:',
  'api',
  'areas',
  'inventory',
  'room',
  'rooms',
};

int? _tryPositiveInt(Object? raw) {
  if (raw == null) return null;
  final parsed = int.tryParse(raw.toString().trim());
  return (parsed != null && parsed > 0) ? parsed : null;
}

String? _nonEmptyString(Object? raw) {
  if (raw == null) return null;
  final s = raw.toString().trim();
  return s.isEmpty ? null : s;
}

/// Parses all 8 QR/barcode formats used across Assetory web, tag stickers,
/// room inventory sheets, deep links, JSON payloads, and raw codes.
ParsedQrData parseScannedQrData(String rawData) {
  final trimmed = rawData.trim();
  if (trimmed.isEmpty) {
    return const ParsedQrData(primaryCode: '', candidateCodes: []);
  }

  final candidateCodes = <String>[];
  int? explicitAssetId;
  String? explicitAssetCode;
  bool isRoomQr = false;
  int? roomId;
  String? roomName;
  String? buildingName;
  String? floorName;

  void addCandidate(Object? val) {
    final s = _nonEmptyString(val);
    if (s != null && !candidateCodes.contains(s)) {
      candidateCodes.add(s);
    }
  }

  // 0. JSON payload (including nested url/deep_link/deepLink)
  if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map<String, dynamic>) {
        if (decoded['room_id'] != null || decoded['roomId'] != null) {
          isRoomQr = true;
          roomId = _tryPositiveInt(decoded['room_id'] ?? decoded['roomId']) ?? roomId;
          final hasAssetCode = decoded['asset_code'] != null || decoded['assetCode'] != null;
          roomName = _nonEmptyString(
                decoded['room_name'] ??
                    decoded['roomName'] ??
                    (!hasAssetCode ? decoded['name'] : null),
              ) ??
              roomName;
          buildingName =
              _nonEmptyString(decoded['building_name'] ?? decoded['buildingName']) ??
                  buildingName;
          floorName =
              _nonEmptyString(decoded['floor_name'] ?? decoded['floorName']) ??
                  floorName;
        }

        final code = _nonEmptyString(
          decoded['asset_code'] ?? decoded['assetCode'] ?? decoded['code'],
        );
        if (code != null) {
          explicitAssetCode = code;
          addCandidate(code);
        }

        final rawId = decoded['id'] ?? decoded['asset_id'] ?? decoded['assetId'];
        if (rawId != null) {
          explicitAssetId = _tryPositiveInt(rawId) ?? explicitAssetId;
          addCandidate(rawId);
        }

        for (final key in ['url', 'deep_link', 'deepLink']) {
          final target = _nonEmptyString(decoded[key]);
          if (target != null) {
            final nested = parseScannedQrData(target);
            for (final c in nested.candidateCodes) {
              addCandidate(c);
            }
            explicitAssetCode ??= nested.assetCode;
            explicitAssetId ??= nested.assetId;
            if (nested.isRoomQr) {
              isRoomQr = true;
              roomId ??= nested.roomId;
              roomName ??= nested.roomName;
              buildingName ??= nested.buildingName;
              floorName ??= nested.floorName;
            }
          }
        }
      }
    } catch (_) {
      // Fall through if invalid JSON
    }
  }

  // 1. App deep links: assetory://... or ppgsassetmobile://...
  if (RegExp(r'^(assetory|ppgsassetmobile)://', caseSensitive: false).hasMatch(trimmed)) {
    final roomMatch = RegExp(
      r'^(?:assetory|ppgsassetmobile)://room/([^/?#]+)',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (roomMatch != null) {
      isRoomQr = true;
      roomId = _tryPositiveInt(Uri.decodeComponent(roomMatch.group(1)!)) ?? roomId;
    }

    final assetMatch = RegExp(
      r'^(?:assetory|ppgsassetmobile)://asset/([^/?#]+)',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (assetMatch != null) {
      final val = Uri.decodeComponent(assetMatch.group(1)!).trim();
      explicitAssetId = _tryPositiveInt(val) ?? explicitAssetId;
      addCandidate(val);
    }
  }

  // 1b. Manual room shorthand: room:12 / room: 12
  final roomShorthand =
      RegExp(r'^room\s*:\s*(\d+)$', caseSensitive: false).firstMatch(trimmed);
  if (roomShorthand != null) {
    isRoomQr = true;
    roomId = _tryPositiveInt(roomShorthand.group(1)) ?? roomId;
  }

  // 2. Explicit room path routes (/inventory/room/191, /dashboard/areas/room/191, /rooms/191)
  if (trimmed.contains('/')) {
    final withoutQuery = trimmed.split('?').first.split('#').first;
    final roomPathMatch = RegExp(
      r'/(?:inventory/room|dashboard/areas/room|areas/room|rooms?)/(\d+)(?:/|$)',
      caseSensitive: false,
    ).firstMatch(withoutQuery);
    if (roomPathMatch != null) {
      isRoomQr = true;
      roomId = _tryPositiveInt(roomPathMatch.group(1)) ?? roomId;
    }
  }

  // 3. URL query parameters (?q=..., ?assetId=..., ?roomId=..., ?qr=room)
  if (trimmed.contains('?')) {
    final queryPart = trimmed.substring(trimmed.indexOf('?') + 1).split('#').first;
    try {
      final params = Uri.splitQueryString(queryPart);
      final qCode = _nonEmptyString(
        params['q'] ??
            params['asset_code'] ??
            params['assetCode'] ??
            params['code'],
      );
      if (qCode != null) {
        explicitAssetCode = qCode;
        addCandidate(qCode);
      }

      final aId = _nonEmptyString(
        params['assetId'] ?? params['asset_id'] ?? params['id'],
      );
      if (aId != null) {
        explicitAssetId = _tryPositiveInt(aId) ?? explicitAssetId;
        addCandidate(aId);
      }

      final qrType = _nonEmptyString(params['qr'])?.toLowerCase();
      final rIdParam = _nonEmptyString(
        params['roomId'] ?? params['room_id'] ?? params['room'],
      );
      final isAreasRoute =
          RegExp(r'/dashboard/areas', caseSensitive: false).hasMatch(trimmed);
      final isRoomQuery = qrType == 'room' ||
          (isAreasRoute && rIdParam != null) ||
          (rIdParam != null && qCode == null && aId == null);

      if (isRoomQuery) {
        isRoomQr = true;
        if (rIdParam != null) {
          roomId = _tryPositiveInt(rIdParam) ?? roomId;
        }
        roomName ??= _nonEmptyString(
          params['name'] ?? params['roomName'] ?? params['room_name'],
        );
        buildingName ??= _nonEmptyString(
          params['building'] ?? params['buildingName'],
        );
        floorName ??= _nonEmptyString(
          params['floor'] ?? params['floorName'],
        );
      }
    } catch (_) {
      // Fallback regex extraction if query string contains malformed percent encoding
      final qMatch = RegExp(r'[?&]q=([^&#]+)').firstMatch(trimmed);
      if (qMatch != null) {
        final decoded = Uri.decodeComponent(qMatch.group(1)!).trim();
        explicitAssetCode = decoded;
        addCandidate(decoded);
      }
      final idMatch =
          RegExp(r'[?&](?:assetId|asset_id|id)=([^&#]+)').firstMatch(trimmed);
      if (idMatch != null) {
        final decoded = Uri.decodeComponent(idMatch.group(1)!).trim();
        explicitAssetId = _tryPositiveInt(decoded) ?? explicitAssetId;
        addCandidate(decoded);
      }
    }
  }

  // 4. URL path segments fallback (e.g. /dashboard/assets/view/42 or /assets/IT-0042)
  if (trimmed.contains('/') && !isRoomQr) {
    final withoutQuery = trimmed.split('?').first.split('#').first;
    final parts = withoutQuery
        .split('/')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
    for (var i = parts.length - 1; i >= 0; i--) {
      String seg;
      try {
        seg = Uri.decodeComponent(parts[i]);
      } catch (_) {
        seg = parts[i];
      }
      if (!_skipPathSegments.contains(seg.toLowerCase()) &&
          !seg.contains(':') &&
          !seg.contains('.') &&
          !RegExp(r'^localhost$', caseSensitive: false).hasMatch(seg)) {
        addCandidate(seg);
      }
    }
  }

  // 5. Raw string fallback (direct asset code or numeric DB ID)
  if (!trimmed.contains('://') && !trimmed.startsWith('{') && !isRoomQr) {
    addCandidate(trimmed);
  }

  return ParsedQrData(
    primaryCode: explicitAssetCode ??
        (candidateCodes.isNotEmpty ? candidateCodes.first : trimmed),
    candidateCodes: candidateCodes,
    assetId: explicitAssetId,
    assetCode: explicitAssetCode,
    isRoomQr: isRoomQr,
    roomId: roomId,
    roomName: roomName,
    buildingName: buildingName,
    floorName: floorName,
  );
}
