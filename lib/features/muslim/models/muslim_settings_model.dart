import 'dart:convert';
import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

/// Calculation Method Option
class CalculationMethodOption {
  final String key;
  final String arabicName;
  final CalculationMethod method;

  const CalculationMethodOption({
    required this.key,
    required this.arabicName,
    required this.method,
  });

  static const List<CalculationMethodOption> supportedMethods = [
    CalculationMethodOption(
      key: 'egyptian',
      arabicName: 'الهيئة المصرية العامة للمساحة (مصر)',
      method: CalculationMethod.egyptian,
    ),
    CalculationMethodOption(
      key: 'umm_al_qura',
      arabicName: 'جامعة أم القرى (مكة المكرمة والسعودية)',
      method: CalculationMethod.umm_al_qura,
    ),
    CalculationMethodOption(
      key: 'muslim_world_league',
      arabicName: 'رابطة العالم الإسلامي (أوروبا والعالم)',
      method: CalculationMethod.muslim_world_league,
    ),
    CalculationMethodOption(
      key: 'kuwait',
      arabicName: 'وزارة الأوقاف الكويتية (الكويت)',
      method: CalculationMethod.kuwait,
    ),
    CalculationMethodOption(
      key: 'qatar',
      arabicName: 'وزارة الأوقاف القطرية (قطر)',
      method: CalculationMethod.qatar,
    ),
    CalculationMethodOption(
      key: 'dubai',
      arabicName: 'دبي والإمارات',
      method: CalculationMethod.dubai,
    ),
    CalculationMethodOption(
      key: 'karachi',
      arabicName: 'جامعة العلوم الإسلامية بكراتشي (حنفي)',
      method: CalculationMethod.karachi,
    ),
  ];

  static CalculationMethodOption getByKey(String key) {
    return supportedMethods.firstWhere(
      (m) => m.key == key,
      orElse: () => supportedMethods.first,
    );
  }
}

/// Egyptian and Arab Cities Preset
class CityPreset {
  final String name;
  final String country;
  final double latitude;
  final double longitude;
  final String defaultMethod;

  const CityPreset({
    required this.name,
    required this.country,
    required this.latitude,
    required this.longitude,
    this.defaultMethod = 'egyptian',
  });

  static const List<CityPreset> presets = [
    // محافظات ومدن مصر
    CityPreset(name: 'القاهرة والجيزة', country: 'مصر', latitude: 30.0444, longitude: 31.2357),
    CityPreset(name: 'الإسكندرية', country: 'مصر', latitude: 31.2001, longitude: 29.9187),
    CityPreset(name: 'المنصورة (الدقهلية)', country: 'مصر', latitude: 31.0409, longitude: 31.3785),
    CityPreset(name: 'طنطا (الغربية)', country: 'مصر', latitude: 30.7865, longitude: 31.0004),
    CityPreset(name: 'الزقازيق (الشرقية)', country: 'مصر', latitude: 30.5877, longitude: 31.5020),
    CityPreset(name: 'الإسماعيلية', country: 'مصر', latitude: 30.6043, longitude: 32.2723),
    CityPreset(name: 'بورسعيد', country: 'مصر', latitude: 31.2653, longitude: 32.3019),
    CityPreset(name: 'السويس', country: 'مصر', latitude: 29.9668, longitude: 32.5498),
    CityPreset(name: 'الفيوم', country: 'مصر', latitude: 29.3084, longitude: 30.8428),
    CityPreset(name: 'بني سويف', country: 'مصر', latitude: 29.0661, longitude: 31.0994),
    CityPreset(name: 'المنيا', country: 'مصر', latitude: 28.0871, longitude: 30.7618),
    CityPreset(name: 'أسيوط', country: 'مصر', latitude: 27.1809, longitude: 31.1837),
    CityPreset(name: 'سوهاج', country: 'مصر', latitude: 26.5569, longitude: 31.6948),
    CityPreset(name: 'قنا والأقصر', country: 'مصر', latitude: 25.6872, longitude: 32.6396),
    CityPreset(name: 'أسوان', country: 'مصر', latitude: 24.0889, longitude: 32.8998),
    CityPreset(name: 'مطروح', country: 'مصر', latitude: 31.3543, longitude: 27.2373),
    CityPreset(name: 'شرم الشيخ والغردقة', country: 'مصر', latitude: 27.9158, longitude: 34.3299),
    // مدن عربية
    CityPreset(name: 'مكة المكرمة', country: 'السعودية', latitude: 21.3891, longitude: 39.8579, defaultMethod: 'umm_al_qura'),
    CityPreset(name: 'المدينة المنورة', country: 'السعودية', latitude: 24.5247, longitude: 39.5692, defaultMethod: 'umm_al_qura'),
    CityPreset(name: 'الرياض', country: 'السعودية', latitude: 24.7136, longitude: 46.6753, defaultMethod: 'umm_al_qura'),
    CityPreset(name: 'دبي وأبوظبي', country: 'الإمارات', latitude: 25.2048, longitude: 55.2708, defaultMethod: 'dubai'),
    CityPreset(name: 'الكويت', country: 'الكويت', latitude: 29.3759, longitude: 47.9774, defaultMethod: 'kuwait'),
    CityPreset(name: 'الدوحة', country: 'قطر', latitude: 25.2854, longitude: 51.5310, defaultMethod: 'qatar'),
    CityPreset(name: 'عَمّان', country: 'الأردن', latitude: 31.9454, longitude: 35.9284),
  ];
}

