import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// Shared UI and validation helpers for e-KTP and SIM A document upload.
class IdentityVerificationSection extends StatelessWidget {
  const IdentityVerificationSection({
    super.key,
    required this.onDocumentPicked,
    required this.onAgreedChanged,
    this.requireSim = true,
    this.ktpBytes,
    this.simBytes,
    this.existingKtpUrl,
    this.existingSimUrl,
    this.agreed = false,
    this.busy = false,
    this.verificationStatus = 'unverified',
    this.isLoadingStatus = false,
    this.selectedSubtitle = 'Foto dipilih • siap dikirim',
  });

  final bool requireSim;
  String get _identityLabel => requireSim ? 'e-KTP dan SIM A' : 'e-KTP';
  final Uint8List? ktpBytes;
  final Uint8List? simBytes;
  final String? existingKtpUrl;
  final String? existingSimUrl;
  final bool agreed;
  final bool busy;
  final String verificationStatus;
  final bool isLoadingStatus;
  final String selectedSubtitle;
  final void Function(String key, XFile file, Uint8List bytes) onDocumentPicked;
  final ValueChanged<bool> onAgreedChanged;

  static const Color _blue = Color(0xFF005BCB);
  static const Color _muted = Color(0xFF687387);
  static const int _maxFileBytes = 10 * 1024 * 1024;
  static const List<int> _pngSignature = [137, 80, 78, 71, 13, 10, 26, 10];

  /// Validates JPEG or PNG magic bytes instead of relying on filename alone.
  static bool isValidImageBytes(Uint8List bytes) {
    final isJpeg = bytes.length >= 3 &&
        bytes[0] == 255 &&
        bytes[1] == 216 &&
        bytes[2] == 255;
    if (isJpeg) return true;

    if (bytes.length < _pngSignature.length) return false;
    for (var i = 0; i < _pngSignature.length; i++) {
      if (bytes[i] != _pngSignature[i]) return false;
    }
    return true;
  }

