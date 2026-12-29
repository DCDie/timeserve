import 'dart:io';

import 'package:url_launcher/url_launcher.dart';

class MapsLauncher {
  const MapsLauncher._();

  static Future<bool> openRoute({
    required double latitude,
    required double longitude,
    String? label,
  }) async {
    final lat = latitude.toStringAsFixed(6);
    final lng = longitude.toStringAsFixed(6);
    final destination = '$lat,$lng';
    final trimmedLabel = label?.trim();
    final encodedLabel = trimmedLabel == null || trimmedLabel.isEmpty
        ? null
        : Uri.encodeComponent(trimmedLabel);

    final candidates = <Uri>[
      if (Platform.isAndroid)
        Uri.parse(
          encodedLabel == null
              ? 'geo:$destination?q=$destination'
              : 'geo:$destination?q=$destination($encodedLabel)',
        ),
      if (Platform.isAndroid) Uri.parse('google.navigation:q=$destination'),
      if (Platform.isIOS || Platform.isMacOS)
        Uri.parse('https://maps.apple.com/?daddr=$destination&dirflg=d'),
      Uri.parse(
        'https://www.google.com/maps/dir/?api=1&destination=$destination',
      ),
    ];

    for (final uri in candidates) {
      if (!await canLaunchUrl(uri)) continue;
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        return true;
      }
    }

    return false;
  }
}
