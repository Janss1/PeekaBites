import 'package:url_launcher/url_launcher.dart';

/// Opens a map app for a restaurant.
abstract class MapLauncher {
  /// Returns true when a map app or the web fallback opened.
  Future<bool> open({
    required double latitude,
    required double longitude,
    required String label,
  });
}

/// Tries the native `geo:` intent first, then Google Maps over HTTPS.
class UrlMapLauncher implements MapLauncher {
  const UrlMapLauncher();

  @override
  Future<bool> open({
    required double latitude,
    required double longitude,
    required String label,
  }) async {
    final coordinates = '$latitude,$longitude';
    final encodedLabel = Uri.encodeComponent(label);
    final geo = Uri.parse('geo:0,0?q=$coordinates($encodedLabel)');
    if (await _launch(geo)) return true;

    final web = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': coordinates,
    });
    return _launch(web);
  }

  Future<bool> _launch(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object {
      return false;
    }
  }
}
