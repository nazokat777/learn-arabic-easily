import 'package:flutter/material.dart' hide Text;
import 'package:shared_preferences/shared_preferences.dart';

import '../mashq/element.dart';
import '../mashq/mashq_ekran.dart';
import '../widgets/entrance.dart';
import '../widgets/motion.dart';
import '../widgets/uz_text.dart';

/// TO'LIQ IMTIHON — 1-darsdan shu darsgacha bo'lgan lug'atning HAR BIR
/// so'zi kamida bir marta so'raladi, birortasi qolib ketmaydi.
///
/// Nega alohida: oddiy imtihon har safar 50 ta zaif so'zni oladi — tasodif
/// tufayli ba'zi so'z umuman chiqmasligi mumkin. Bu yerda havza tartib bilan
/// bo'limlarga bo'linadi; qaysi so'z HAQIQATAN so'ralgani (javob berilgani)
/// telefonda saqlanadi, chiqib ketsangiz ham keyingi safar qolgan joydan
/// davom etadi.
///
/// O'zini moslaydi: bo'lim hajmi oldingi bo'limdagi natijaga qarab
/// o'zgaradi — yaxshi bo'lsa kattalashadi, qiyin bo'lsa kichrayadi;
/// birinchi urinishda xato qilingan so'zlar alohida yig'ilib, oxirida
/// qayta ishlanadi.
class ToliqImtihon {
  final String id;
  final List<MashqElement> havza;
  ToliqImtihon(this.id, this.havza);

  static const _minHajm = 20, _maxHajm = 80, _boshHajm = 40;

  Set<String> soralgan = {};
  Set<String> xatolar = {};
  int hajm = _boshHajm;

  String get _k => 'toliqImtihon.$id';

  Future<void> yukla() async {
    final p = await SharedPreferences.getInstance();
    soralgan = (p.getStringList('$_k.soralgan') ?? []).toSet();
    xatolar = (p.getStringList('$_k.xato') ?? []).toSet();
    hajm = p.getInt('toliqImtihon.hajm') ?? _boshHajm;
  }

  Future<void> _saqla() async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList('$_k.soralgan', soralgan.toList());
    await p.setStringList('$_k.xato', xatolar.toList());
    await p.setInt('toliqImtihon.hajm', hajm);
  }

  int get jami => havza.length;
  int get tekshirildi => havza.where((e) => soralgan.contains(e.kalit)).length;
  bool get tugadi => jami > 0 && tekshirildi >= jami;
  List<MashqElement> get xatoElementlar =>
      havza.where((e) => xatolar.contains(e.kalit)).toList();

  /// Hali so'ralmaganlar — kitob tartibida (1-darsdan boshlab).
  List<MashqElement> keyingiBolim() =>
      havza.where((e) => !soralgan.contains(e.kalit)).take(hajm).toList();

  Future<void> qaytaBoshla() async {
    soralgan = {};
    xatolar = {};
    await _saqla();
  }

  /// Bir bo'limni o'tkazadi; natijaga qarab keyingi bo'lim hajmini moslaydi.
  Future<void> bolimOtkaz(BuildContext context, String sarlavha) async {
    final bolim = keyingiBolim();
    if (bolim.isEmpty) return;
    var togri = 0, javob = 0;
    final birinchi = <String>{};
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MashqEkran(
          sarlavha: sarlavha,
          darsniki: bolim,
          oldingilar: havza,
          onJavob: (e, t) {
            // Faqat birinchi javob baholanadi — qayta chiqqani hisob emas.
            if (birinchi.add(e.kalit)) {
              javob++;
              if (t) {
                togri++;
              } else {
                xatolar.add(e.kalit);
              }
            }
            soralgan.add(e.kalit);
            _saqla();
          },
        ),
      ),
    );
    if (javob >= 10) {
      final ulush = togri / javob;
      if (ulush >= 0.9) {
        hajm = (hajm + 10).clamp(_minHajm, _maxHajm);
      } else if (ulush < 0.7) {
        hajm = (hajm - 10).clamp(_minHajm, _maxHajm);
      }
    }
    await _saqla();
  }

  /// Xato qilingan so'zlarni qayta ishlash; endi to'g'ri topilganlari
  /// ro'yxatdan chiqadi.
  Future<void> xatolarniIshla(BuildContext context, String sarlavha) async {
    final x = xatoElementlar;
    if (x.isEmpty) return;
    final birinchi = <String>{};
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MashqEkran(
          sarlavha: sarlavha,
          darsniki: x,
          oldingilar: havza,
          onJavob: (e, t) {
            if (birinchi.add(e.kalit) && t) xatolar.remove(e.kalit);
            _saqla();
          },
        ),
      ),
    );
    await _saqla();
  }
}