/// Muslim Mode Settings
class MuslimSettings {
  final bool isEnabled;
  final String cityName;
  final double latitude;
  final double longitude;
  final String calculationMethodKey;
  final String madhab; // 'shafi' or 'hanafi'
  final bool showPrayersOnTimeline;
  final bool enablePrayerNotifications;
  final int reminderMinutesBefore; // 0 = at adhan, 5/10/15 mins before
  final bool enableConflictProtection; // warn if event overlaps with prayer

  const MuslimSettings({
    this.isEnabled = false,
    this.cityName = 'القاهرة والجيزة، مصر',
    this.latitude = 30.0444,
    this.longitude = 31.2357,
    this.calculationMethodKey = 'egyptian',
    this.madhab = 'shafi',
    this.showPrayersOnTimeline = true,
    this.enablePrayerNotifications = true,
    this.reminderMinutesBefore = 0,
    this.enableConflictProtection = true,
  });

  MuslimSettings copyWith({
    bool? isEnabled,
    String? cityName,
    double? latitude,
    double? longitude,
    String? calculationMethodKey,
    String? madhab,
    bool? showPrayersOnTimeline,
    bool? enablePrayerNotifications,
    int? reminderMinutesBefore,
    bool? enableConflictProtection,
  }) {
    return MuslimSettings(
      isEnabled: isEnabled ?? this.isEnabled,
      cityName: cityName ?? this.cityName,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      calculationMethodKey: calculationMethodKey ?? this.calculationMethodKey,
      madhab: madhab ?? this.madhab,
      showPrayersOnTimeline: showPrayersOnTimeline ?? this.showPrayersOnTimeline,
      enablePrayerNotifications: enablePrayerNotifications ?? this.enablePrayerNotifications,
      reminderMinutesBefore: reminderMinutesBefore ?? this.reminderMinutesBefore,
      enableConflictProtection: enableConflictProtection ?? this.enableConflictProtection,
    );
  }

  Map<String, dynamic> toJson() => {
        'isEnabled': isEnabled,
        'cityName': cityName,
        'latitude': latitude,
        'longitude': longitude,
        'calculationMethodKey': calculationMethodKey,
        'madhab': madhab,
        'showPrayersOnTimeline': showPrayersOnTimeline,
        'enablePrayerNotifications': enablePrayerNotifications,
        'reminderMinutesBefore': reminderMinutesBefore,
        'enableConflictProtection': enableConflictProtection,
      };

