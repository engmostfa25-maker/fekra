// توليد صورة للمعاينة فقط (مش جزء من التطبيق).
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/notifications/widgets/notification_health_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _loadFont(String family, String path) async {
  final file = File(path);
  if (!file.existsSync()) return;
  final bytes = file.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

/// الكارت بيسأل النظام عن إذن التنبيهات والمنبهات الدقيقة. في الاختبار مفيش
/// نظام، فالردود بتتزوّد هنا: التنبيهات شغالة والمنبهات الدقيقة مسموحة.
void _mockPlatform() {
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    const MethodChannel('dexterous.com/flutter/local_notifications'),
    (call) async {
      switch (call.method) {
        case 'areNotificationsEnabled':
        case 'canScheduleExactNotifications':
          return true;
        case 'pendingNotificationRequests':
        case 'pendingNotificationRequestCount':
          return <Object?>[];
        default:
          return null;
      }
    },
  );
  messenger.setMockMethodCallHandler(
    const MethodChannel('flutter_timezone'),
    (call) async => 'Africa/Cairo',
  );
  messenger.setMockMethodCallHandler(
    const MethodChannel('com.fekra.app/mic_permission'),
    (call) async => 'granted',
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    _mockPlatform();
  });

  setUpAll(() async {
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    await _loadFont('CupertinoIcons',
        '/home/sandbox/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf');
    await _loadFont('packages/cupertino_icons/CupertinoIcons',
        '/home/sandbox/.pub-cache/hosted/pub.dev/cupertino_icons-1.0.9/assets/CupertinoIcons.ttf');
    await _loadFont('MaterialIcons',
        '/home/sandbox/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  testWidgets('notification health card at 390', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        builder: (context, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: const Scaffold(
          backgroundColor: Color(0xFFF5F5F7),
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.all(Radius.circular(16)),
                child: NotificationHealthCard(),
              ),
            ),
          ),
        ),
      ),
    );

    // الكارت بيسأل النظام عن حالة الإشعارات بشكل async حقيقي، فلازم وقت
    // حقيقي يعدّي مش بس pump.
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    // مش بنستخدم pumpAndSettle: الكارت بيسأل عن حالة الإشعارات كل شوية،
    // فمفيش لحظة «سكون» يقف عندها الاختبار. بنمشي وقت محدود وبس.
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(find.textContaining('التنبيهات'), findsWidgets);
    expect(find.text('جرّب إشعار بعد دقيقة'), findsOneWidget);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/notification_health.png'),
    );
  });
}
