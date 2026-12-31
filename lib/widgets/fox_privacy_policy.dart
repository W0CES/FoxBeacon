import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:url_launcher/url_launcher.dart';

/// The bundled policy remains readable without Bluetooth or internet access.
/// The same source document is also published in the public repository.
class FoxPrivacyPolicyButton extends StatelessWidget {
  const FoxPrivacyPolicyButton({super.key});

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: () => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const FoxPrivacyPolicyPage()),
    ),
    icon: const Icon(Icons.privacy_tip_outlined),
    label: const Text('Privacy policy'),
  );
}

class FoxPrivacyPolicyPage extends StatefulWidget {
  const FoxPrivacyPolicyPage({super.key});

  static final onlinePolicy = Uri.parse(
    'https://w0ces.github.io/FoxBeacon/privacy.html',
  );

  @override
  State<FoxPrivacyPolicyPage> createState() => _FoxPrivacyPolicyPageState();
}

class _FoxPrivacyPolicyPageState extends State<FoxPrivacyPolicyPage> {
  late final Future<String> _policy = rootBundle.loadString('PRIVACY.md');

  Future<void> _openOnline() async {
    try {
      if (await launchUrl(
        FoxPrivacyPolicyPage.onlinePolicy,
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (_) {
      // Reading the bundled document is still possible if no browser opens.
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not open the online policy.')),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Privacy policy')),
    body: SafeArea(
      child: FutureBuilder<String>(
        future: _policy,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final theme = Theme.of(context).textTheme;
          final paragraphs = (snapshot.data ?? '')
              .split(RegExp(r'\r?\n\s*\r?\n'))
              .map((p) => p.trim())
              .where((p) => p.isNotEmpty);
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (snapshot.hasError)
                const Text(
                  'The bundled privacy policy could not be read. Open the online copy below.',
                ),
              for (final paragraph in paragraphs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: SelectableText(
                    paragraph
                        .replaceFirst(RegExp(r'^#+\s+'), '')
                        .replaceAll('**', '')
                        .replaceAll('`', ''),
                    style: paragraph.startsWith('# ')
                        ? theme.headlineSmall
                        : paragraph.startsWith('## ')
                        ? theme.titleMedium
                        : theme.bodyMedium,
                  ),
                ),
              OutlinedButton.icon(
                onPressed: _openOnline,
                icon: const Icon(Icons.open_in_new),
                label: const Text('Open online privacy policy'),
              ),
            ],
          );
        },
      ),
    ),
  );
}
