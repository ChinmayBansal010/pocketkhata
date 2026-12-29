import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Text, TextStyle, TextAlign;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/auth_service.dart';

class SecurityLockScreen extends StatefulWidget {
  final VoidCallback onUnlocked;

  const SecurityLockScreen({super.key, required this.onUnlocked});

  @override
  State<SecurityLockScreen> createState() => _SecurityLockScreenState();
}

class _SecurityLockScreenState extends State<SecurityLockScreen> {
  static const _mpinKey = 'pocketkhata_mpin';
  static const _biometricKey = 'pocketkhata_biometric_enabled';
  static const _storage = FlutterSecureStorage();

  final LocalAuthentication _localAuth = LocalAuthentication();
  final TextEditingController _pinController = TextEditingController();

  bool _loading = true;
  bool _biometricEnabled = false;
  bool _mpinEnabled = false;
  bool _authenticating = false;
  bool _showPin = false;
  String? _error;

  Future<String?> _readValue(String key) async {
    if (kIsWeb) {
      final preferences = await SharedPreferences.getInstance();
      return preferences.getString(key);
    }
    return _storage.read(key: key);
  }

  @override
  void initState() {
    super.initState();
    _loadSecuritySettings();
  }

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _loadSecuritySettings() async {
    try {
      final pin = await _readValue(_mpinKey);
      final biometric = await _readValue(_biometricKey);
      if (!mounted) return;

      setState(() {
        _mpinEnabled = pin != null && pin.isNotEmpty;
        _biometricEnabled = biometric == 'true' && !kIsWeb;
        _loading = false;
      });

      if (!_mpinEnabled && !_biometricEnabled) {
        widget.onUnlocked();
      } else if (_biometricEnabled) {
        await _authenticateWithBiometrics();
      } else {
        setState(() => _showPin = true);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _showPin = true;
        _error = 'Unable to load security settings. Enter your MPIN.';
      });
    }
  }

  Future<void> _authenticateWithBiometrics() async {
    if (_authenticating || !_biometricEnabled || !mounted) return;

    setState(() {
      _authenticating = true;
      _error = null;
    });

    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      if (!supported || !canCheck) {
        if (mounted) {
          setState(() {
            _showPin = _mpinEnabled;
            _error = 'Biometric authentication is unavailable. Enter your MPIN.';
          });
        }
        return;
      }

      final authenticated = await _localAuth.authenticate(
        localizedReason: 'Authenticate to unlock Pocket Khata.',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );

      if (!mounted) return;
      if (authenticated) {
        widget.onUnlocked();
      } else {
        setState(() {
          _showPin = _mpinEnabled;
          _error = _mpinEnabled
              ? 'Fingerprint not verified. Enter your MPIN.'
              : 'Fingerprint authentication is required to continue.';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _showPin = _mpinEnabled;
        _error = _mpinEnabled
            ? 'Fingerprint authentication failed. Enter your MPIN.'
            : 'Fingerprint authentication failed. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _authenticating = false);
    }
  }

  Future<void> _verifyMpin() async {
    final enteredPin = _pinController.text;
    if (!RegExp(r'^\d{4}$').hasMatch(enteredPin)) {
      setState(() => _error = 'Enter your 4-digit MPIN.');
      return;
    }

    try {
      final savedPin = await _readValue(_mpinKey);
      if (!mounted) return;
      if (savedPin != null && enteredPin == savedPin) {
        widget.onUnlocked();
      } else {
        _pinController.clear();
        setState(() => _error = 'Incorrect MPIN. Please try again.');
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not verify MPIN. Please try again.');
    }
  }


  Future<void> _recoverMpin() async {
    final user = AuthService.instance.currentUser;
    if (user == null) {
      setState(() => _error = 'Account verification is unavailable. Please sign in again.');
      return;
    }

    final providers = user.providerData.map((provider) => provider.providerId).toSet();
    final supportsPassword = providers.contains('password');
    final supportsGoogle = providers.contains('google.com');
    if (!supportsPassword && !supportsGoogle) {
      setState(() => _error = 'This account does not have a supported recovery method. Please contact support.');
      return;
    }

    bool verified;
    if (supportsPassword && supportsGoogle) {
      final method = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Verify Account'),
          content: const Text('Choose how to verify your account before resetting your MPIN.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'password'),
              child: const Text('Email & Password'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'google'),
              child: const Text('Google'),
            ),
          ],
        ),
      );
      if (method == null || !mounted) return;
      verified = method == 'password'
          ? await _verifyWithPassword()
          : await _verifyWithGoogle();
    } else if (supportsPassword) {
      verified = await _verifyWithPassword();
    } else {
      verified = await _verifyWithGoogle();
    }

    if (!verified || !mounted) return;

    final newPinController = TextEditingController();
    final confirmPinController = TextEditingController();
    final newPin = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reset MPIN'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Account verified. Create a new 4-digit MPIN.'),
            const SizedBox(height: 12),
            TextField(
              controller: newPinController,
              autofocus: true,
              keyboardType: TextInputType.number,
              maxLength: 4,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'New MPIN', counterText: ''),
            ),
            TextField(
              controller: confirmPinController,
              keyboardType: TextInputType.number,
              maxLength: 4,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Confirm new MPIN', counterText: ''),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final pin = newPinController.text;
              if (RegExp(r'^\d{4}    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: const BoxDecoration(
                      color: Color(0xFFE0F2F1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.lock_rounded,
                      color: Color(0xFF008080),
                      size: 38,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Pocket Khata Locked',
                    style: TextStyle(
                      color: Color(0xFF0F172A),
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Verify your identity to continue.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 28),
                  if (_loading || _authenticating)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(color: Color(0xFF008080)),
                    ),
                  if (_showPin && !_loading) ...[
                    TextField(
                      controller: _pinController,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      obscureText: true,
                      textAlign: TextAlign.center,
                      onSubmitted: (_) => _verifyMpin(),
                      decoration: const InputDecoration(
                        labelText: 'Enter 4-digit MPIN',
                        counterText: '',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _verifyMpin,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF008080),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: const Text('Unlock'),
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(0xFFDC2626)),
                    ),
                  ],
                  if (_mpinEnabled || _biometricEnabled) ...[
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _recoverMpin,
                      child: const Text('Forgot MPIN / Cannot use fingerprint?'),
                    ),
                  ],
                  if (_biometricEnabled && !_authenticating) ...[
                    const SizedBox(height: 16),
                    TextButton.icon(
                      onPressed: _authenticateWithBiometrics,
                      icon: const Icon(Icons.fingerprint_rounded),
                      label: const Text('Try fingerprint again'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
).hasMatch(pin) &&
                  pin == confirmPinController.text) {
                Navigator.pop(dialogContext, pin);
              }
            },
            child: const Text('Save MPIN'),
          ),
        ],
      ),
    );
    newPinController.dispose();
    confirmPinController.dispose();

    if (newPin == null || !mounted) return;
    try {
      if (kIsWeb) {
        final preferences = await SharedPreferences.getInstance();
        await preferences.setString(_mpinKey, newPin);
      } else {
        await _storage.write(key: _mpinKey, value: newPin);
      }
      setState(() {
        _mpinEnabled = true;
        _showPin = true;
        _pinController.clear();
        _error = 'MPIN reset successfully. Enter your new MPIN to unlock.';
      });
    } catch (_) {
      setState(() => _error = 'Could not save the new MPIN. Please try again.');
    }
  }

  Future<bool> _verifyWithPassword() async {
    final controller = TextEditingController();
    final password = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Verify Password'),
        content: TextField(
          controller: controller,
          autofocus: true,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Account password'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Verify'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (password == null || password.isEmpty || !mounted) return false;
    try {
      await AuthService.instance.reauthenticateWithPassword(password);
      return true;
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Account verification failed. Check your password and try again.');
      }
      return false;
    }
  }

  Future<bool> _verifyWithGoogle() async {
    try {
      await AuthService.instance.reauthenticateWithGoogle();
      return true;
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Google account verification failed. Please try again.');
      }
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: const BoxDecoration(
                      color: Color(0xFFE0F2F1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.lock_rounded,
                      color: Color(0xFF008080),
                      size: 38,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Pocket Khata Locked',
                    style: TextStyle(
                      color: Color(0xFF0F172A),
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Verify your identity to continue.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 28),
                  if (_loading || _authenticating)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(color: Color(0xFF008080)),
                    ),
                  if (_showPin && !_loading) ...[
                    TextField(
                      controller: _pinController,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      obscureText: true,
                      textAlign: TextAlign.center,
                      onSubmitted: (_) => _verifyMpin(),
                      decoration: const InputDecoration(
                        labelText: 'Enter 4-digit MPIN',
                        counterText: '',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _verifyMpin,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF008080),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: const Text('Unlock'),
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(0xFFDC2626)),
                    ),
                  ],
                  if (_biometricEnabled && !_authenticating) ...[
                    const SizedBox(height: 16),
                    TextButton.icon(
                      onPressed: _authenticateWithBiometrics,
                      icon: const Icon(Icons.fingerprint_rounded),
                      label: const Text('Try fingerprint again'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
