import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

class BetaIdentity {
  BetaIdentity._();

  static const storageKey = 'igris_beta_user_id_v1';
  static late String userId;

  static Future<void> initialize() async {
    final preferences = await SharedPreferences.getInstance();
    final existing = preferences.getString(storageKey)?.trim();
    if (existing != null && existing.isNotEmpty) {
      userId = existing;
      return;
    }
    userId = _generate();
    await preferences.setString(storageKey, userId);
  }

  static String _generate() {
    final random = Random.secure();
    final suffix = List.generate(
      4,
      (_) => random.nextInt(0x100000000).toRadixString(16).padLeft(8, '0'),
    ).join();
    return 'beta-$suffix';
  }
}
