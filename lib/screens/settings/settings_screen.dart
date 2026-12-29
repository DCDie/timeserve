import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/settings_provider.dart';
import '../../providers/stand_bookings_provider.dart';
import '../../models/user_settings.dart';
import '../../utils/status_colors.dart';
import '../../widgets/content_width.dart';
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
    final isLoggedIn = settings.standUsername != null && 
                       settings.standUsername!.isNotEmpty &&
                       settings.standPassword != null &&
                       settings.standPassword!.isNotEmpty;

    if (isLoggedIn) {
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
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: () {
                    _showStandLoginDialog(context, settingsProvider, settings);
                  },
                  icon: const Icon(Icons.edit),
                  label: const Text('Изменить'),
                ),
                TextButton.icon(
                  onPressed: () => _confirmLogout(context, settingsProvider),
                  icon: Icon(Icons.logout, color: colors.error),
                  label: Text('Выйти', style: TextStyle(color: colors.error)),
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

  Future<void> _confirmLogout(
    BuildContext context,
    SettingsProvider settingsProvider,
  ) async {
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
    settingsProvider.clearStandCredentials();
    context.read<StandBookingsProvider>().clearBookings();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Выход выполнен')),
    );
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
    final bookingsProvider = context.read<StandBookingsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    String? websiteError;
    String? usernameError;
    String? passwordError;
    String? loginError;
    var busy = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          Future<void> save() async {
            // Normalize URL - remove all spaces and ensure proper format
            String websiteUrl = websiteController.text.trim().replaceAll(RegExp(r'\s+'), '');
            final username = usernameController.text.trim();
            final password = passwordController.text.trim();

            var urlValid = true;
            if (websiteUrl.isNotEmpty) {
              // Remove trailing slash
              if (websiteUrl.endsWith('/')) {
                websiteUrl = websiteUrl.substring(0, websiteUrl.length - 1);
              }
              // Add https:// if no scheme
              if (!websiteUrl.startsWith('http://') && !websiteUrl.startsWith('https://')) {
                websiteUrl = 'https://$websiteUrl';
              }
              final uri = Uri.tryParse(websiteUrl);
              urlValid = uri != null && uri.hasScheme && uri.hasAuthority;
            } else {
              websiteUrl = 'https://e-stand.md';
            }

            setDialogState(() {
              websiteError = urlValid
                  ? null
                  : 'Неверный адрес. Пример: https://e-stand.md';
              usernameError = username.isEmpty ? 'Введите имя пользователя' : null;
              passwordError = password.isEmpty ? 'Введите пароль' : null;
              loginError = null;
              busy = urlValid && username.isNotEmpty && password.isNotEmpty;
            });
            if (!busy) return;
            // Иначе на маленьком экране ошибка входа окажется под клавиатурой.
            FocusManager.instance.primaryFocus?.unfocus();

            final previous = settingsProvider.settings;
            final oldUrl = previous.standWebsiteUrl;
            final oldUsername = previous.standUsername;
            final oldPassword = previous.standPassword;

            await settingsProvider.updateStandCredentials(
              websiteUrl: websiteUrl,
              username: username,
              password: password,
            );
            // Refresh bookings after saving credentials
            await bookingsProvider.fetchBookings(settingsProvider);

            final error = bookingsProvider.error;
            if (error != null) {
              // Неудачный вход не должен заменить прежний аккаунт.
              if (oldUsername == null) {
                settingsProvider.clearStandCredentials();
              } else {
                await settingsProvider.updateStandCredentials(
                  websiteUrl: oldUrl,
                  username: oldUsername,
                  password: oldPassword,
                );
              }
              bookingsProvider.clearBookings();
            }
            if (!dialogContext.mounted) return;
            if (error != null) {
              setDialogState(() {
                busy = false;
                loginError = error == 'Неверные учетные данные'
                    ? 'Неверное имя пользователя или пароль'
                    : 'Не удалось войти. Проверьте интернет и адрес сайта.';
              });
              return;
            }
            Navigator.pop(dialogContext);
            messenger.showSnackBar(
              const SnackBar(content: Text('Данные сохранены')),
            );
          }

          return AlertDialog(
            title: const Text('Вход в аккаунт стенда'),
            content: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: websiteController,
                    decoration: InputDecoration(
                      labelText: 'Адрес сайта',
                      hintText: 'https://e-stand.md',
                      errorText: websiteError,
                      errorMaxLines: 3,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: usernameController,
                    decoration: InputDecoration(
                      labelText: 'Имя пользователя',
                      errorText: usernameError,
                      errorMaxLines: 3,
                      border: const OutlineInputBorder(),
                    ),
                    autofocus: true,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: passwordController,
                    decoration: InputDecoration(
                      labelText: 'Пароль',
                      errorText: passwordError,
                      errorMaxLines: 3,
                      border: const OutlineInputBorder(),
                    ),
                    obscureText: true,
                  ),
                  if (loginError != null) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        loginError!,
                        style: TextStyle(
                          color: Theme.of(dialogContext).colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(dialogContext),
                child: const Text('Отмена'),
              ),
              ElevatedButton(
                onPressed: busy ? null : save,
                child: Text(busy ? 'Проверка...' : 'Войти'),
              ),
            ],
          );
        },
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

