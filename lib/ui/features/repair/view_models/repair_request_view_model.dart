import 'package:flutter/foundation.dart';

import '../../../../core/constants/roles.dart';
import '../../../../core/utils/qr_parser.dart';
import '../../../../data/models/asset.dart';
import '../../../../data/models/infrastructure.dart';
import '../../../../data/models/repair_request.dart';
import '../../../../data/models/user_profile.dart';
import '../../../../data/repositories/repair_repository.dart';

class RepairStepInfo {
  const RepairStepInfo({required this.title, required this.hint});

  final String title;
  final String hint;
}

const List<RepairStepInfo> repairSteps = [
  RepairStepInfo(
    title: 'Asset & Location',
    hint: 'Scan or enter an asset code, or select a room.',
  ),
  RepairStepInfo(
    title: 'Issue Details',
    hint: 'Describe the problem and optionally attach a photo.',
  ),
  RepairStepInfo(
    title: 'Verify & Submit',
    hint: 'Review your request before sending it.',
  ),
];

class RepairRequestViewModel extends ChangeNotifier {
  RepairRequestViewModel({required this._repairRepository});

  final RepairRepository _repairRepository;

  List<Asset> _assets = const [];
  List<Asset> get assets => _assets;

  List<Room> _rooms = const [];
  List<Room> get rooms => _rooms;

  bool _loadingReferenceData = true;
  bool get loadingReferenceData => _loadingReferenceData;

  bool _referenceDataError = false;
  bool get referenceDataError => _referenceDataError;

  bool _isLookingUpAsset = false;
  bool get isLookingUpAsset => _isLookingUpAsset;

  int _currentStep = 0;
  int get currentStep => _currentStep;

  Asset? _selectedAsset;
  Asset? get selectedAsset => _selectedAsset;

  Room? _selectedRoom;
  Room? get selectedRoom => _selectedRoom;

  bool _roomSelectionCleared = false;
  bool get roomSelectionCleared => _roomSelectionCleared;

  String _location = '';
  String get location => _location;

  String _assetLookupInput = '';
  String get assetLookupInput => _assetLookupInput;

  String _assetLookupError = '';
  String get assetLookupError => _assetLookupError;

  String _message = '';
  String get message => _message;

  RepairImageAttachment? _image;
  RepairImageAttachment? get image => _image;

  bool _sending = false;
  bool get sending => _sending;

  String _error = '';
  String get error => _error;

  Future<void> loadReferenceData(UserProfile user) async {
    _loadingReferenceData = true;
    _referenceDataError = false;
    notifyListeners();

    try {
      final data = await _repairRepository.fetchReferenceData(user);
      _assets = data.assets;
      _rooms = data.rooms;
    } catch (_) {
      _referenceDataError = true;
    } finally {
      _loadingReferenceData = false;
      notifyListeners();
    }
  }

  void setAssetLookupInput(String value) {
    _assetLookupInput = value;
    _assetLookupError = '';
    notifyListeners();
  }

  void setLocation(String value) {
    _location = value;
    notifyListeners();
  }

  void setMessage(String value) {
    _message = value;
    if (_error.isNotEmpty && value.trim().isNotEmpty) {
      _error = '';
    }
    notifyListeners();
  }

  void setImage(RepairImageAttachment? attachment) {
    _image = attachment;
    _error = '';
    notifyListeners();
  }

  void clearError() {
    if (_error.isNotEmpty) {
      _error = '';
      notifyListeners();
    }
  }

  void selectAsset(Asset? asset) {
    if (asset == null) {
      _selectedAsset = null;
      _selectedRoom = null;
      _roomSelectionCleared = false;
      _assetLookupInput = '';
      _assetLookupError = '';
      notifyListeners();
      return;
    }

    Room? matchingRoom;
    for (final room in _rooms) {
      if (asset.roomId != null && room.id == asset.roomId) {
        matchingRoom = room;
        break;
      }
    }
    if (matchingRoom == null && asset.roomName != null) {
      final target = asset.roomName!.trim().toLowerCase();
      for (final room in _rooms) {
        if (room.name.trim().toLowerCase() == target) {
          matchingRoom = room;
          break;
        }
      }
    }

    _selectedAsset = asset;
    _selectedRoom = matchingRoom;
    _roomSelectionCleared = false;
    _location = matchingRoom != null
        ? matchingRoom.displayLocation
        : _buildAssetLocation(asset);
    _assetLookupInput = asset.assetCode ?? asset.displayCode;
    _assetLookupError = '';
    notifyListeners();
  }

  void selectRoom(Room? room) {
    if (room == null) {
      _selectedRoom = null;
      _roomSelectionCleared = true;
      notifyListeners();
      return;
    }
    _selectedRoom = room;
    _roomSelectionCleared = false;
    _location = room.displayLocation;
    notifyListeners();
  }

