import 'package:material_ui/material_ui.dart';
import '../../data/services/secure_storage_service.dart';

class ThemeController extends ChangeNotifier {
  ThemeController({required this._storage});

  static const String _storageKey = 'theme_mode';
  final KeyValueStorage _storage;

  ThemeMode _themeMode = ThemeMode.system;
  ThemeMode get themeMode => _themeMode;

  Future<void> load() async {
    try {
      final saved = await _storage.read(_storageKey);
      switch (saved) {
        case 'light':
          _themeMode = ThemeMode.light;
        case 'dark':
          _themeMode = ThemeMode.dark;
        default:
          _themeMode = ThemeMode.system;
      }
      notifyListeners();
    } catch (_) {
      // Default to system theme on storage errors
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    final serialized = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    try {
      await _storage.write(_storageKey, serialized);
    } catch (_) {}
  }

  Future<void> toggle(Brightness currentPlatformBrightness) async {
    final isCurrentlyDark = _themeMode == ThemeMode.dark ||
        (_themeMode == ThemeMode.system &&
            currentPlatformBrightness == Brightness.dark);
    await setThemeMode(isCurrentlyDark ? ThemeMode.light : ThemeMode.dark);
  }
}
