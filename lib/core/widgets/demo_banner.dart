import 'package:material_ui/material_ui.dart';

import '../config/app_config.dart';

/// Clearly labels demo mode so it is never mistaken for the real backend.
/// Disappears automatically once Supabase keys are supplied.
class DemoBanner extends StatelessWidget {
  const DemoBanner({super.key});

  @override
  Widget build(BuildContext context) {
    if (!AppConfig.demoMode) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: const Color(0xFF3A2E00),
      child: const Text(
        'DEMO MODE — Supabase abhi connect nahi hua. '
        'Koi bhi email + 6+ character password chalega.',
        textAlign: TextAlign.center,
        style: TextStyle(color: Color(0xFFFFD54F), fontSize: 12),
      ),
    );
  }
}
