import 'package:local_auth/local_auth.dart';

abstract interface class BiometricGate {
  Future<bool> available();
  Future<bool> authenticate(String reason);
}

class DeviceBiometrics implements BiometricGate {
  final LocalAuthentication _auth = LocalAuthentication();
  @override
  Future<bool> available() async {
    try {
      return await _auth.canCheckBiometrics &&
          (await _auth.getAvailableBiometrics()).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
        persistAcrossBackgrounding: false,
      );
    } on LocalAuthException {
      throw const FormatException(
        'Biometric authentication is unavailable or locked. Use your account password.',
      );
    }
  }
}
