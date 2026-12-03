import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/cloudinary_service.dart';
import '../../widgets/identify_verification_section.dart';

/// Pemilihan foto lokal. Unggah server dan penyimpanan draf harus disambungkan
/// melalui onContinue / onSaveDraft. Tidak mengklaim enkripsi atau liveness.
class VerificationScreen extends StatefulWidget {
  const VerificationScreen(
      {super.key, required this.carId, this.onContinue, this.onSaveDraft});
  final String carId;
  final Future<void> Function(Map<String, XFile> files)? onContinue;
  final Future<void> Function(Map<String, XFile> files, bool agreed)?
  onSaveDraft;

  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen> {
  static const blue = Color(0xFF005BCB);
  static const muted = Color(0xFF687387);
  final Map<String, XFile> _files = {};
  final Map<String, Uint8List> _previews = {};
  bool _agreed = false;
  bool _busy = false;
  String _busyText = '';
  bool get _complete =>
      _files.containsKey('ktp') && _files.containsKey('sim') && _agreed;

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _submit({bool draft = false}) async {
    if (_busy) return;

    if (draft) {
      if (widget.onSaveDraft != null) {
        setState(() => _busy = true);
        try {
          await widget.onSaveDraft!(Map.unmodifiable(_files), _agreed);
          if (mounted) _message('Draf tersimpan.');
        } catch (_) {
          if (mounted) _message('Gagal menyimpan draf.');
        } finally {
          if (mounted) setState(() => _busy = false);
        }
      } else {
        _message('Draf tersimpan di perangkat.');
      }
      return;
    }

    if (!_complete) {
      _message('Harap lengkapi semua dokumen dan setujui pernyataan.');
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _message('Silakan login terlebih dahulu untuk verifikasi identitas.');
      return;
    }

    setState(() {
      _busy = true;
      _busyText = 'Mengunggah KTP...';
    });

    try {
      if (widget.onContinue != null) {
        await widget.onContinue!(Map.unmodifiable(_files));
        return;
      }

      // 1. Upload KTP
      final ktpUrl = await CloudinaryService.uploadImage(
        file: _files['ktp']!,
        folder: 'verifications/${user.uid}',
      );

      if (mounted) setState(() => _busyText = 'Mengunggah SIM A...');

      // 2. Upload SIM A
      final simUrl = await CloudinaryService.uploadImage(
        file: _files['sim']!,
        folder: 'verifications/${user.uid}',
      );

      if (mounted) setState(() => _busyText = 'Menyimpan data...');

      // 3. Update data pengguna di Firestore pada collection users/{uid}
      await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
        'ktpUrl': ktpUrl,
        'simUrl': simUrl,
        'verificationStatus': 'pending',
        'verificationSubmittedAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      // 4. Tampilkan dialog sukses
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogCtx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.check_circle, color: Colors.green),
              SizedBox(width: 8),
              Text('Verifikasi Dikirim', style: TextStyle(fontSize: 18)),
            ],
          ),
          content: const Text(
            'Dokumen identitasmu berhasil diunggah dan sedang dalam peninjauan oleh tim admin. '
                'Kamu bisa melanjutkan penyewaan setelah dokumen disetujui.',
            style: TextStyle(fontSize: 13, height: 1.5),
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogCtx);
                Navigator.pop(context, true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: blue,
                foregroundColor: Colors.white,
              ),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        _message('Pengunggahan gagal: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyText = '';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF9F8FE),
    appBar: AppBar(
        backgroundColor: const Color(0xFFF9F8FE),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 0,
        title: const Text('Proses Verifikasi Lepas Kunci',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        actions: [
          IconButton(
              tooltip: 'Informasi verifikasi',
              icon: const Icon(Icons.info_outline, size: 21),
              onPressed: () => showDialog<void>(
                  context: context,
                  builder: (dialog) => AlertDialog(
                      title: const Text('Verifikasi identitas'),
                      content: const Text(
                          'Lengkapi foto e-KTP, SIM A, dan pernyataan untuk '
                              'melanjutkan. Pemilihan foto belum mengirim dokumen ke server.'),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(dialog),
                            child: const Text('Mengerti'))
                      ]))),
        ]),
    body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
        children: [
          IdentityVerificationSection(
            ktpBytes: _previews['ktp'],
            simBytes: _previews['sim'],
            agreed: _agreed,
            busy: _busy,
            selectedSubtitle: 'Foto dipilih • belum dikirim',
            onDocumentPicked: (key, file, bytes) {
              setState(() {
                _files[key] = file;
                _previews[key] = bytes;
              });
            },
            onAgreedChanged: (value) => setState(() => _agreed = value),
          ),
        ]),
    bottomNavigationBar: Container(
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
        child: SafeArea(
            top: false,
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                      height: 48,
                      child: ElevatedButton(
                          onPressed:
                          _complete && !_busy ? () => _submit() : null,
                          style: ElevatedButton.styleFrom(
                              backgroundColor: blue,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor:
                              const Color(0xFFECF2FF),
                              disabledForegroundColor:
                              const Color(0xFF626A7A),
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12))),
                          child: _busy
                              ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white)),
                              const SizedBox(width: 8),
                              Text(
                                _busyText.isNotEmpty
                                    ? _busyText
                                    : 'Memproses...',
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white),
                              ),
                            ],
                          )
                              : const Text('Lanjutkan →',
                              style: TextStyle(
                                  fontWeight: FontWeight.w600)))),
                  TextButton(
                      onPressed: _busy ? null : () => _submit(draft: true),
                      child: const Text('▣ Simpan Draf & Lengkapi Nanti',
                          style: TextStyle(fontSize: 11, color: muted))),
                ]))),
  );
}
