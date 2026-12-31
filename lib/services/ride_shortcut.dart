import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// 只进入骑行首页，由用户在骑行应用里选车或扫码。
enum RideShortcut {
  meituan('imeituan://www.meituan.com/bike/home'),
  hello('hellobike://hellobike.com/hb/ride/page/home?isFlutter=1');

  const RideShortcut(this._url);
  final String _url;

  static const _channel = MethodChannel('intaroado/ride_shortcuts');

  static bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<bool> open() async {
    if (!isSupported) return false;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        return await _channel.invokeMethod<bool>('open', _url) ?? false;
      }
      return await launchUrl(
        Uri.parse(_url),
        mode: LaunchMode.externalApplication,
      );
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
