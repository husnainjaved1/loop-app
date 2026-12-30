import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/demo_banner.dart';
import '../data/auth_repository.dart';
import 'auth_providers.dart';

/// Username setup — shown after signup, before the tabs.
class UsernameSetupScreen extends ConsumerStatefulWidget {
  const UsernameSetupScreen({super.key});

  @override
  ConsumerState<UsernameSetupScreen> createState() =>
      _UsernameSetupScreenState();
}

class _UsernameSetupScreenState extends ConsumerState<UsernameSetupScreen> {
  final _username = TextEditingController();
  bool _busy = false;
  String? _error;
  bool? _available;

  @override
  void dispose() {
    _username.dispose();
    super.dispose();
  }

  Future<void> _check(String value) async {
    final name = value.trim().toLowerCase();
    if (!isValidUsername(name)) {
      setState(() => _available = null);
      return;
    }
    final free = await ref
        .read(authRepositoryProvider)
        .isUsernameAvailable(name);
    if (mounted && _username.text.trim().toLowerCase() == name) {
      setState(() => _available = free);
    }
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .setUsername(_username.text.trim().toLowerCase());
      // Router moves to Home once the user has a username.
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Kuch ghalat ho gaya.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Username chuno')),
      body: Column(
        children: [
          const DemoBanner(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Tumhara username kya hoga?',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '3-24 characters: chhoti abc, numbers, . ya _\n'
                    'Misal: husnain.flutter',
                    style: TextStyle(color: Colors.white60),
                  ),
                  const SizedBox(height: 32),
                  TextField(
                    controller: _username,
                    autocorrect: false,
                    onChanged: _check,
                    decoration: InputDecoration(
                      hintText: 'username',
                      prefixText: '@',
                      suffixIcon: _available == null
                          ? null
                          : Icon(
                              _available! ? Icons.check_circle : Icons.cancel,
                              color: _available!
                                  ? Colors.greenAccent
                                  : Colors.redAccent,
                            ),
                    ),
                  ),
                  if (_available == false) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Ye username pehle se liya hua hai.',
                      style: TextStyle(color: Colors.redAccent),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy || _available != true ? null : _save,
                    child: _busy
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Save karo'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
