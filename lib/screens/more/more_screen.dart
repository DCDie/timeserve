import 'package:material_ui/material_ui.dart';
import '../statistics/statistics_screen.dart';
import '../settings/settings_screen.dart';
import '../reports/reports_screen.dart';
import '../../widgets/custom_app_bar.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBar(
        title: 'Ещё',
      ),
      body: ListView(
        children: [
          // Service applications section
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
            child: Text(
              'СЕРВИСНЫЕ ПРИЛОЖЕНИЯ',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                      color: Colors.grey.shade600,
                  ),
            ),
          ),

          // Statistics
          ListTile(
            leading: const Icon(Icons.bar_chart),
            title: const Text('Статистика'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const StatisticsScreen(),
                ),
              );
            },
          ),

          // Calendar
          const ListTile(
            leading: Icon(Icons.calendar_today),
            title: Text('Календарь'),
            trailing: Icon(Icons.chevron_right),
          ),

          // Route log
          const ListTile(
            leading: Icon(Icons.directions_run),
            title: Text('Журнал маршрута'),
            trailing: Icon(Icons.chevron_right),
          ),

          // Reports
          ListTile(
            leading: const Icon(Icons.email_outlined),
            title: const Text('Отчёты'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ReportsScreen(),
                ),
              );
            },
          ),

          // Literature codes
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: const Text('Коды литературы'),
            trailing: const Icon(Icons.chevron_right),
          ),

          const SizedBox(height: 16),

          // Settings section
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
            child: Text(
              'НАСТРОЙКИ',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                      color: Colors.grey.shade600,
                  ),
            ),
          ),

          // Ministry
          ListTile(
            leading: const Icon(Icons.star, color: Colors.blue),
            title: const Text('Служение'),
            trailing: const Icon(Icons.chevron_right),
          ),

          // General settings
          ListTile(
            leading: const Icon(Icons.settings),
            title: const Text('Общие настройки'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const SettingsScreen(),
                ),
              );
            },
          ),

          // Service settings
          const ListTile(
            leading: Icon(Icons.settings_applications),
            title: Text('Настройки службы'),
            trailing: Icon(Icons.chevron_right),
          ),

          // Impersonate
          ListTile(
            leading: const Icon(Icons.swap_horiz),
            title: const Text('Олицетворение'),
            trailing: Switch.adaptive(
              value: false,
              onChanged: (value) {
                // Handle toggle
              },
            ),
          ),

          const SizedBox(height: 16),

          // Help section
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
            child: Text(
              'ВАМ НУЖНА ПОМОЩЬ?',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                      color: Colors.grey.shade600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

