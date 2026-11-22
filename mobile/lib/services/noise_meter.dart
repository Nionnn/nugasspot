import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:record/record.dart';
import 'auth_service.dart' show ApiException;

/// Estimasi kebisingan dari mikrofon.
///
/// Catatan: mikrofon ponsel tidak terkalibrasi. Hasilnya adalah INDIKATOR RELATIF,
/// bukan pengukuran dB SPL yang akurat. Audio diproses di memori dan tidak disimpan.
class NoiseMeter {
  /// Offset kasar dBFS -> perkiraan dB. Boleh dikalibrasi ulang setelah uji lapangan.
  static const double calibrationOffsetDb = 90;
  static const double minDb = 20;
  static const double maxDb = 120;

  final AudioRecorder _recorder = AudioRecorder();

  /// Merekam [duration], lalu mengembalikan rata-rata level (Leq) dalam dB,
  /// dibatasi ke rentang yang diterima backend (20-120).
  Future<double> measure({
    Duration duration = const Duration(seconds: 10),
    void Function(double db, double progress)? onUpdate,
  }) async {
    if (!await _recorder.hasPermission()) {
      throw ApiException('Izin mikrofon ditolak. Izin dibutuhkan untuk mengukur kebisingan.');
    }

    final Stream<Uint8List> stream;
    try {
      stream = await _recorder.startStream(const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 44100,
        numChannels: 1,
      ));
    } catch (_) {
      throw ApiException('Mikrofon tidak dapat dipakai. Tutup aplikasi lain yang memakai mikrofon.');
    }

    final started = DateTime.now();
    var energySum = 0.0;
    var chunks = 0;
    final done = Completer<void>();

    final sub = stream.listen(
      (data) {
        final db = _chunkDb(data);
        if (db == null) return;
        energySum += math.pow(10, db / 10);
        chunks++;
        final elapsed = DateTime.now().difference(started);
        onUpdate?.call(
          db.clamp(minDb, maxDb).toDouble(),
          (elapsed.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0).toDouble(),
        );
        if (elapsed >= duration && !done.isCompleted) done.complete();
      },
      onError: (_) {
        if (!done.isCompleted) done.completeError(ApiException('Mikrofon gagal merekam.'));
      },
      onDone: () {
        if (!done.isCompleted) done.complete();
      },
    );

    try {
      await done.future.timeout(duration + const Duration(seconds: 5));
    } on TimeoutException {
      throw ApiException('Pengukuran kebisingan terlalu lama. Coba lagi.');
    } finally {
      await sub.cancel();
      await _recorder.stop();
    }

    if (chunks == 0) throw ApiException('Tidak ada suara terekam. Coba lagi.');
    final leq = 10 * math.log(energySum / chunks) / math.ln10;
    return leq.clamp(minDb, maxDb).toDouble();
  }

  Future<void> dispose() => _recorder.dispose();

  /// Level satu potongan audio PCM16 (mono) dalam dB, atau null bila kosong.
  double? _chunkDb(Uint8List data) {
    final n = data.lengthInBytes ~/ 2;
    if (n == 0) return null;
    final bytes = ByteData.sublistView(data);
    var sumSq = 0.0;
    for (var i = 0; i < n; i++) {
      final s = bytes.getInt16(i * 2, Endian.little) / 32768.0;
      sumSq += s * s;
    }
    final rms = math.max(math.sqrt(sumSq / n), 1e-9);
    final dbfs = 20 * math.log(rms) / math.ln10;
    return dbfs + calibrationOffsetDb;
  }
}
