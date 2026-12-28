import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import '../services/auth_service.dart';

class SettingsScreen extends StatefulWidget {
  final String uid;

  const SettingsScreen({super.key, required this.uid});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static final _storage = FlutterSecureStorage();

  Future<String?> _readValue(String key) async {
    if (kIsWeb) {
      final preferences = await SharedPreferences.getInstance();
      return preferences.getString(key);
    }
    return _storage.read(key: key);
  }

  Future<void> _writeValue(String key, String value) async {
    if (kIsWeb) {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(key, value);
      return;
    }
    await _storage.write(key: key, value: value);
  }

  Future<void> _deleteValue(String key) async {
    if (kIsWeb) {
      final preferences = await SharedPreferences.getInstance();
      await preferences.remove(key);
      return;
    }
    await _storage.delete(key: key);
  }
  static const _mpinKey = 'pocketkhata_mpin';
  static const _biometricKey = 'pocketkhata_biometric_enabled';
  final LocalAuthentication _localAuth = LocalAuthentication();

  bool _mpinEnabled = false;
  bool _biometricEnabled = false;
  bool _loadingSecuritySettings = true;

  @override
  void initState() {
    super.initState();
    _loadSecuritySettings();
  }

  Future<void> _loadSecuritySettings() async {
    final mpin = await _readValue(_mpinKey);
    final biometric = await _readValue(_biometricKey);
    if (!mounted) return;
    setState(() {
      _mpinEnabled = mpin != null && mpin.isNotEmpty;
      _biometricEnabled = biometric == 'true';
      _loadingSecuritySettings = false;
    });
  }