/// Imtihon sahifasining eng tepasidagi karta.
class ToliqImtihonKarta extends StatefulWidget {
  final String id;
  final String nom;
  final List<MashqElement> havza;
  final VoidCallback? yangilandi;
  const ToliqImtihonKarta({
    super.key,
    required this.id,
    required this.nom,
    required this.havza,
    this.yangilandi,
  });

  @override
  State<ToliqImtihonKarta> createState() => _ToliqImtihonKartaState();
}

class _ToliqImtihonKartaState extends State<ToliqImtihonKarta> {
  late final ToliqImtihon _t = ToliqImtihon(widget.id, widget.havza);
  bool _tayyor = false;

  @override
  void initState() {
    super.initState();
    _t.yukla().then((_) {
      if (mounted) setState(() => _tayyor = true);
    });
  }

  Future<void> _ish(Future<void> Function() f) async {
    await f();
    if (!mounted) return;
    setState(() {});
    widget.yangilandi?.call();
  }

  @override
  Widget build(BuildContext context) {
    if (!_tayyor) return const SizedBox(height: 8);
    final jami = _t.jami, tek = _t.tekshirildi;
    final xato = _t.xatolar.length;
    final tugadi = _t.tugadi;
    final qolgan = jami - tek;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFB91C1C), Color(0xFF7C3AED)],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.fact_check_rounded, color: Colors.white),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  "TO'LIQ IMTIHON — ${widget.nom}",
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            "Hamma $jami so'z bittadan so'raladi — birortasi qolmaydi. "
            "Chiqib ketsangiz, qolgan joydan davom etadi.",
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.88),
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 10),
          AnimatedBar(
            value: jami == 0 ? 0 : tek / jami,
            height: 10,
            color: Colors.white,
            background: Colors.white.withValues(alpha: 0.25),
          ),
          const SizedBox(height: 6),
          Text(
            "So'ralgan: $tek / $jami"
            "${xato > 0 ? "   ·   xato: $xato" : ""}"
            "${tugadi ? "" : "   ·   keyingi bo'lim: ${qolgan < _t.hajm ? qolgan : _t.hajm} ta"}",
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!tugadi)
                _btn(
                  tek == 0 ? 'Boshlash' : 'Davom etish',
                  Icons.play_arrow_rounded,
                  () => _ish(
                    () => _t.bolimOtkaz(
                      context,
                      "To'liq imtihon — ${widget.nom}",
                    ),
                  ),
                ),
              if (xato > 0)
                _btn(
                  'Xatolarni qayta ishlash ($xato)',
                  Icons.replay_rounded,
                  () => _ish(
                    () => _t.xatolarniIshla(context, 'Imtihon — xatolarim'),
                  ),
                ),
              if (tek > 0)
                _btn(
                  'Qaytadan',
                  Icons.restart_alt_rounded,
                  () => _ish(_t.qaytaBoshla),
                  yengil: true,
                ),
            ],
          ),
          if (tugadi)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                xato == 0
                    ? "Tabriklaymiz! Hamma so'z tekshirildi, xato qolmadi."
                    : "Hamma so'z tekshirildi. Endi xatolarni ishlang.",
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _btn(
    String nom,
    IconData ikon,
    VoidCallback f, {
    bool yengil = false,
  }) => PressableScale(
    child: Material(
      color: yengil ? Colors.white.withValues(alpha: 0.18) : Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: f,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                ikon,
                size: 20,
                color: yengil ? Colors.white : const Color(0xFFB91C1C),
              ),
              const SizedBox(width: 6),
              Text(
                nom,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: yengil ? Colors.white : const Color(0xFFB91C1C),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