  Future<bool> lookupAsset(String rawInput, UserProfile user) async {
    final parsed = parseScannedQrData(rawInput);
    if (!parsed.isRoomQr &&
        parsed.assetId == null &&
        (parsed.assetCode == null || parsed.assetCode!.isEmpty) &&
        parsed.candidateCodes.isEmpty) {
      _assetLookupError = 'Enter an asset code, room QR, or paste a QR URL.';
      notifyListeners();
      return false;
    }

    // Handle Room QR URLs directly in Repair Step 1.
    if (parsed.isRoomQr && parsed.roomId != null) {
      if (!canSelectRepairRoomForUser(
        role: user.role,
        assignedRoomIds: user.roomIds,
        roomId: parsed.roomId,
      )) {
        _assetLookupError =
            'Access denied. That room is outside your assigned office scope.';
        notifyListeners();
        return false;
      }

      Room? roomMatch;
      for (final r in _rooms) {
        if (r.id == parsed.roomId) {
          roomMatch = r;
          break;
        }
      }
      if (roomMatch != null) {
        selectRoom(roomMatch);
        _assetLookupError = '';
        notifyListeners();
        return true;
      }
      selectRoom(
        Room(
          id: parsed.roomId!,
          name: parsed.roomName ?? 'Room #${parsed.roomId}',
          floorName: parsed.floorName,
          buildingName: parsed.buildingName,
        ),
      );
      _assetLookupError = '';
      notifyListeners();
      return true;
    }

    Asset? match = _findLocalMatch(parsed);
    if (match != null) {
      selectAsset(match);
      return true;
    }

    // Remote / redacted single-asset lookup (used by Teacher or when not in local list).
    _isLookingUpAsset = true;
    _assetLookupError = '';
    notifyListeners();
    try {
      match = await _repairRepository.lookupAssetForRepair(rawInput, user);
    } catch (err) {
      _assetLookupError = err.toString();
      return false;
    } finally {
      _isLookingUpAsset = false;
      notifyListeners();
    }

    if (match == null) {
      _assetLookupError = isRoomScopedRole(user.role)
          ? 'Asset not found or outside your assigned room scope.'
          : 'No matching asset found. Check the code or QR URL and try again.';
      notifyListeners();
      return false;
    }

    selectAsset(match);
    return true;
  }

  Asset? _findLocalMatch(ParsedQrData parsed) {
    if (parsed.assetCode != null && parsed.assetCode!.isNotEmpty) {
      final target = parsed.assetCode!.trim().toLowerCase();
      final targetCompact = _compact(target);
      for (final a in _assets) {
        final code = (a.assetCode ?? '').trim().toLowerCase();
        if (code == target ||
            (targetCompact.isNotEmpty && _compact(code) == targetCompact)) {
          return a;
        }
      }
    }
    if (parsed.assetId != null) {
      for (final a in _assets) {
        if (a.id == parsed.assetId) return a;
      }
    }
    for (final code in parsed.candidateCodes) {
      final lower = code.trim().toLowerCase();
      final compact = _compact(lower);
      for (final a in _assets) {
        final aCode = (a.assetCode ?? '').trim().toLowerCase();
        final serial = (a.serialNumber ?? '').trim().toLowerCase();
        if (aCode == lower ||
            serial == lower ||
            a.id.toString() == lower ||
            (compact.isNotEmpty &&
                (_compact(aCode) == compact || _compact(serial) == compact))) {
          return a;
        }
      }
    }
    return null;
  }

  bool goToNextStep() {
    if (_currentStep == 1 && _message.trim().isEmpty) {
      _error = 'Please enter an issue description before continuing.';
      notifyListeners();
      return false;
    }
    _error = '';
    if (_currentStep < repairSteps.length - 1) {
      _currentStep += 1;
    }
    notifyListeners();
    return true;
  }

  void goToPreviousStep() {
    _error = '';
    if (_currentStep > 0) {
      _currentStep -= 1;
    }
    notifyListeners();
  }

  String get effectiveRoomDisplay {
    if (_selectedRoom != null) return _selectedRoom!.name;
    if (!_roomSelectionCleared && _selectedAsset?.roomName != null) {
      return _selectedAsset!.roomName!;
    }
    return 'Not specified';
  }

  Future<({bool success, bool queuedOffline, String? error})> submit(
    UserProfile user,
  ) async {
    final cleanMessage = _message.trim();
    if (cleanMessage.isEmpty) {
      _error = 'Please enter an issue description.';
      notifyListeners();
      return (success: false, queuedOffline: false, error: _error);
    }

    _sending = true;
    _error = '';
    notifyListeners();

    try {
      final roomId = _selectedRoom?.id ??
          (_roomSelectionCleared ? null : _selectedAsset?.roomId);
      final roomName = _selectedRoom?.name ??
          (_roomSelectionCleared ? null : _selectedAsset?.roomName);
      final buildingName =
          _selectedRoom?.buildingName ?? _selectedAsset?.buildingName;

      final payload = RepairRequestPayload(
        message: cleanMessage,
        location: _location.trim(),
        assetId: _selectedAsset?.id,
        assetCode: _selectedAsset?.assetCode,
        assetName: _selectedAsset?.name,
        roomId: roomId,
        roomName: roomName,
        buildingName: buildingName,
      );

      final result = await _repairRepository.submitRepairRequest(
        payload: payload,
        user: user,
        image: _image,
      );

      _resetForm();
      return (success: true, queuedOffline: result.queuedOffline, error: null);
    } catch (err) {
      _error = err.toString();
      return (success: false, queuedOffline: false, error: _error);
    } finally {
      _sending = false;
      notifyListeners();
    }
  }

  void _resetForm() {
    _message = '';
    _image = null;
    _location = '';
    _assetLookupInput = '';
    _assetLookupError = '';
    _selectedAsset = null;
    _selectedRoom = null;
    _roomSelectionCleared = false;
    _currentStep = 0;
    _error = '';
  }

  static String _buildAssetLocation(Asset asset) {
    if (asset.location != null && asset.location!.trim().isNotEmpty) {
      return asset.location!.trim();
    }
    return [asset.buildingName, asset.roomName]
        .whereType<String>()
        .where((s) => s.trim().isNotEmpty)
        .join(' - ');
  }

  static String _compact(String? value) =>
      (value ?? '').toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
}