  /// Opens camera/gallery sheet and returns a validated JPG/PNG file <= 10 MB.
  static Future<({XFile file, Uint8List bytes})?> pickValidatedImage(
      BuildContext context,
      ImagePicker picker,
      ) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Ambil foto'),
              onTap: () => Navigator.pop(sheet, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Pilih dari galeri'),
              onTap: () => Navigator.pop(sheet, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !context.mounted) return null;

    try {
      final file = await picker.pickImage(source: source);
      if (file == null) return null;

      if (await file.length() > _maxFileBytes) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Ukuran foto maksimal 10 MB.')),
          );
        }
        return null;
      }

      final bytes = await file.readAsBytes();
      if (!isValidImageBytes(bytes)) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Gunakan foto JPG atau PNG.')),
          );
        }
        return null;
      }

      return (file: file, bytes: bytes);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Foto tidak dapat dibuka. Periksa izin kamera/galeri.',
            ),
          ),
        );
      }
      return null;
    }
  }

  Future<void> _handlePick(BuildContext context, String key) async {
    if (busy) return;
    final picked = await pickValidatedImage(context, ImagePicker());
    if (picked != null) {
      onDocumentPicked(key, picked.file, picked.bytes);
    }
  }

  bool get _hasExistingDocs =>
      verificationStatus != 'rejected' &&
          (existingKtpUrl?.isNotEmpty ?? false) &&
          (!requireSim || (existingSimUrl?.isNotEmpty ?? false));

  Widget _card(Widget child) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: const Color(0xFFE9ECF2)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x08000000),
          offset: Offset(0, 1),
          blurRadius: 2,
        ),
      ],
    ),
    child: child,
  );

  Widget _statusBanner() {
    if (isLoadingStatus) {
      return Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF0FA),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: _blue),
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Memeriksa status verifikasi dokumen...',
                style: TextStyle(fontSize: 11, color: Color(0xFF465166)),
              ),
            ),
          ],
        ),
      );
    }

    IconData icon = Icons.verified_user_outlined;
    Color bgColor = const Color(0xFFEAF0FA);
    Color iconColor = _blue;
    Color textColor = const Color(0xFF465166);
    String message =
        'Lengkapi $_identityLabel untuk proses verifikasi penyewaan.';

    if (verificationStatus == 'verified' && _hasExistingDocs) {
      icon = Icons.verified_rounded;
      bgColor = const Color(0xFFE9F7EF);
      iconColor = const Color(0xFF1E8E3E);
      textColor = const Color(0xFF137333);
      message =
      '$_identityLabel Anda sudah terverifikasi. Dokumen akan dilampirkan otomatis, atau ketuk kartu untuk mengganti foto.';
    } else if (verificationStatus == 'pending' && _hasExistingDocs) {
      icon = Icons.hourglass_top_rounded;
      bgColor = const Color(0xFFFFF7E6);
      iconColor = const Color(0xFFD46B08);
      textColor = const Color(0xFF98610B);
      message =
      'Dokumen $_identityLabel sebelumnya sedang ditinjau admin. Anda dapat langsung melanjutkan dengan dokumen tersimpan atau mengganti foto.';
    } else if (verificationStatus == 'rejected') {
      icon = Icons.error_outline_rounded;
      bgColor = const Color(0xFFFDECEE);
      iconColor = const Color(0xFFD92D20);
      textColor = const Color(0xFFB42318);
      message =
      'Verifikasi dokumen sebelumnya ditolak. Silakan unggah ulang foto $_identityLabel yang jelas.';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: iconColor, size: 19),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 11, color: textColor, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _document(
      BuildContext context, {
        required String docKey,
        required String title,
        required String subtitle,
        required String prompt,
        required IconData icon,
        required String hint,
        required Uint8List? preview,
        required String? existingUrl,
      }) {
    final hasReusableUrl = verificationStatus != 'rejected' &&
        (existingUrl?.isNotEmpty ?? false);
    final hasAnyPreview = preview != null || hasReusableUrl;

    String badgeText = 'Wajib';
    Color badgeBg = const Color(0xFFFBE7EA);
    Color badgeFg = const Color(0xFFC90000);

    if (preview != null) {
      badgeText = 'Dipilih';
      badgeBg = const Color(0xFFE7EDF8);
      badgeFg = _blue;
    } else if (hasReusableUrl && verificationStatus == 'verified') {
      badgeText = 'Terverifikasi';
      badgeBg = const Color(0xFFE9F7EF);
      badgeFg = const Color(0xFF137333);
    } else if (hasReusableUrl && verificationStatus == 'pending') {
      badgeText = 'Tersimpan';
      badgeBg = const Color(0xFFFFF7E6);
      badgeFg = const Color(0xFF98610B);
    }

    String statusLine = '(JPG atau PNG • Maks. 10 MB)';
    if (preview != null) {
      statusLine = selectedSubtitle;
    } else if (hasReusableUrl) {
      statusLine = verificationStatus == 'verified'
          ? 'Dokumen sudah terverifikasi • siap dilampirkan'
          : 'Dokumen tersimpan • sedang ditinjau';
    }

    return Column(
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: const Color(0xFFE5EEFF),
              child: Icon(icon, size: 22, color: _blue),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11,
                      color: _muted,
                      letterSpacing: .25,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                badgeText,
                style: TextStyle(
                  color: badgeFg,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        _card(
          Padding(
            padding: const EdgeInsets.all(12),
            child: Material(
              color: const Color(0xFFF4F4F9),
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                onTap: busy ? null : () => _handlePick(context, docKey),
                borderRadius: BorderRadius.circular(12),
                child: CustomPaint(
                  painter: _DashedBorder(),
                  child: SizedBox(
                    width: double.infinity,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 22,
                      ),
                      child: Column(
                        children: [
                          if (preview != null)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.memory(
                                preview,
                                height: 110,
                                width: double.infinity,
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) => const Icon(
                                  Icons.broken_image_outlined,
                                  color: _muted,
                                  size: 48,
                                ),
                              ),
                            )
                          else if (hasReusableUrl)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.network(
                                existingUrl!,
                                height: 110,
                                width: double.infinity,
                                fit: BoxFit.contain,
                                loadingBuilder: (_, child, progress) {
                                  if (progress == null) return child;
                                  return const SizedBox(
                                    height: 110,
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: _blue,
                                      ),
                                    ),
                                  );
                                },
                                errorBuilder: (_, __, ___) => const Icon(
                                  Icons.broken_image_outlined,
                                  color: _muted,
                                  size: 48,
                                ),
                              ),
                            )
                          else
                            CircleAvatar(
                              radius: 25,
                              backgroundColor: const Color(0xFFDDE7F8),
                              child: Icon(icon, size: 28, color: _blue),
                            ),
                          const SizedBox(height: 12),
                          Text(
                            hasAnyPreview ? 'Ketuk untuk Ganti Foto' : prompt,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            statusLine,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 11, color: _muted),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE7EDF8),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              hint,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: _blue,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _tip(IconData icon, String label) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F4F9),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Column(
        children: [
          Icon(icon, color: _blue, size: 20),
          const SizedBox(height: 5),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _statusBanner(),
        _document(
          context,
          docKey: 'ktp',
          title: 'e-KTP',
          subtitle: 'Kartu Tanda Penduduk Republik Indonesia',
          prompt: 'Ketuk untuk Unggah Foto e-KTP',
          icon: Icons.badge_outlined,
          hint: 'Pastikan data identitas terbaca',
          preview: ktpBytes,
          existingUrl: existingKtpUrl,
        ),
        if (requireSim) _document(
          context,
          docKey: 'sim',
          title: 'SIM A Pengemudi',
          subtitle: 'Surat Izin Mengemudi Kendaraan Roda 4',
          prompt: 'Ketuk untuk Unggah Foto SIM A',
          icon: Icons.directions_car_outlined,
          hint: 'Masa berlaku SIM masih aktif',
          preview: simBytes,
          existingUrl: existingSimUrl,
        ),
        _card(
          Padding(
            padding: const EdgeInsets.all(13),
            child: Column(
              children: [
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: Color(0xFFEAF2FF),
                      child: Icon(Icons.lock_outline, color: _blue, size: 21),
                    ),
                    SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Panduan Foto Dokumen',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Gunakan foto yang jelas agar dokumen dapat diperiksa.',
                            style: TextStyle(
                              fontSize: 11,
                              height: 1.5,
                              color: _muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _tip(Icons.blur_off, 'Tidak Buram'),
                    const SizedBox(width: 8),
                    _tip(Icons.flare, 'Bebas Kilau Flash'),
                    const SizedBox(width: 8),
                    _tip(Icons.crop_free, '4 Sudut Jelas'),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        InkWell(
          onTap: busy ? null : () => onAgreedChanged(!agreed),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF4F4F9),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE9ECF2)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 26,
                  height: 28,
                  child: Checkbox(
                    value: agreed,
                    activeColor: _blue,
                    onChanged: busy
                        ? null
                        : (value) => onAgreedChanged(value ?? false),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Saya menyatakan dengan sebenar-benarnya '
                        'bahwa identitas $_identityLabel di atas adalah milik saya pribadi, '
                        'masih berlaku sah, dan siap menunjukkan fisik aslinya saat '
                        'serah terima kendaraan.',
                    style: const TextStyle(fontSize: 11, height: 1.45),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DashedBorder extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFABC6F3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)),
      );
    for (final metric in path.computeMetrics()) {
      for (double start = 0; start < metric.length; start += 12) {
        canvas.drawPath(metric.extractPath(start, start + 7), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorder oldDelegate) => false;
}
