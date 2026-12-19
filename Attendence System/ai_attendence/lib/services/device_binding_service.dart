import 'package:uuid/uuid.dart';
import 'storage_service.dart';

class DeviceBindingService {
  static const String _deviceIdKey = "trusted_device_id";

  /// Returns existing device ID or generates a secure local hardware uuid
  static Future<String> getDeviceId() async {
    String? storedId = await StorageService.getString(_deviceIdKey);
    if (storedId == null || storedId.isEmpty) {
      storedId = "DEV-${const Uuid().v4().substring(0, 13).toUpperCase()}";
      await StorageService.setString(_deviceIdKey, storedId);
      print("==================================================");
      print(">>> [NEW DEVICE ID GENERATED]: $storedId");
      print("==================================================");
    } else {
      print("==================================================");
      print(">>> [CURRENT DEVICE ID]: $storedId");
      print("==================================================");
    }
    return storedId;
  }

  /// Verifies whether the current device matches the user's bound device ID
  static Future<bool> isDeviceBound(String? userBoundDeviceId) async {
    if (userBoundDeviceId == null || userBoundDeviceId.isEmpty) {
      return false;
    }
    final currentDeviceId = await getDeviceId();
    print(">>> [DEVICE BINDING CHECK] Current: $currentDeviceId | Bound: $userBoundDeviceId");
    return currentDeviceId == userBoundDeviceId;
  }

  /// Unbinds the trusted device
  static Future<void> unbindDevice() async {
    await StorageService.remove(_deviceIdKey);
    print(">>> [DEVICE UNBOUND]: Local device ID removed");
  }
}
