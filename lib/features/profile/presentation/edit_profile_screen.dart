import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/demo_banner.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/presentation/auth_providers.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _displayName = TextEditingController();
  final _bio = TextEditingController();
  bool _initialized = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _displayName.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .updateProfile(
            displayName: _displayName.text.trim(),
            bio: _bio.text.trim(),
          );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Profile save ho gaya.')));
        context.pop();
      }
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Save nahi ho saka.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).value;
    if (user != null && !_initialized) {
      _displayName.text = user.displayName;
      _bio.text = user.bio;
      _initialized = true;
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: Column(
        children: [
          const DemoBanner(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: CircleAvatar(
                      radius: 44,
                      backgroundColor: const Color(0xFF232329),
                      child: const Icon(
                        Icons.person,
                        size: 48,
                        color: Colors.white54,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Photo upload Week 2 mein (Cloudflare R2 se)',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Display name',
                    style: TextStyle(color: Colors.white60),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _displayName,
                    decoration: const InputDecoration(hintText: 'Tumhara naam'),
                  ),
                  const SizedBox(height: 16),
                  const Text('Bio', style: TextStyle(color: Colors.white60)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _bio,
                    maxLines: 3,
                    maxLength: 150,
                    decoration: const InputDecoration(
                      hintText: 'Apne baare mein kuch likho',
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _error!,
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : _save,
                    child: _busy
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Save'),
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
