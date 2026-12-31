import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/settings_provider.dart';
import '../../providers/stand_auth_provider.dart';
import '../../providers/stand_bookings_provider.dart';
import '../../models/user_settings.dart';
import 'accent_section.dart';
import '../../widgets/content_width.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/ios_glass.dart';
import '../../widgets/section_header.dart';
import '../../widgets/undo_snack_bar.dart';
import '../../widgets/update_bar.dart';
import 'backup_section.dart';
import '../../widgets/row_group.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String? _versionLabel;
  bool _checkingUpdate = false;

  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() {
        _versionLabel = 'Версия ${info.version} (${info.buildNumber})';
      });
    } catch (_) {
      // PackageInfo can fail on some platforms — show no version then.
    }
  }

  Future<void> _checkUpdate() async {
    setState(() => _checkingUpdate = true);
    final found = await UpdateBar.checkNow();
    if (!mounted) return;
    setState(() => _checkingUpdate = false);
    if (found == true) return; // версию покажет UpdateBar
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          found == false
              ? 'У вас последняя версия'
              : 'Не удалось проверить обновления. Проверьте интернет.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final android = defaultTargetPlatform == TargetPlatform.android;
    return Scaffold(
      appBar: const CustomAppBar(title: 'Настройки'),
      body: ContentWidth(
        child: Consumer<SettingsProvider>(
          builder: (context, settingsProvider, child) {
            final currentType = settingsProvider.settings.serviceType;

            // Не ListView: «Приложение» внизу должно оставаться в дереве.
            return SingleChildScrollView(
              padding: EdgeInsets.only(bottom: 16 + tabBarInset(context)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionHeader('Служение'),
                  RowGroup(
                    children: [
                      for (final (type, title, subtitle) in _serviceTypes)
                        _buildServiceTypeOption(
                          context,
                          type,
                          title,
                          subtitle,
                          currentType,
                          settingsProvider,
                        ),
                    ],
                  ),
                  const AccentSection(),
                  const SectionHeader('Стенд'),
                  _buildStandAccountSection(context, settingsProvider),
                  const SectionHeader('Приложение'),
                  RowGroup(
                    children: [
                      if (android)
                        ListTile(
                          leading: const Icon(Icons.system_update_outlined),
                          title: Text(
                            _checkingUpdate
                                ? 'Проверяем…'
                                : 'Проверить обновления',
                          ),
                          subtitle: _versionLabel == null
                              ? null
                              : Text(_versionLabel!),
                          enabled: !_checkingUpdate,
                          onTap: _checkingUpdate ? null : _checkUpdate,
                        )
                      else if (_versionLabel != null)
                        ListTile(
                          leading: const Icon(Icons.info_outline),
                          title: Text(_versionLabel!),
                        ),
                      ListTile(
                        leading: const Icon(Icons.policy_outlined),
                        title: const Text('Политика конфиденциальности'),
                        trailing: const Icon(Icons.open_in_new),
                        onTap: () => _openPrivacyPolicy(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const BackupSection(),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  static const _serviceTypes = [
    (ServiceType.publisher, 'Возвещатель', 'Без нормы'),
    (ServiceType.auxiliaryPioneer, 'Подсобный пионер', '30 часов в месяц'),
    (
      ServiceType.regularPioneer,
      'Общий пионер',
      '50 часов в месяц · 600 в год',
    ),
    (
      ServiceType.specialPioneer,
      'Специальный пионер',
      '100 часов в месяц · 1200 в год',
    ),
  ];

  Future<void> _openPrivacyPolicy(BuildContext context) async {
    final uri = Uri.parse('https://dcdie.github.io/timeserve/privacy.html');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Не удалось открыть: $uri')));
      }
    }
  }

  Widget _buildStandAccountSection(
    BuildContext context,
    SettingsProvider settingsProvider,
  ) {
    final settings = settingsProvider.settings;
    final colors = Theme.of(context).colorScheme;
    if (settings.isSignedInToStand) {
      final who = settings.standSession != null
          ? settings.standDisplayName ?? ''
          : 'Сайт: ${settings.standWebsiteUrl}\n'
                'Пользователь: ${settings.standUsername}';
      return RowGroup(
        children: [
          ListTile(
            leading: const Icon(Icons.account_circle_outlined),
            title: const Text('Выполнен вход'),
            subtitle: who.isEmpty ? null : Text(who),
            trailing: TextButton(
              onPressed: () => _confirmLogout(context),
              child: const Text('Выйти'),
            ),
          ),
        ],
      );
    }
    final auth = context.watch<StandAuthProvider>();
    final bookings = context.watch<StandBookingsProvider>();
    final error =
        auth.error ?? (bookings.sessionExpired ? bookings.error : null);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Войдите в аккаунт стенда, чтобы просматривать свои записи',
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          if (auth.state == StandLoginState.idle) ...[
            if (error != null) ...[
              Semantics(
                liveRegion: true,
                child: Text(error, style: TextStyle(color: colors.error)),
              ),
              const SizedBox(height: 8),
            ],
            FilledButton.icon(
              onPressed: auth.login,
              icon: const Icon(Icons.login),
              label: const Text('Войти через Telegram'),
            ),
          ] else ...[
            Row(
              children: [
                // Подтверждение в Telegram может идти долго.
                SizedBox.square(
                  dimension: 24,
                  child: auth.state == StandLoginState.waiting
                      ? const CircularProgressIndicator(strokeWidth: 2)
                      : const LoadingIndicator(),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      auth.state == StandLoginState.waiting
                          ? 'Ждём подтверждения в Telegram…'
                          : 'Входим…',
                    ),
                  ),
                ),
              ],
            ),
            if (auth.state == StandLoginState.waiting)
              Wrap(
                children: [
                  TextButton(
                    onPressed: auth.login,
                    child: const Text('Открыть снова'),
                  ),
                  TextButton(
                    onPressed: () => auth.login(browser: true),
                    child: const Text('Войти через браузер'),
                  ),
                  TextButton(
                    onPressed: auth.cancel,
                    child: const Text('Отмена'),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Выйти из аккаунта стенда?'),
        content: const Text(
          'Чтобы видеть свои записи, нужно будет войти снова.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              'Выйти',
              style: TextStyle(
                color: Theme.of(dialogContext).colorScheme.error,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    context.read<StandAuthProvider>().logout();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Выход выполнен')));
  }

  Widget _buildServiceTypeOption(
    BuildContext context,
    ServiceType type,
    String title,
    String subtitle,
    ServiceType currentType,
    SettingsProvider provider,
  ) {
    final isSelected = type == currentType;
    final colors = Theme.of(context).colorScheme;

    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: isSelected,
      child: ListTile(
        leading: Icon(
          isSelected
              ? Icons.radio_button_checked
              : Icons.radio_button_unchecked,
          color: isSelected ? colors.primary : colors.onSurfaceVariant,
        ),
        title: Text(title),
        subtitle: Text(subtitle),
        onTap: () {
          if (isSelected) return;
          provider.updateServiceType(type);
          showUndoSnackBar(
            ScaffoldMessenger.of(context),
            'Настройки сохранены',
            () => provider.updateServiceType(currentType),
          );
        },
      ),
    );
  }
}
