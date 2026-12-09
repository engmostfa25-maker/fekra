/// شكل الخزنة: نفس كروت وألوان التطبيق، والكلام بالمصري.
import 'package:flutter/material.dart';

const Color kVaultInk = Color(0xFF1A1D21);
const Color kVaultMuted = Color(0xFF6B7280);
const Color kVaultLine = Color(0xFFE5E7EB);
const Color kVaultBlue = Color(0xFF007AFF);
const Color kVaultBg = Color(0xFFF7F8FA);
const Color kVaultAmber = Color(0xFFB45309);
const Color kVaultAmberBg = Color(0xFFFFF7ED);
const Color kVaultAmberLine = Color(0xFFFED7AA);
const Color kVaultRed = Color(0xFFB91C1C);
const Color kVaultGreen = Color(0xFF166534);

TextStyle vaultStyle(double size,
        {FontWeight weight = FontWeight.w600, Color color = kVaultInk}) =>
    TextStyle(fontFamily: 'Cairo', fontSize: size, fontWeight: weight, color: color);

class VaultCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets? padding;

  const VaultCard({super.key, required this.child, this.padding});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding ?? const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: kVaultLine),
        ),
        child: child,
      );
}

class VaultWarnBox extends StatelessWidget {
  final String title;
  final String body;
  final IconData icon;

  const VaultWarnBox({
    super.key,
    required this.title,
    required this.body,
    this.icon = Icons.smartphone,
  });

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: kVaultAmberBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: kVaultAmberLine),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: kVaultAmber),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: vaultStyle(12, weight: FontWeight.w800, color: kVaultAmber)),
                  const SizedBox(height: 3),
                  Text(body,
                      style: vaultStyle(11, color: kVaultAmber, weight: FontWeight.w500)),
                ],
              ),
            ),
          ],
        ),
      );
}
