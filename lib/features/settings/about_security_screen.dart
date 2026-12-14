import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// "À propos & Sécurité" screen explaining ZKVdrive's 100% zero-knowledge
/// design, GNU GPLv3 license, and direct link to the GitHub repository.
class AboutSecurityScreen extends StatelessWidget {
  const AboutSecurityScreen({super.key});

  static final Uri githubRepoUri =
      Uri.parse('https://github.com/TMPJ-eng/ZKVdrive');

  Future<void> _openGithub(BuildContext context) async {
    final launched = await launchUrl(
      githubRepoUri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && context.mounted) {
      await Clipboard.setData(ClipboardData(text: githubRepoUri.toString()));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Lien GitHub copié dans le presse-papiers : https://github.com/TMPJ-eng/ZKVdrive',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('À propos & Sécurité')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(
                Icons.verified_user_rounded,
                size: 34,
                color: scheme.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'ZKVdrive',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Coffre-fort cloud 100 % Zero-Knowledge • Open Source',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),

          // Zero-Knowledge explanation
          const _InfoSectionCard(
            icon: Icons.enhanced_encryption_rounded,
            title: 'Architecture 100 % Zero-Knowledge',
            bullets: [
              'Aucun serveur ZKVdrive : l\'application communique directement entre votre appareil et votre propre espace cloud (Google Drive).',
              'Chiffrement intégral côté client : vos fichiers, leurs noms et votre arborescence sont chiffrés localement avant tout envoi.',
              'Dérivation locale Argon2id : votre mot de passe maître ne quitte jamais votre appareil.',
              'Chiffrement authentifié XChaCha20-Poly1305 & secretstream (blocs de 64 Ko) via libsodium : confidentialité, intégrité et faible empreinte RAM.',
              'Trousseau matériel uniquement : si la biométrie est activée, la clé maître reste protégée dans le trousseau matériel (Keychain / Keystore / Windows Hello) et n\'est jamais écrite en clair sur le disque.',
            ],
          ),
          const SizedBox(height: 12),

          // GNU GPLv3 License
          const _InfoSectionCard(
            icon: Icons.gavel_rounded,
            title: 'Licence libre GNU GPLv3',
            bullets: [
              'ZKVdrive est un logiciel libre distribué sous licence GNU General Public License v3.0 (GPLv3).',
              'Le code source est entièrement auditable, modifiable et redistribuable selon les termes de la GPLv3.',
            ],
          ),
          const SizedBox(height: 12),

          // GitHub Repository Link
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.code_rounded, color: scheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Code source & signalement de faille',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SelectableText(
                    'https://github.com/TMPJ-eng/ZKVdrive',
                    key: const Key('about_github_url_text'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontFamily: 'monospace',
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    key: const Key('about_open_github_button'),
                    onPressed: () => _openGithub(context),
                    icon: const Icon(Icons.open_in_new_rounded),
                    label: const Text('Ouvrir le dépôt GitHub'),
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

class _InfoSectionCard extends StatelessWidget {
  const _InfoSectionCard({
    required this.icon,
    required this.title,
    required this.bullets,
  });

  final IconData icon;
  final String title;
  final List<String> bullets;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: scheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final bullet in bullets) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('• ', style: TextStyle(color: scheme.primary)),
                  Expanded(
                    child: Text(
                      bullet,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
            ],
          ],
        ),
      ),
    );
  }
}
