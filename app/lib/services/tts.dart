import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Icons;
import 'package:flutter_tts/flutter_tts.dart';

import 'kamchilik.dart';
import 'vocab_audio.dart';
import 'xabar.dart';

/// Arabcha talaffuz uchun audio xizmati (matndan-nutqqa).
/// Brauzer (web) va mobil qurilma TTS'idan foydalanadi — audio fayllar shart emas.
/// Arabcha ovoz bo'lmasa, jimgina o'chib qoladi (ilova buzilmaydi).
class Tts {
  Tts._();
  static final Tts instance = Tts._();

  final FlutterTts _tts = FlutterTts();
  bool _ready = false;
  StreamSubscription<void>? _audioSub;
  bool _available = true;

  /// Hozir nimadir o'qilyaptimi (UI holati uchun).
  final ValueNotifier<String?> speakingId = ValueNotifier(null);

  Future<void> _ensure() async {
    if (_ready) return;
    try {
      await _tts.setLanguage('ar-SA');
      await _tts.setSpeechRate(
        kIsWeb ? 0.9 : 0.42,
      ); // sekinroq — o'rganish uchun
      await _tts.setPitch(1.0);
      await _tts.setVolume(1.0);
      await _tts.awaitSpeakCompletion(true);
      _tts.setCompletionHandler(() => speakingId.value = null);
      _tts.setCancelHandler(() => speakingId.value = null);
      _tts.setErrorHandler((_) => speakingId.value = null);
    } catch (_) {
      _available = false;
    }
    _ready = true;
  }

  /// Ilova ishga tushganda chaqiriladi — sozlashni oldindan bajarib qo'yadi.
  ///
  /// Bu muhim: telefon brauzerlari ovozni faqat foydalanuvchi bosgan paytda
  /// ruxsat beradi. Agar tugma bosilganda oldin `await` qilsak, o'sha «bosish
  /// oynasi» yopilib, ovoz jimgina bloklanadi. Shuning uchun sozlash oldindan
  /// bajariladi va [speak] hech narsa kutmasdan darrov gapiradi.
  Future<void> init() => _ensure();

  /// Arabcha matnni o'qiydi. [id] — UI'da qaysi element «o'qilyapti»ni ko'rsatish uchun.
  ///
  /// Avval TAYYOR OVOZ FAYLI qidiriladi — lug'at so'zlari ham, o'qish matnining
  /// jumlalari ham fayl bilan keladi. Topilsa o'sha ijro etiladi, ya'ni telefonda
  /// arabcha TTS ovozi bo'lmasa ham eshitiladi. Topilmasa (masalan foydalanuvchi
  /// bosgan alohida so'z) qurilma TTS'iga o'tamiz.
  Future<void> speak(String text, {String? id}) async {
    // «ماضي (moziy)» — lotin izoh o'qilmasin: faqat arabcha qism.
    final clean = text
        .replaceAll(RegExp(r'\s*\([^)]*[A-Za-z][^)]*\)'), '')
        // «قُعُودٌ = جَلَسَ» — «=» o'qilmasin, ikki so'z orasida pauza.
        .replaceAll(RegExp(r'\s*=\s*'), '، ')
        .trim();
    if (clean.isEmpty) return;

    if (VocabAudio.instance.has(clean)) {
      speakingId.value = id ?? clean;
      unawaited(_tts.stop());
      final played = await VocabAudio.instance.play(clean);
      if (played) {
        _audioSub?.cancel();
        _audioSub = VocabAudio.instance.onComplete.listen((_) {
          if (speakingId.value == (id ?? clean)) speakingId.value = null;
        });
        return;
      }
      speakingId.value = null; // ijro bo'lmadi — TTS'ga qaytamiz
      // Klip bor edi, lekin ijro bo'lmadi (tarmoq, plagin). Jim o'tmaydi:
      // foydalanuvchi sababni va nima qilishni biladi.
      xabarBer(
        "Ovoz yuklanmadi — internetni tekshirib, yana bosing.",
        ikon: Icons.volume_off_rounded,
      );
    }

    // Tayyor ovoz topilmadi — kamchilik sifatida qayd etiladi (arabcha bo'lsa).
    if (!VocabAudio.instance.has(clean) &&
        RegExp(r'[ء-ي]').hasMatch(clean)) {
      unawaited(Kamchilik.instance.ovozYoq(clean));
    }
    if (!_ready) await _ensure(); // odatda init() tufayli bu yerga tushmaydi
    if (!_available) {
      xabarBer(
        "Bu qurilmada arabcha ovoz yo'q. Tayyor ovozli so'zlar baribir eshitiladi.",
        ikon: Icons.volume_off_rounded,
      );
      return;
    }
    speakingId.value = id ?? clean;
    try {
      // stop() ni KUTMAYMIZ: bosish oynasidan chiqib ketmaslik uchun.
      // Web Speech API'da cancel() darhol bajariladi.
      unawaited(_tts.stop());
      await _tts.speak(clean);
    } catch (_) {
      speakingId.value = null;
      xabarBer(
        "Ovoz ijro etilmadi — yana bir bor bosib ko'ring.",
        ikon: Icons.volume_off_rounded,
      );
    }
  }

  Future<void> stop() async {
    _audioSub?.cancel();
    _audioSub = null;
    await VocabAudio.instance.stop();
    try {
      await _tts.stop();
    } catch (_) {}
    speakingId.value = null;
  }
}
