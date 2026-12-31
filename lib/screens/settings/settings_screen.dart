import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/settings_provider.dart';
import '../../providers/stand_auth_provider.dart';
import '../../providers/stand_bookings_provider.dart';
import '../../models/user_settings.dart';
import '../../utils/status_colors.dart';
import 'accent_section.dart';
import '../../widgets/content_width.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/update_bar.dart';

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
    return Scaffold(
      appBar: CustomAppBar(
        title: 'Настройки',
      ),
      body: ContentWidth(
        child: Consumer<SettingsProvider>(
          builder: (context, settingsProvider, child) {
            final currentType = settingsProvider.settings.serviceType;
            final colors = Theme.of(context).colorScheme;

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'ТИП СЛУЖЕНИЯ',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colors.mutedText,
                      ),
                ),
                const SizedBox(height: 16),
                
                // Возвещатель
                _buildServiceTypeOption(
                  context,
                  ServiceType.publisher,
                  'Возвещатель',
                  'Без нормы',
                  currentType,
                  settingsProvider,
                ),
                
                const Divider(),
                
                // Подсобный пионер
                _buildServiceTypeOption(
                  context,
                  ServiceType.auxiliaryPioneer,
                  'Подсобный пионер',
                  '30 часов в месяц',
                  currentType,
                  settingsProvider,
                ),
                
                const Divider(),
                
                // Общий пионер
                _buildServiceTypeOption(
                  context,
                  ServiceType.regularPioneer,
                  'Общий пионер',
                  '50 часов в месяц',
                  currentType,
                  settingsProvider,
                ),
                
                const Divider(),
                
                // Специальный пионер
                _buildServiceTypeOption(
                  context,
                  ServiceType.specialPioneer,
                  'Специальный пионер',
                  '100 часов в месяц',
                  currentType,
                  settingsProvider,
                ),
                const AccentSection(),
                
                const SizedBox(height: 32),
                
                // Stand Account Section
                Text(
                  'АККАУНТ СТЕНДА',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colors.mutedText,
                      ),
                ),
                const SizedBox(height: 16),
                
                _buildStandAccountSection(context, settingsProvider),

                const SizedBox(height: 32),
                Center(
                  child: Text(
                    _versionLabel ?? '',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.mutedText,
                    ),
                  ),
                ),
                if (defaultTargetPlatform == TargetPlatform.android)
                  Center(
                    child: TextButton(
                      onPressed: _checkingUpdate ? null : _checkUpdate,
                      child: const Text('Проверить обновления'),
                    ),
                  ),
                Center(
                  child: TextButton(
                    onPressed: () => _openPrivacyPolicy(context),
                    child: const Text('Политика конфиденциальности'),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _openPrivacyPolicy(BuildContext context) async {
    final uri = Uri.parse('https://dcdie.github.io/timeserve/privacy.html');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Не удалось открыть: $uri')),
        );
      }
    }
  }

  Widget _buildStandAccountSection(BuildContext context, SettingsProvider settingsProvider) {
    final settings = settingsProvider.settings;
    final colors = Theme.of(context).colorScheme;
    if (settings.isSignedInToStand) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colors.successBackground,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: colors.successText.withValues(alpha: 0.3),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.check_circle, color: colors.successText, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Выполнен вход',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colors.successText,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (settings.standSession != null)
              Text(
                settings.standDisplayName ?? '',
                style: Theme.of(context).textTheme.bodyMedium,
              )
            else ...[
              Text(
                'Сайт: ${settings.standWebsiteUrl}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              Text(
                'Пользователь: ${settings.standUsername}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 12),
            Center(
              child: TextButton.icon(
                onPressed: () => _confirmLogout(context),
                icon: Icon(Icons.logout, color: colors.error),
                label: Text('Выйти', style: TextStyle(color: colors.error)),
              ),
            ),
          ],
        ),
      );
    } else {
      final auth = context.watch<StandAuthProvider>();
      final bookings = context.watch<StandBookingsProvider>();
      final error =
          auth.error ?? (bookings.sessionExpired ? bookings.error : null);
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colors.fieldFill,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Войдите в аккаунт стенда, чтобы просматривать свои записи',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            if (auth.state == StandLoginState.idle) ...[
              if (error != null) ...[
                Semantics(
                  liveRegion: true,
                  child: Text(error, style: TextStyle(color: colors.error)),
                ),
                const SizedBox(height: 12),
              ],
              ElevatedButton.icon(
                onPressed: auth.login,
                icon: const Icon(Icons.login),
                label: const Text('Войти через Telegram'),
              ),
            ] else ...[
              Row(
                children: [
                  const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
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
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Выйти из аккаунта стенда?'),
        content: const Text('Чтобы видеть свои записи, нужно будет войти снова.'),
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
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Выход выполнен')),
    );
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
    
    return ListTile(
      title: Text(title),
      subtitle: Text(subtitle),
      leading: Radio<ServiceType>(
        value: type,
        groupValue: currentType,
        onChanged: (value) {
          if (value != null) {
            provider.updateServiceType(value);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Настройки сохранены')),
            );
          }
        },
      ),
      onTap: () {
        provider.updateServiceType(type);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Настройки сохранены')),
        );
      },
      selected: isSelected,
    );
  }
}

