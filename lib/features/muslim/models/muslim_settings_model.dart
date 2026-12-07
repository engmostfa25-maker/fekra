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
    // باقي العالم
    CityPreset(name: 'لندن', country: 'بريطانيا', latitude: 51.5072, longitude: -0.1276, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'باريس', country: 'فرنسا', latitude: 48.8566, longitude: 2.3522, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'برلين', country: 'ألمانيا', latitude: 52.52, longitude: 13.405, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'مدريد', country: 'إسبانيا', latitude: 40.4168, longitude: -3.7038, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'روما', country: 'إيطاليا', latitude: 41.9028, longitude: 12.4964, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'إسطنبول', country: 'تركيا', latitude: 41.0082, longitude: 28.9784, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'موسكو', country: 'روسيا', latitude: 55.7558, longitude: 37.6173, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'نيويورك', country: 'أمريكا', latitude: 40.7128, longitude: -74.006, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'شيكاغو', country: 'أمريكا', latitude: 41.8781, longitude: -87.6298, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'لوس أنجلوس', country: 'أمريكا', latitude: 34.0522, longitude: -118.2437, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'تورنتو', country: 'كندا', latitude: 43.6532, longitude: -79.3832, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'مكسيكو سيتي', country: 'المكسيك', latitude: 19.4326, longitude: -99.1332, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'ساو باولو', country: 'البرازيل', latitude: -23.5505, longitude: -46.6333, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'بوينس آيرس', country: 'الأرجنتين', latitude: -34.6037, longitude: -58.3816, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'الدار البيضاء', country: 'المغرب', latitude: 33.5731, longitude: -7.5898, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'الجزائر', country: 'الجزائر', latitude: 36.7538, longitude: 3.0588, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'تونس', country: 'تونس', latitude: 36.8065, longitude: 10.1815, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'طرابلس', country: 'ليبيا', latitude: 32.8872, longitude: 13.1913, defaultMethod: 'egyptian'),
    CityPreset(name: 'الخرطوم', country: 'السودان', latitude: 15.5007, longitude: 32.5599, defaultMethod: 'egyptian'),
    CityPreset(name: 'لاغوس', country: 'نيجيريا', latitude: 6.5244, longitude: 3.3792, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'نيروبي', country: 'كينيا', latitude: -1.2921, longitude: 36.8219, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'جوهانسبرغ', country: 'جنوب أفريقيا', latitude: -26.2041, longitude: 28.0473, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'بغداد', country: 'العراق', latitude: 33.3152, longitude: 44.3661, defaultMethod: 'egyptian'),
    CityPreset(name: 'دمشق', country: 'سوريا', latitude: 33.5138, longitude: 36.2765, defaultMethod: 'egyptian'),
    CityPreset(name: 'بيروت', country: 'لبنان', latitude: 33.8938, longitude: 35.5018, defaultMethod: 'egyptian'),
    CityPreset(name: 'القدس', country: 'فلسطين', latitude: 31.7683, longitude: 35.2137, defaultMethod: 'egyptian'),
    CityPreset(name: 'مسقط', country: 'عُمان', latitude: 23.588, longitude: 58.3829, defaultMethod: 'umm_al_qura'),
    CityPreset(name: 'المنامة', country: 'البحرين', latitude: 26.2285, longitude: 50.586, defaultMethod: 'umm_al_qura'),
    CityPreset(name: 'صنعاء', country: 'اليمن', latitude: 15.3694, longitude: 44.191, defaultMethod: 'umm_al_qura'),
    CityPreset(name: 'جدة', country: 'السعودية', latitude: 21.4858, longitude: 39.1925, defaultMethod: 'umm_al_qura'),
    CityPreset(name: 'طهران', country: 'إيران', latitude: 35.6892, longitude: 51.389, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'كراتشي', country: 'باكستان', latitude: 24.8607, longitude: 67.0011, defaultMethod: 'karachi'),
    CityPreset(name: 'لاهور', country: 'باكستان', latitude: 31.5204, longitude: 74.3587, defaultMethod: 'karachi'),
    CityPreset(name: 'دلهي', country: 'الهند', latitude: 28.6139, longitude: 77.209, defaultMethod: 'karachi'),
    CityPreset(name: 'دكا', country: 'بنجلاديش', latitude: 23.8103, longitude: 90.4125, defaultMethod: 'karachi'),
    CityPreset(name: 'جاكرتا', country: 'إندونيسيا', latitude: -6.2088, longitude: 106.8456, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'كوالالمبور', country: 'ماليزيا', latitude: 3.139, longitude: 101.6869, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'سنغافورة', country: 'سنغافورة', latitude: 1.3521, longitude: 103.8198, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'طوكيو', country: 'اليابان', latitude: 35.6762, longitude: 139.6503, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'سيدني', country: 'أستراليا', latitude: -33.8688, longitude: 151.2093, defaultMethod: 'muslim_world_league'),
    CityPreset(name: 'أوكلاند', country: 'نيوزيلندا', latitude: -36.8485, longitude: 174.7633, defaultMethod: 'muslim_world_league'),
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

  /// الأذان الصوتي الكامل وقت كل صلاة (مش نغمة إشعار).
  final bool enableAdhanSound;

  /// true = الأذان يحترم السايلنت. false (الافتراضي) = يشتغل حتى في السايلنت.
  final bool adhanRespectSilent;
  final int reminderMinutesBefore; // 0 = at adhan, 5/10/15 mins before
  final bool enableConflictProtection; // warn if event overlaps with prayer
  /// The user confirmed this location (GPS or a city picked by hand).
  final bool locationConfirmed;
  /// 'default' (never set), 'gps' or 'manual'.
  final String locationSource;

  const MuslimSettings({
    this.isEnabled = false,
    this.cityName = 'القاهرة والجيزة، مصر',
    this.latitude = 30.0444,
    this.longitude = 31.2357,
    this.calculationMethodKey = 'egyptian',
    this.madhab = 'shafi',
    this.showPrayersOnTimeline = true,
    this.enablePrayerNotifications = true,
    this.enableAdhanSound = true,
    this.adhanRespectSilent = false,
    this.reminderMinutesBefore = 0,
    this.enableConflictProtection = true,
    this.locationConfirmed = false,
    this.locationSource = 'default',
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
    bool? enableAdhanSound,
    bool? adhanRespectSilent,
    int? reminderMinutesBefore,
    bool? enableConflictProtection,
    bool? locationConfirmed,
    String? locationSource,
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
      enableAdhanSound: enableAdhanSound ?? this.enableAdhanSound,
      adhanRespectSilent: adhanRespectSilent ?? this.adhanRespectSilent,
      reminderMinutesBefore: reminderMinutesBefore ?? this.reminderMinutesBefore,
      enableConflictProtection: enableConflictProtection ?? this.enableConflictProtection,
      locationConfirmed: locationConfirmed ?? this.locationConfirmed,
      locationSource: locationSource ?? this.locationSource,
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
        'enableAdhanSound': enableAdhanSound,
        'adhanRespectSilent': adhanRespectSilent,
        'reminderMinutesBefore': reminderMinutesBefore,
        'enableConflictProtection': enableConflictProtection,
        'locationConfirmed': locationConfirmed,
        'locationSource': locationSource,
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
      enableAdhanSound: json['enableAdhanSound'] as bool? ?? true,
      adhanRespectSilent: json['adhanRespectSilent'] as bool? ?? false,
      reminderMinutesBefore: json['reminderMinutesBefore'] as int? ?? 0,
      enableConflictProtection: json['enableConflictProtection'] as bool? ?? true,
      locationConfirmed: json['locationConfirmed'] as bool? ?? false,
      locationSource: json['locationSource'] as String? ?? 'default',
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
