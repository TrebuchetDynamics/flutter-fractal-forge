import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_fractals/core/modules/burning_ship_degrees.dart';
import 'package:flutter_fractals/core/models/fractal_preset.dart';
import 'package:flutter_fractals/core/services/storage/preset_storage_slot.dart';

/// Module ids that were renamed. Loading presets for the new id also reads the
/// old slot, so a rename does not orphan saved presets (same rule that keeps the
/// `burning_ship_degrees` slots lossless).
const Map<String, List<String>> legacyModuleIdAliases = {
  'ostrowski_squared_16': ['neta_order16'],
};

/// Whether a visible preset can be applied to the current module, including
/// saved presets that retain ownership under a legacy storage id.
bool presetBelongsToModule(FractalPreset preset, String moduleId) =>
    preset.moduleId == moduleId ||
    (moduleId == 'burning_ship' &&
        burningShipDegrees.containsKey(preset.moduleId)) ||
    (legacyModuleIdAliases[moduleId]?.contains(preset.moduleId) ?? false);

class PresetStore {
  final SharedPreferences _prefs;

  PresetStore._(this._prefs);

  static Future<PresetStore> create() async {
    final prefs = await SharedPreferences.getInstance();
    return PresetStore._(prefs);
  }

  Future<List<FractalPreset>> loadUserPresets(String moduleId) async {
    return [
      ..._loadSlot(PresetStorageSlot(moduleId)),
      // Keep original slot ownership so rename/delete remain lossless.
      if (moduleId == 'burning_ship')
        for (final legacyId in burningShipDegrees.keys)
          ..._loadSlot(PresetStorageSlot(legacyId)),
      for (final legacyId in legacyModuleIdAliases[moduleId] ?? const <String>[])
        ..._loadSlot(PresetStorageSlot(legacyId)),
    ];
  }

  Future<void> saveUserPreset(FractalPreset preset) async {
    final slot = PresetStorageSlot(preset.moduleId);
    final presets = _loadSlot(slot);
    // Check for duplicate ID and replace if exists
    final existingIndex = presets.indexWhere((p) => p.id == preset.id);
    final List<FractalPreset> updated;
    if (existingIndex >= 0) {
      // Replace existing preset with same ID
      updated = [...presets];
      updated[existingIndex] = preset;
    } else {
      // Add new preset
      updated = [...presets, preset];
    }
    await _saveSlot(slot, updated);
  }

  Future<void> deleteUserPreset(String moduleId, String presetId) async {
    final slot = PresetStorageSlot(moduleId);
    final presets = _loadSlot(slot);
    final updated = presets.where((preset) => preset.id != presetId).toList();
    await _saveSlot(slot, updated);
  }

  Future<void> updatePreset(
    String moduleId,
    String presetId, {
    required String name,
  }) async {
    final slot = PresetStorageSlot(moduleId);
    final presets = _loadSlot(slot);
    final index = presets.indexWhere((p) => p.id == presetId);
    if (index < 0) return;
    final updated = [...presets];
    updated[index] = presets[index].copyWith(name: name);
    await _saveSlot(slot, updated);
  }

  List<FractalPreset> _loadSlot(PresetStorageSlot slot) {
    final payload = _prefs.get(slot.key);
    return slot.decode(payload is String ? payload : null);
  }

  Future<void> _saveSlot(
    PresetStorageSlot slot,
    List<FractalPreset> presets,
  ) async {
    final previous = _prefs.get(slot.key);
    await _prefs.setString(
      slot.key,
      slot.encode(
        presets,
        previousPayload: previous is String ? previous : null,
      ),
    );
  }
}
