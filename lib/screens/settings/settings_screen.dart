import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/settings_provider.dart';
import '../../providers/stand_bookings_provider.dart';
import '../../models/user_settings.dart';
import '../../widgets/custom_app_bar.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String? _versionLabel;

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBar(
        title: 'Настройки',
      ),
      body: Consumer<SettingsProvider>(
        builder: (context, settingsProvider, child) {
          final currentType = settingsProvider.settings.serviceType;
          final goal = settingsProvider.monthlyHourGoal;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'ТИП СЛУЖЕНИЯ',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade600,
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
              
              const SizedBox(height: 24),
              
              // Current selection info
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Текущая настройка:',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      settingsProvider.serviceTypeName,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (goal != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Норма: $goal часов в месяц',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ] else ...[
                      const SizedBox(height: 4),
                      Text(
                        'Норма: Без нормы',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 32),
              
              // Stand Account Section
              Text(
                'АККАУНТ СТЕНДА',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade600,
                    ),
              ),
              const SizedBox(height: 16),
              
              _buildStandAccountSection(context, settingsProvider),

              const SizedBox(height: 32),
              Center(
                child: Text(
                  _versionLabel ?? '',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.grey.shade600,
                  ),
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
    final isLoggedIn = settings.standUsername != null && 
                       settings.standUsername!.isNotEmpty &&
                       settings.standPassword != null &&
                       settings.standPassword!.isNotEmpty;

    if (isLoggedIn) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.green.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.check_circle, color: Colors.green, size: 20),
                const SizedBox(width: 8),
                Text(
                  'Выполнен вход',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.green.shade700,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (settings.standWebsiteUrl != null && settings.standWebsiteUrl!.isNotEmpty)
              Text(
                'Сайт: ${settings.standWebsiteUrl}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (settings.standUsername != null && settings.standUsername!.isNotEmpty)
              Text(
                'Пользователь: ${settings.standUsername}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: () {
                    _showStandLoginDialog(context, settingsProvider, settings);
                  },
                  icon: const Icon(Icons.edit),
                  label: const Text('Изменить'),
                ),
                TextButton.icon(
                  onPressed: () {
                    settingsProvider.clearStandCredentials();
                    final bookingsProvider = Provider.of<StandBookingsProvider>(context, listen: false);
                    bookingsProvider.clearBookings();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Выход выполнен')),
                    );
                  },
                  icon: const Icon(Icons.logout, color: Colors.red),
                  label: const Text('Выйти', style: TextStyle(color: Colors.red)),
                ),
              ],
            ),
          ],
        ),
      );
    } else {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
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
            ElevatedButton.icon(
              onPressed: () {
                _showStandLoginDialog(context, settingsProvider, settings);
              },
              icon: const Icon(Icons.login),
              label: const Text('Войти'),
            ),
          ],
        ),
      );
    }
  }

  void _showStandLoginDialog(
    BuildContext context,
    SettingsProvider settingsProvider,
    UserSettings currentSettings,
  ) {
    final websiteController = TextEditingController(
      text: currentSettings.standWebsiteUrl ?? 'https://e-stand.md',
    );
    final usernameController = TextEditingController(
      text: currentSettings.standUsername ?? '',
    );
    final passwordController = TextEditingController(
      text: currentSettings.standPassword ?? '',
    );

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Вход в аккаунт стенда'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: websiteController,
                decoration: const InputDecoration(
                  labelText: 'Адрес сайта',
                  hintText: 'https://e-stand.md',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: usernameController,
                decoration: const InputDecoration(
                  labelText: 'Имя пользователя',
                  border: OutlineInputBorder(),
                ),
                autofocus: true,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: passwordController,
                decoration: const InputDecoration(
                  labelText: 'Пароль',
                  border: OutlineInputBorder(),
                ),
                obscureText: true,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () {
              // Normalize URL - remove all spaces and ensure proper format
              String websiteUrl = websiteController.text.trim().replaceAll(RegExp(r'\s+'), '');
              final username = usernameController.text.trim();
              final password = passwordController.text.trim();

              if (username.isEmpty || password.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Заполните все поля')),
                );
                return;
              }

              // Validate URL format
              if (websiteUrl.isNotEmpty) {
                // Remove trailing slash
                if (websiteUrl.endsWith('/')) {
                  websiteUrl = websiteUrl.substring(0, websiteUrl.length - 1);
                }
                // Add https:// if no scheme
                if (!websiteUrl.startsWith('http://') && !websiteUrl.startsWith('https://')) {
                  websiteUrl = 'https://$websiteUrl';
                }
                // Validate URL
                try {
                  final uri = Uri.parse(websiteUrl);
                  if (!uri.hasScheme || !uri.hasAuthority) {
                    throw FormatException('Неверный формат URL');
                  }
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Неверный формат адреса сайта: ${e.toString()}'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }
              } else {
                websiteUrl = 'https://e-stand.md';
              }

              settingsProvider.updateStandCredentials(
                websiteUrl: websiteUrl,
                username: username,
                password: password,
              );

              // Refresh bookings after saving credentials
              final bookingsProvider = Provider.of<StandBookingsProvider>(context, listen: false);
              bookingsProvider.fetchBookings(settingsProvider);

              Navigator.pop(dialogContext);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Данные сохранены')),
              );
            },
            child: const Text('Сохранить'),
          ),
        ],
      ),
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

