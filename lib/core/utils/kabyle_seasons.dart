import 'package:calendar/core/utils/kabyle_date.dart';

/// Lightweight result object.
class KabyleSeasonInfo {
  final String seasonName;
  final String? specialPeriodName;
  final String? description;

  const KabyleSeasonInfo({
    required this.seasonName,
    this.specialPeriodName,
    this.description,
  });

  @override
  String toString() =>
      'KabyleSeasonInfo(season: $seasonName, period: $specialPeriodName, '
      'description: $description)';
}

class _Season {
  final String name;
  final String description;
  const _Season(this.name, this.description);
}

class _Period {
  final int startMonth;
  final int startDay;
  final int endMonth;
  final int endDay;
  final String name;
  final String description;

  const _Period(
    this.startMonth,
    this.startDay,
    this.endMonth,
    this.endDay,
    this.name,
    this.description,
  );

  bool contains(int month, int day) {
    final v = month * 100 + day;
    return v >= startMonth * 100 + startDay && v <= endMonth * 100 + endDay;
  }
}

/// Traditional Kabyle agricultural metadata.
///
/// Month numbering follows the Kabyle (Julian-style) month order:
/// 1 Yennayer, 2 Furar, 3 Meɣres, 4 Yebrir, 5 Mayyu, 6 Yunyu,
/// 7 Yulyu, 8 Ɣuct, 9 Ctember, 10 Tuber, 11 Wambir, 12 Dujembir.
///
/// Period boundaries are approximate: traditions vary by region/village.
class KabyleSeasonHelper {
  KabyleSeasonHelper._();

  static const _tagrest = _Season(
    'Tagrest',
    'Winter: cold and rainy season. Fields rest, olive harvest and oil '
        'pressing wind down, and households live on stored provisions '
        '(grain, dried figs, oil).',
  );

  static const _tafsut = _Season(
    'Tafsut',
    'Spring: pastures turn green, animals are taken out to graze, '
        'gardens are planted, and late sowing and weeding take place.',
  );

  static const _anebdu = _Season(
    'Anebdu',
    'Summer: time of the cereal harvest and threshing, fig ripening and '
        'drying, and the heat that governs the rhythm of work.',
  );

  static const _amwan = _Season(
    'Amwan',
    'Autumn: season of ploughing and sowing, olive picking, and '
        'preparing provisions and fields for the coming winter.',
  );

  static const List<_Period> _periods = [
    _Period(
      1, 1, 1, 1,
      'Amenzu n Yennayer',
      'First day of Yennayer, the Amazigh new year. Marked by a family '
          'feast, special dishes, and wishes for a fertile, abundant year.',
    ),
    _Period(
      1, 12, 1, 18,
      'Ibergan',
      'Mid-Yennayer: the coldest stretch of winter, with frost and heavy '
          'rain. Fieldwork is minimal and flocks are kept sheltered.',
    ),
    _Period(
      2, 26, 2, 31,
      'Ḥayyan',
      'Closing days of Furar: a traditionally unstable period of cold '
          'snaps and sudden weather changes marking the end of winter.',
    ),
    _Period(
      4, 20, 4, 20,
      'Tafsut Imaziɣen',
      'Amazigh Spring, commemorating the April 1980 movement for '
          'Amazigh identity and language rights.',
    ),
    _Period(
      7, 12, 8, 20,
      'Smayem',
      'The hottest days of summer: intense heat, threshing and fig '
          'drying are underway, and work is shifted to early morning and '
          'evening.',
    ),
  ];

  static KabyleSeasonInfo getInfoForDate(KabyleDate date) {
    final season = _seasonForMonth(date.month);

    for (final p in _periods) {
      if (p.contains(date.month, date.day)) {
        return KabyleSeasonInfo(
          seasonName: season.name,
          specialPeriodName: p.name,
          description: p.description,
        );
      }
    }

    return KabyleSeasonInfo(
      seasonName: season.name,
      specialPeriodName: null,
      description: season.description,
    );
  }

  static _Season _seasonForMonth(int month) {
    switch (month) {
      case 12:
      case 1:
      case 2:
        return _tagrest;
      case 3:
      case 4:
      case 5:
        return _tafsut;
      case 6:
      case 7:
      case 8:
        return _anebdu;
      case 9:
      case 10:
      case 11:
      default:
        return _amwan;
    }
  }
}