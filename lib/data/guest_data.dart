import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What a guest card shows (one entry of `assets/data/guests.json`).
@immutable
class GuestInfo {
  const GuestInfo({
    required this.name,
    required this.trouble,
    required this.statLabel,
    required this.stat,
    required this.statIcon,
    required this.needs,
    required this.reward,
  });

  final String name;
  final String trouble;
  final String statLabel;
  final int stat;
  final String statIcon;
  final String needs;
  final int reward;

  factory GuestInfo.fromJson(Map<String, dynamic> m) => GuestInfo(
        name: m['name'].toString(),
        trouble: m['trouble'].toString(),
        statLabel: m['statLabel'].toString(),
        stat: (m['stat'] as num).toInt(),
        statIcon: m['statIcon'].toString(),
        needs: m['needs'].toString(),
        reward: (m['reward'] as num).toInt(),
      );
}

/// The card labels ("Trouble:", "Needs:", "Reward:") from the same file.
@immutable
class GuestCardLabels {
  const GuestCardLabels(this.trouble, this.needs, this.reward);
  final String trouble;
  final String needs;
  final String reward;
}

/// Loads `assets/data/guests.json`: every guest has a card.
class GuestData {
  GuestData._();
  static final GuestData instance = GuestData._();

  Map<String, GuestInfo> _guests = const {};
  GuestCardLabels _labels = const GuestCardLabels('', '', '');
  bool _loaded = false;

  GuestCardLabels get labels => _labels;
  GuestInfo? guest(String id) => _guests[id];

  Future<void> load() async {
    if (_loaded) return;
    try {
      final json =
          jsonDecode(await rootBundle.loadString('assets/data/guests.json'))
              as Map<String, dynamic>;
      final l = json['labels'] as Map<String, dynamic>;
      _labels = GuestCardLabels(l['trouble'].toString(), l['needs'].toString(),
          l['reward'].toString());
      _guests = {
        for (final e in json.entries)
          if (e.key != 'labels')
            e.key: GuestInfo.fromJson(e.value as Map<String, dynamic>),
      };
      _loaded = true;
    } catch (e) {
      debugPrint('[GuestData] could not load guests: $e');
    }
  }
}
