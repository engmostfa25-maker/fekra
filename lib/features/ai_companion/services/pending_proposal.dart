/// العملية اللي ميرا جهزتها ولسه مستنية تأكيد.
///
/// لو رد باسم حساب ("حساب محمود منصور")، الاسم بيتربط بالمعلّق بدل ما يتوه:
/// النص بيبقى "سجل مصروف 5000 جنيه على حساب محمود منصور"، والشيت بتفتح على
/// كده، والحفظ لسه بدوسة منه.
String attachAccountToProposal(String proposal, String person) {
  final p = proposal.trim();
  final name = person.trim();
  if (name.isEmpty) return p;
  if (p.contains(name)) return p;
  return '$p على حساب $name';
}
