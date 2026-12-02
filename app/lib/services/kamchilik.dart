import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// O'ZINI RIVOJLANTIRISH — ilova ishlash paytida o'z kamchiliklarini
/// o'zi qayd etadi.
///
/// Masalan: arabcha matn bosilganda uning tayyor ovozi topilmasa (shuning
/// uchun telefon ovozsiz qolishi mumkin), shu matn ro'yxatga yoziladi.
/// Bosh ekranda «Ilovani yaxshilash» kartasi chiqadi — bir bosishda
/// hisobot nusxalanadi va ishlab chiquvchiga yuboriladi; keyingi
/// yangilanishda o'sha kamchiliklar yopiladi. Ilova ishlatilgan sari
/// o'zining bo'sh joylarini topib boradi.
class Kamchilik {
  Kamchilik._();
  static final Kamchilik instance = Kamchilik._();

  static const _kalit = 'kamchilik.ovozsiz';
  static const _chegara = 300;

  /// Ovozi topilmagan matnlar (eng yangisi oxirida).
  final ValueNotifier<List<String>> ovozsiz = ValueNotifier(const []);

  Future<void> yukla() async {
    try {
      final p = await SharedPreferences.getInstance();
      ovozsiz.value = p.getStringList(_kalit) ?? const [];
    } catch (_) {}
  }

  Future<void> ovozYoq(String matn) async {
    final t = matn.trim();
    if (t.isEmpty || ovozsiz.value.contains(t)) return;
    final yangi = [...ovozsiz.value, t];
    if (yangi.length > _chegara) yangi.removeRange(0, yangi.length - _chegara);
    ovozsiz.value = yangi;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_kalit, yangi);
    } catch (_) {}
  }

  /// Yangi versiyada ovozi paydo bo'lganlarni ro'yxatdan chiqaradi.
  Future<void> tozala(bool Function(String) ovoziBor) async {
    final qoldi = ovozsiz.value.where((t) => !ovoziBor(t)).toList();
    if (qoldi.length == ovozsiz.value.length) return;
    ovozsiz.value = qoldi;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_kalit, qoldi);
    } catch (_) {}
  }

  String hisobot() =>
      'Ilova hisobot — ovozi yo\'q matnlar (${ovozsiz.value.length}):\n'
      '${ovozsiz.value.join('\n')}';

  Future<void> hammasiniOchir() async {
    ovozsiz.value = const [];
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove(_kalit);
    } catch (_) {}
  }
}

/// Bosh ekrandagi karta — faqat kamchilik topilganda ko'rinadi.
class KamchilikKarta extends StatelessWidget {
  const KamchilikKarta({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<String>>(
      valueListenable: Kamchilik.instance.ovozsiz,
      builder: (context, royxat, _) {
        if (royxat.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Material(
            color: const Color(0xFF0F766E),
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _oyna(context),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Icon(Icons.auto_fix_high_rounded,
                        color: Colors.white),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Ilovani yaxshilash',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            'Ilova ${royxat.length} ta ovozsiz matn topdi — '
                            'hisobotni yuboring, keyingi yangilanishda tuzatiladi',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_rounded,
                        color: Colors.white),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _oyna(BuildContext context) {
    final k = Kamchilik.instance;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Ovozi topilmagan matnlar',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              ),
              const SizedBox(height: 4),
              const Text(
                "«Hisobotni nusxalash»ni bosing va ishlab chiquvchiga "
                "(Telegram) yuboring.",
                style: TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(c).size.height * 0.45,
                ),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final t in k.ovozsiz.value.reversed)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          t,
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(fontSize: 18),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                icon: const Icon(Icons.copy_rounded),
                label: const Text('Hisobotni nusxalash'),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: k.hisobot()));
                  if (c.mounted) {
                    ScaffoldMessenger.of(c).showSnackBar(
                      const SnackBar(content: Text('Nusxalandi')),
                    );
                  }
                },
              ),
              TextButton(
                onPressed: () {
                  k.hammasiniOchir();
                  Navigator.pop(c);
                },
                child: const Text('Yuborildi — ro\'yxatni tozalash'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
