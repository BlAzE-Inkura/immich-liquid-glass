import 'package:flutter/services.dart';

const lockedScreenChannel = MethodChannel('immich_glass/secure');

Future<void> setLockedScreenSecure(bool enabled) async {
  try {
    await lockedScreenChannel.invokeMethod<void>(enabled ? 'enable' : 'disable');
  } on MissingPluginException {
    // Tests and platforms without the channel keep the rest of the lock flow.
  }
}
