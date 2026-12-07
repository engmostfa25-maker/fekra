import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../core/utils/time_format.dart';

/// شاشة الأذان: بتطلع فوق كل حاجة وقت الصلاة، وفيها زرار وقف كبير.
/// مش بتعتمد على الثيم عشان تبان بنفس الشكل على أي موبايل وأي وضع.
class AdhanPlayingScreen extends StatelessWidget {
  final String prayerName;
  final DateTime now;
  final VoidCallback onStop;

  const AdhanPlayingScreen({
    Key? key,
    required this.prayerName,
    required this.now,
    required this.onStop,
  }) : super(key: key);

  static const Color _night = Color(0xFF07231C);
  static const Color _nightDeep = Color(0xFF03120F);
  static const Color _mint = Color(0xFF6FE3B4);
  static const Color _soft = Color(0xFFBFD9CE);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _night,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_night, _nightDeep],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
            child: Column(
              children: [
                const Spacer(flex: 2),
                Container(
                  width: 96,
                  height: 96,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _mint.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(color: _mint.withValues(alpha: 0.45), width: 1.4),
                  ),
                  child: const Icon(CupertinoIcons.bell_fill, size: 44, color: _mint),
                ),
                const SizedBox(height: 26),
                const Text(
                  'الأذان',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'حان الآن موعد صلاة $prayerName',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: _soft,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  fmtTime12(now),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: _soft),
                ),
                const Spacer(flex: 2),
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  color: _mint,
                  borderRadius: BorderRadius.circular(16),
                  onPressed: onStop,
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(CupertinoIcons.stop_fill, size: 18, color: _nightDeep),
                      SizedBox(width: 8),
                      Text(
                        'وقف الأذان',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: _nightDeep,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'الأذان هيكمّل لحد ما تدوس وقف، حتى لو الشاشة مقفولة.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11.5, color: _soft, height: 1.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