  factory MuslimSettings.fromJson(Map<String, dynamic> json) {
    return MuslimSettings(
      isEnabled: json['isEnabled'] as bool? ?? false,
      cityName: json['cityName'] as String? ?? 'القاهرة والجيزة، مصر',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 30.0444,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 31.2357,
      calculationMethodKey: json['calculationMethodKey'] as String? ?? 'egyptian',
      madhab: json['madhab'] as String? ?? 'shafi',
      showPrayersOnTimeline: json['showPrayersOnTimeline'] as bool? ?? true,
      enablePrayerNotifications: json['enablePrayerNotifications'] as bool? ?? true,
      reminderMinutesBefore: json['reminderMinutesBefore'] as int? ?? 0,
      enableConflictProtection: json['enableConflictProtection'] as bool? ?? true,
    );
  }
}

/// Represents an individual prayer item
class PrayerItem {
  final String key; // fajr, sunrise, dhuhr, asr, maghrib, isha
  final String arabicName;
  final DateTime time;
  final bool isActualPrayer; // sunrise is not a mandatory prayer

  const PrayerItem({
    required this.key,
    required this.arabicName,
    required this.time,
    this.isActualPrayer = true,
  });

  String get formattedTime {
    try {
      return DateFormat('hh:mm a', 'ar').format(time);
    } catch (_) {
      final hour12 = time.hour > 12 ? time.hour - 12 : (time.hour == 0 ? 12 : time.hour);
      final period = time.hour >= 12 ? 'م' : 'ص';
      final m = time.minute.toString().padLeft(2, '0');
      final h = hour12.toString().padLeft(2, '0');
      return '$h:$m $period';
    }
  }

  String get formattedHourMinute {
    final hour12 = time.hour > 12 ? time.hour - 12 : (time.hour == 0 ? 12 : time.hour);
    final m = time.minute.toString().padLeft(2, '0');
    final h = hour12.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String get formattedPeriod {
    return time.hour >= 12 ? 'م' : 'ص';
  }

  String get time24 {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}

/// Represents the daily computed prayer times
class DailyPrayerTimes {
  final DateTime date;
  final DateTime fajr;
  final DateTime sunrise;
  final DateTime dhuhr;
  final DateTime asr;
  final DateTime maghrib;
  final DateTime isha;

  const DailyPrayerTimes({
    required this.date,
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
  });

  List<PrayerItem> get allItems => [
        PrayerItem(key: 'fajr', arabicName: 'الفجر', time: fajr),
        PrayerItem(key: 'sunrise', arabicName: 'الشروق', time: sunrise, isActualPrayer: false),
        PrayerItem(key: 'dhuhr', arabicName: 'الظهر', time: dhuhr),
        PrayerItem(key: 'asr', arabicName: 'العصر', time: asr),
        PrayerItem(key: 'maghrib', arabicName: 'المغرب', time: maghrib),
        PrayerItem(key: 'isha', arabicName: 'العشاء', time: isha),
      ];

  List<PrayerItem> get mandatoryPrayers => [
        PrayerItem(key: 'fajr', arabicName: 'صلاة الفجر', time: fajr),
        PrayerItem(key: 'dhuhr', arabicName: 'صلاة الظهر', time: dhuhr),
        PrayerItem(key: 'asr', arabicName: 'صلاة العصر', time: asr),
        PrayerItem(key: 'maghrib', arabicName: 'صلاة المغرب', time: maghrib),
        PrayerItem(key: 'isha', arabicName: 'صلاة العشاء', time: isha),
      ];

  /// Find next prayer relative to given time
  PrayerItem getNextPrayer([DateTime? now]) {
    final current = now ?? DateTime.now();
    for (final p in mandatoryPrayers) {
      if (p.time.isAfter(current)) {
        return p;
      }
    }
    // If all passed today, next is tomorrow's Fajr
    return PrayerItem(
      key: 'fajr',
      arabicName: 'صلاة الفجر (غداً)',
      time: fajr.add(const Duration(days: 1)),
    );
  }

  /// Format as map for AI NLU context
  Map<String, String> toContextMap() {
    String formatTime(DateTime dt) {
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      return '$h:$m';
    }

    return {
      'fajr': formatTime(fajr),
      'sunrise': formatTime(sunrise),
      'dhuhr': formatTime(dhuhr),
      'asr': formatTime(asr),
      'maghrib': formatTime(maghrib),
      'isha': formatTime(isha),
    };
  }
}