  Future<void> _sendPasswordReset(BuildContext context) async {
    final email = AuthService.instance.currentUser?.email ?? '';
    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No email address is linked to this account.')),
      );
      return;
    }
    try {
      await AuthService.instance.sendPasswordResetEmail(email);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF16A34A),
          content: Text('Password reset link sent to $email.'),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFDC2626),
          content: Text('Could not send reset email: ${error.toString().split(']').last.trim()}'),
        ),
      );
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<String?> _askForPin({
    required String title,
    required String message,
    bool confirm = false,
  }) async {
    final pinController = TextEditingController();
    final confirmController = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message),
              const SizedBox(height: 14),
              TextField(
                controller: pinController,
                autofocus: true,
                keyboardType: TextInputType.number,
                maxLength: 4,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: '4-digit MPIN',
                  counterText: '',
                  border: OutlineInputBorder(),
                ),
              ),
              if (confirm) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: confirmController,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Confirm MPIN',
                    counterText: '',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final pin = pinController.text;
                if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
                  setDialogState(() {});
                  return;
                }
                if (confirm && confirmController.text != pin) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('MPIN entries do not match')),
                  );
                  return;
                }
                Navigator.pop(dialogContext, pin);
              },
              child: const Text('Continue'),
            ),
          ],
        ),
      ),
    );
    pinController.dispose();
    confirmController.dispose();
    return result;
  }

  Future<void> _toggleMpin(bool enabled) async {
    if (enabled) {
      final pin = await _askForPin(
        title: 'Set MPIN',
        message: 'Create a 4-digit MPIN to secure your account.',
        confirm: true,
      );
      if (pin == null) return;
      await _writeValue(_mpinKey, pin);
      if (mounted) setState(() => _mpinEnabled = true);
      _showMessage('4-digit MPIN activated.');
    } else {
      final savedPin = await _readValue(_mpinKey);
      final pin = await _askForPin(
        title: 'Deactivate MPIN',
        message: 'Enter your current MPIN to deactivate it.',
      );
      if (pin == null) return;
      if (pin != savedPin) {
        _showMessage('Incorrect MPIN.');
        return;
      }
      await _deleteValue(_mpinKey);
      if (mounted) setState(() => _mpinEnabled = false);
      _showMessage('MPIN deactivated.');
    }
  }

  Future<void> _changeMpin() async {
    final savedPin = await _readValue(_mpinKey);
    if (savedPin == null) {
      _showMessage('Activate MPIN before changing it.');
      return;
    }
    final currentPin = await _askForPin(
      title: 'Verify Current MPIN',
      message: 'Enter your existing 4-digit MPIN.',
    );
    if (currentPin == null) return;
    if (currentPin != savedPin) {
      _showMessage('Incorrect current MPIN.');
      return;
    }
    final newPin = await _askForPin(
      title: 'Change MPIN',
      message: 'Enter and confirm your new 4-digit MPIN.',
      confirm: true,
    );
    if (newPin == null) return;
    await _writeValue(_mpinKey, newPin);
    _showMessage('MPIN changed successfully.');
  }

  Future<void> _toggleBiometric(bool enabled) async {
    if (kIsWeb) {
      _showMessage('Fingerprint Login is available in the Android app, not the web version.');
      return;
    }
    if (enabled) {
      try {
        final supported = await _localAuth.isDeviceSupported();
        final canCheck = await _localAuth.canCheckBiometrics;
        if (!supported || !canCheck) {
          _showMessage('Biometric authentication is not available on this device.');
          return;
        }
        final authenticated = await _localAuth.authenticate(
          localizedReason: 'Verify your identity to enable Fingerprint Login.',
          options: const AuthenticationOptions(
            biometricOnly: true,
            stickyAuth: true,
          ),
        );
        if (!authenticated) return;
        await _writeValue(_biometricKey, 'true');
        if (mounted) setState(() => _biometricEnabled = true);
        _showMessage('Fingerprint Login activated.');
      } catch (error) {
        _showMessage('Could not enable biometric login: $error');
      }
    } else {
      await _writeValue(_biometricKey, 'false');
      if (mounted) setState(() => _biometricEnabled = false);
      _showMessage('Fingerprint Login deactivated.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    final name = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!.trim()
        : 'PocketKhata User';
    final email = user?.email ?? 'Email not available';
    final phone = user?.phoneNumber ?? 'Not set';
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'U';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 27,
                  backgroundColor: const Color(0xFFEDE9FE),
                  child: Text(
                    initial,
                    style: const TextStyle(
                      color: Color(0xFF7C3AED),
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hello! $name',
                        style: const TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text('Email: $email', style: const TextStyle(color: Color(0xFF64748B), fontSize: 13)),
                      const SizedBox(height: 3),
                      Text('Number: $phone', style: const TextStyle(color: Color(0xFF64748B), fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _settingsCard(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.pin_outlined, color: Color(0xFF008080)),
                title: const Text('MPIN', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(_mpinEnabled ? '4-digit MPIN is active' : 'Activate a 4-digit app MPIN'),
                value: _mpinEnabled,
                onChanged: _loadingSecuritySettings ? null : _toggleMpin,
                activeThumbColor: const Color(0xFF008080),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              SwitchListTile(
                secondary: const Icon(Icons.fingerprint_rounded, color: Color(0xFF008080)),
                title: const Text('Fingerprint Login', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Use device biometrics for authentication'),
                value: _biometricEnabled,
                onChanged: _loadingSecuritySettings ? null : _toggleBiometric,
                activeThumbColor: const Color(0xFF008080),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.password_rounded, color: Color(0xFF008080)),
                title: const Text('Change MPIN', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Update your 4-digit MPIN'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: _loadingSecuritySettings ? null : _changeMpin,
              ),
            ],
          ),
          const SizedBox(height: 14),
          _settingsCard(
            children: [
              ListTile(
                leading: const Icon(Icons.lock_reset_rounded, color: Color(0xFF008080)),
                title: const Text('Reset Password', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Send a password reset link to your email'),
                trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFF64748B)),
                onTap: () {
                  showDialog<void>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: const Text('Reset Password'),
                      content: Text('Send a password reset email to $email?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () {
                            Navigator.pop(dialogContext);
                            _sendPasswordReset(context);
                          },
                          child: const Text('Send Email'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _settingsCard({required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}
).hasMatch(pin)) {
                  setDialogState(() {});
                  return;
                }
                if (confirm && confirmController.text != pin) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('MPIN entries do not match')),
                  );
                  return;
                }
                Navigator.pop(dialogContext, pin);
              },
              child: const Text('Continue'),
            ),
          ],
        ),
      ),
    );
    pinController.dispose();
    confirmController.dispose();
    return result;
  }

  Future<void> _toggleMpin(bool enabled) async {
    if (enabled) {
      final pin = await _askForPin(
        title: 'Set MPIN',
        message: 'Create a 4-digit MPIN to secure your account.',
        confirm: true,
      );
      if (pin == null) return;
      await _writeValue(_mpinKey, pin);
      if (mounted) setState(() => _mpinEnabled = true);
      _showMessage('4-digit MPIN activated.');
    } else {
      final savedPin = await _readValue(_mpinKey);
      final pin = await _askForPin(
        title: 'Deactivate MPIN',
        message: 'Enter your current MPIN to deactivate it.',
      );
      if (pin == null) return;
      if (pin != savedPin) {
        _showMessage('Incorrect MPIN.');
        return;
      }
      await _deleteValue(_mpinKey);
      if (mounted) setState(() => _mpinEnabled = false);
      _showMessage('MPIN deactivated.');
    }
  }

  Future<void> _changeMpin() async {
    final savedPin = await _readValue(_mpinKey);
    if (savedPin == null) {
      _showMessage('Activate MPIN before changing it.');
      return;
    }
    final currentPin = await _askForPin(
      title: 'Verify Current MPIN',
      message: 'Enter your existing 4-digit MPIN.',
    );
    if (currentPin == null) return;
    if (currentPin != savedPin) {
      _showMessage('Incorrect current MPIN.');
      return;
    }
    final newPin = await _askForPin(
      title: 'Change MPIN',
      message: 'Enter and confirm your new 4-digit MPIN.',
      confirm: true,
    );
    if (newPin == null) return;
    await _writeValue(_mpinKey, newPin);
    _showMessage('MPIN changed successfully.');
  }

  Future<void> _toggleBiometric(bool enabled) async {
    if (kIsWeb) {
      _showMessage('Fingerprint Login is available in the Android app, not the web version.');
      return;
    }
    if (enabled) {
      try {
        final supported = await _localAuth.isDeviceSupported();
        final canCheck = await _localAuth.canCheckBiometrics;
        if (!supported || !canCheck) {
          _showMessage('Biometric authentication is not available on this device.');
          return;
        }
        final authenticated = await _localAuth.authenticate(
          localizedReason: 'Verify your identity to enable Fingerprint Login.',
          options: const AuthenticationOptions(
            biometricOnly: true,
            stickyAuth: true,
          ),
        );
        if (!authenticated) return;
        await _writeValue(_biometricKey, 'true');
        if (mounted) setState(() => _biometricEnabled = true);
        _showMessage('Fingerprint Login activated.');
      } catch (error) {
        _showMessage('Could not enable biometric login: $error');
      }
    } else {
      await _writeValue(_biometricKey, 'false');
      if (mounted) setState(() => _biometricEnabled = false);
      _showMessage('Fingerprint Login deactivated.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    final name = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!.trim()
        : 'PocketKhata User';
    final email = user?.email ?? 'Email not available';
    final phone = user?.phoneNumber ?? 'Not set';
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'U';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 27,
                  backgroundColor: const Color(0xFFEDE9FE),
                  child: Text(
                    initial,
                    style: const TextStyle(
                      color: Color(0xFF7C3AED),
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hello! $name',
                        style: const TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text('Email: $email', style: const TextStyle(color: Color(0xFF64748B), fontSize: 13)),
                      const SizedBox(height: 3),
                      Text('Number: $phone', style: const TextStyle(color: Color(0xFF64748B), fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _settingsCard(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.pin_outlined, color: Color(0xFF008080)),
                title: const Text('MPIN', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(_mpinEnabled ? '4-digit MPIN is active' : 'Activate a 4-digit app MPIN'),
                value: _mpinEnabled,
                onChanged: _loadingSecuritySettings ? null : _toggleMpin,
                activeThumbColor: const Color(0xFF008080),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              SwitchListTile(
                secondary: const Icon(Icons.fingerprint_rounded, color: Color(0xFF008080)),
                title: const Text('Fingerprint Login', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Use device biometrics for authentication'),
                value: _biometricEnabled,
                onChanged: _loadingSecuritySettings ? null : _toggleBiometric,
                activeThumbColor: const Color(0xFF008080),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.password_rounded, color: Color(0xFF008080)),
                title: const Text('Change MPIN', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Update your 4-digit MPIN'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: _loadingSecuritySettings ? null : _changeMpin,
              ),
            ],
          ),
          const SizedBox(height: 14),
          _settingsCard(
            children: [
              ListTile(
                leading: const Icon(Icons.lock_reset_rounded, color: Color(0xFF008080)),
                title: const Text('Reset Password', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Send a password reset link to your email'),
                trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFF64748B)),
                onTap: () {
                  showDialog<void>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: const Text('Reset Password'),
                      content: Text('Send a password reset email to $email?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () {
                            Navigator.pop(dialogContext);
                            _sendPasswordReset(context);
                          },
                          child: const Text('Send Email'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _settingsCard({required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}
).hasMatch(pin)) {
                  setDialogState(() {});
                  return;
                }
                if (confirm && confirmController.text != pin) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('MPIN entries do not match')),
                  );
                  return;
                }
                Navigator.pop(dialogContext, pin);
              },
              child: const Text('Continue'),
            ),
          ],
        ),
      ),
    );
    pinController.dispose();
    confirmController.dispose();
    return result;
  }

  Future<void> _toggleMpin(bool enabled) async {
    if (enabled) {
      final pin = await _askForPin(
        title: 'Set MPIN',
        message: 'Create a 4-digit MPIN to secure your account.',
        confirm: true,
      );
      if (pin == null) return;
      await _writeValue(_mpinKey, pin);
      if (mounted) setState(() => _mpinEnabled = true);
      _showMessage('4-digit MPIN activated.');
    } else {
      final savedPin = await _readValue(_mpinKey);
      final pin = await _askForPin(
        title: 'Deactivate MPIN',
        message: 'Enter your current MPIN to deactivate it.',
      );
      if (pin == null) return;
      if (pin != savedPin) {
        _showMessage('Incorrect MPIN.');
        return;
      }
      await _deleteValue(_mpinKey);
      if (mounted) setState(() => _mpinEnabled = false);
      _showMessage('MPIN deactivated.');
    }
  }

  Future<void> _changeMpin() async {
    final savedPin = await _readValue(_mpinKey);
    if (savedPin == null) {
      _showMessage('Activate MPIN before changing it.');
      return;
    }
    final currentPin = await _askForPin(
      title: 'Verify Current MPIN',
      message: 'Enter your existing 4-digit MPIN.',
    );
    if (currentPin == null) return;
    if (currentPin != savedPin) {
      _showMessage('Incorrect current MPIN.');
      return;
    }
    final newPin = await _askForPin(
      title: 'Change MPIN',
      message: 'Enter and confirm your new 4-digit MPIN.',
      confirm: true,
    );
    if (newPin == null) return;
    await _writeValue(_mpinKey, newPin);
    _showMessage('MPIN changed successfully.');
  }

  Future<void> _toggleBiometric(bool enabled) async {
    if (kIsWeb) {
      _showMessage('Fingerprint Login is available in the Android app, not the web version.');
      return;
    }
    if (enabled) {
      try {
        final supported = await _localAuth.isDeviceSupported();
        final canCheck = await _localAuth.canCheckBiometrics;
        if (!supported || !canCheck) {
          _showMessage('Biometric authentication is not available on this device.');
          return;
        }
        final authenticated = await _localAuth.authenticate(
          localizedReason: 'Verify your identity to enable Fingerprint Login.',
          options: const AuthenticationOptions(
            biometricOnly: true,
            stickyAuth: true,
          ),
        );
        if (!authenticated) return;
        await _writeValue(_biometricKey, 'true');
        if (mounted) setState(() => _biometricEnabled = true);
        _showMessage('Fingerprint Login activated.');
      } catch (error) {
        _showMessage('Could not enable biometric login: $error');
      }
    } else {
      await _writeValue(_biometricKey, 'false');
      if (mounted) setState(() => _biometricEnabled = false);
      _showMessage('Fingerprint Login deactivated.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    final name = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!.trim()
        : 'PocketKhata User';
    final email = user?.email ?? 'Email not available';
    final phone = user?.phoneNumber ?? 'Not set';
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'U';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 27,
                  backgroundColor: const Color(0xFFEDE9FE),
                  child: Text(
                    initial,
                    style: const TextStyle(
                      color: Color(0xFF7C3AED),
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hello! $name',
                        style: const TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text('Email: $email', style: const TextStyle(color: Color(0xFF64748B), fontSize: 13)),
                      const SizedBox(height: 3),
                      Text('Number: $phone', style: const TextStyle(color: Color(0xFF64748B), fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _settingsCard(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.pin_outlined, color: Color(0xFF008080)),
                title: const Text('MPIN', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(_mpinEnabled ? '4-digit MPIN is active' : 'Activate a 4-digit app MPIN'),
                value: _mpinEnabled,
                onChanged: _loadingSecuritySettings ? null : _toggleMpin,
                activeThumbColor: const Color(0xFF008080),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              SwitchListTile(
                secondary: const Icon(Icons.fingerprint_rounded, color: Color(0xFF008080)),
                title: const Text('Fingerprint Login', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Use device biometrics for authentication'),
                value: _biometricEnabled,
                onChanged: _loadingSecuritySettings ? null : _toggleBiometric,
                activeThumbColor: const Color(0xFF008080),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.password_rounded, color: Color(0xFF008080)),
                title: const Text('Change MPIN', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Update your 4-digit MPIN'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: _loadingSecuritySettings ? null : _changeMpin,
              ),
            ],
          ),
          const SizedBox(height: 14),
          _settingsCard(
            children: [
              ListTile(
                leading: const Icon(Icons.lock_reset_rounded, color: Color(0xFF008080)),
                title: const Text('Reset Password', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Send a password reset link to your email'),
                trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFF64748B)),
                onTap: () {
                  showDialog<void>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: const Text('Reset Password'),
                      content: Text('Send a password reset email to $email?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () {
                            Navigator.pop(dialogContext);
                            _sendPasswordReset(context);
                          },
                          child: const Text('Send Email'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _settingsCard({required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}
).hasMatch(pin)) {
                  setDialogState(() {});
                  return;
                }
                if (confirm && confirmController.text != pin) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('MPIN entries do not match')),
                  );
                  return;
                }
                Navigator.pop(dialogContext, pin);
              },
              child: const Text('Continue'),
            ),
          ],
        ),
      ),
    );
    pinController.dispose();
    confirmController.dispose();
    return result;
  }

  Future<void> _toggleMpin(bool enabled) async {
    if (enabled) {
      final pin = await _askForPin(
        title: 'Set MPIN',
        message: 'Create a 4-digit MPIN to secure your account.',
        confirm: true,
      );
      if (pin == null) return;
      await _writeValue(_mpinKey, pin);
      if (mounted) setState(() => _mpinEnabled = true);
      _showMessage('4-digit MPIN activated.');
    } else {
      final savedPin = await _readValue(_mpinKey);
      final pin = await _askForPin(
        title: 'Deactivate MPIN',
        message: 'Enter your current MPIN to deactivate it.',
      );
      if (pin == null) return;
      if (pin != savedPin) {
        _showMessage('Incorrect MPIN.');
        return;
      }
      await _deleteValue(_mpinKey);
      if (mounted) setState(() => _mpinEnabled = false);
      _showMessage('MPIN deactivated.');
    }
  }

  Future<void> _changeMpin() async {
    final savedPin = await _readValue(_mpinKey);
    if (savedPin == null) {
      _showMessage('Activate MPIN before changing it.');
      return;
    }
    final currentPin = await _askForPin(
      title: 'Verify Current MPIN',
      message: 'Enter your existing 4-digit MPIN.',
    );
    if (currentPin == null) return;
    if (currentPin != savedPin) {
      _showMessage('Incorrect current MPIN.');
      return;
    }
    final newPin = await _askForPin(
      title: 'Change MPIN',
      message: 'Enter and confirm your new 4-digit MPIN.',
      confirm: true,
    );
    if (newPin == null) return;
    await _writeValue(_mpinKey, newPin);
    _showMessage('MPIN changed successfully.');
  }

  Future<void> _toggleBiometric(bool enabled) async {
    if (kIsWeb) {
      _showMessage('Fingerprint Login is available in the Android app, not the web version.');
      return;
    }
    if (enabled) {
      try {
        final supported = await _localAuth.isDeviceSupported();
        final canCheck = await _localAuth.canCheckBiometrics;
        if (!supported || !canCheck) {
          _showMessage('Biometric authentication is not available on this device.');
          return;
        }
        final authenticated = await _localAuth.authenticate(
          localizedReason: 'Verify your identity to enable Fingerprint Login.',
          options: const AuthenticationOptions(
            biometricOnly: true,
            stickyAuth: true,
          ),
        );
        if (!authenticated) return;
        await _writeValue(_biometricKey, 'true');
        if (mounted) setState(() => _biometricEnabled = true);
        _showMessage('Fingerprint Login activated.');
      } catch (error) {
        _showMessage('Could not enable biometric login: $error');
      }
    } else {
      await _writeValue(_biometricKey, 'false');
      if (mounted) setState(() => _biometricEnabled = false);
      _showMessage('Fingerprint Login deactivated.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    final name = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!.trim()
        : 'PocketKhata User';
    final email = user?.email ?? 'Email not available';
    final phone = user?.phoneNumber ?? 'Not set';
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'U';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 27,
                  backgroundColor: const Color(0xFFEDE9FE),
                  child: Text(
                    initial,
                    style: const TextStyle(
                      color: Color(0xFF7C3AED),
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hello! $name',
                        style: const TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text('Email: $email', style: const TextStyle(color: Color(0xFF64748B), fontSize: 13)),
                      const SizedBox(height: 3),
                      Text('Number: $phone', style: const TextStyle(color: Color(0xFF64748B), fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _settingsCard(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.pin_outlined, color: Color(0xFF008080)),
                title: const Text('MPIN', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(_mpinEnabled ? '4-digit MPIN is active' : 'Activate a 4-digit app MPIN'),
                value: _mpinEnabled,
                onChanged: _loadingSecuritySettings ? null : _toggleMpin,
                activeThumbColor: const Color(0xFF008080),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              SwitchListTile(
                secondary: const Icon(Icons.fingerprint_rounded, color: Color(0xFF008080)),
                title: const Text('Fingerprint Login', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Use device biometrics for authentication'),
                value: _biometricEnabled,
                onChanged: _loadingSecuritySettings ? null : _toggleBiometric,
                activeThumbColor: const Color(0xFF008080),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.password_rounded, color: Color(0xFF008080)),
                title: const Text('Change MPIN', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Update your 4-digit MPIN'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: _loadingSecuritySettings ? null : _changeMpin,
              ),
            ],
          ),
          const SizedBox(height: 14),
          _settingsCard(
            children: [
              ListTile(
                leading: const Icon(Icons.lock_reset_rounded, color: Color(0xFF008080)),
                title: const Text('Reset Password', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Send a password reset link to your email'),
                trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFF64748B)),
                onTap: () {
                  showDialog<void>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: const Text('Reset Password'),
                      content: Text('Send a password reset email to $email?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () {
                            Navigator.pop(dialogContext);
                            _sendPasswordReset(context);
                          },
                          child: const Text('Send Email'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _settingsCard({required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}
