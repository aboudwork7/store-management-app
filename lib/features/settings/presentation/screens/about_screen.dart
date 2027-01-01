import 'package:flutter/material.dart';

import 'package:store/l10n/app_localizations.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  // Update this value when changing pubspec.yaml.

  static const String _appVersion = '1.0.0+1';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          l10n.settingsAbout,
        ),
      ),

      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 700,
            ),

            child: ListView(
              padding: const EdgeInsets.all(16),

              children: [
                // Application information.

                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),

                    child: Column(
                      children: [
                        Container(
                          width: 90,
                          height: 90,

                          decoration: BoxDecoration(
                            color:
                                colors.primaryContainer,

                            borderRadius:
                                BorderRadius.circular(
                              24,
                            ),
                          ),

                          child: Icon(
                            Icons.storefront_rounded,

                            size: 48,

                            color:
                                colors.onPrimaryContainer,
                          ),
                        ),

                        const SizedBox(height: 20),

                        Text(
                          l10n.appTitle,

                          textAlign: TextAlign.center,

                          style: theme.textTheme.headlineSmall
                              ?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 8),

                        Text(
                          '${l10n.aboutVersion}: '
                          '$_appVersion',

                          style:
                              theme.textTheme.bodyMedium,
                        ),

                        const SizedBox(height: 20),

                        Text(
                          l10n.aboutDescription,

                          textAlign: TextAlign.center,

                          style:
                              theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // Technologies section.

                Text(
                  l10n.aboutTechnologies,

                  style: theme.textTheme.titleLarge
                      ?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),

                const SizedBox(height: 12),

                Card(
                  child: Column(
                    children: [
                      _TechnologyTile(
                        icon: Icons.code_rounded,

                        title: l10n.aboutFramework,

                        value: 'Flutter & Dart',
                      ),

                      const Divider(height: 1),

                      _TechnologyTile(
                        icon:
                            Icons.account_tree_outlined,

                        title:
                            l10n.aboutStateManagement,

                        value: 'Cubit / BLoC',
                      ),

                      const Divider(height: 1),

                      _TechnologyTile(
                        icon: Icons.cloud_outlined,

                        title: l10n.aboutNetworking,

                        value: 'Dio',
                      ),

                      const Divider(height: 1),

                      _TechnologyTile(
                        icon: Icons.storage_rounded,

                        title:
                            l10n.aboutLocalDatabase,

                        value: 'SQLite',
                      ),

                      const Divider(height: 1),

                      _TechnologyTile(
                        icon:
                            Icons.settings_outlined,

                        title:
                            l10n.aboutPreferences,

                        value: 'SharedPreferences',
                      ),

                      const Divider(height: 1),

                      _TechnologyTile(
                        icon: Icons.lock_outline,

                        title:
                            l10n.aboutSecureStorage,

                        value: 'Flutter Secure Storage',
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Application data source.

                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),

                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,

                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.cloud_outlined,

                              color: colors.primary,
                            ),

                            const SizedBox(width: 12),

                            Expanded(
                              child: Text(
                                l10n.aboutDataSource,

                                style: theme
                                    .textTheme.titleMedium,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        const Text(
                          'DummyJSON API',
                        ),

                        const SizedBox(height: 8),

                        Text(
                          l10n.aboutDataNotice,

                          style:
                              theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Open-source licenses.

                Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.description_outlined,
                    ),

                    title: Text(
                      l10n.aboutLicenses,
                    ),

                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                    ),

                    onTap: () {
                      showLicensePage(
                        context: context,

                        applicationName:
                            l10n.appTitle,

                        applicationVersion:
                            _appVersion,

                        applicationIcon: Icon(
                          Icons.storefront_rounded,

                          size: 48,

                          color: colors.primary,
                        ),
                      );
                    },
                  ),
                ),

                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Technology information tile.

class _TechnologyTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;

  const _TechnologyTile({
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return ListTile(
      leading: Icon(
        icon,
        color: colors.primary,
      ),

      title: Text(title),

      subtitle: Text(value),
    );
  }
}