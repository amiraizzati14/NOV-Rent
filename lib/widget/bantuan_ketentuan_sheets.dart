import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class BantuanKetentuanSheets {
  static const Color _primaryBlue = Color(0xFF005BCB);
  static const Color _softBlue = Color(0xFFEAF2FF);
  static const Color _darkText = Color(0xFF1E293B);
  static const Color _mutedText = Color(0xFF74798D);
  static const Color _cardBg = Color(0xFFF6F8FC);

  // ==========================================================
  // 1. PUSAT BANTUAN & CS 24/7
  // ==========================================================
  static void showPusatBantuan(BuildContext context) {
    _showBaseSheet(
      context: context,
      icon: Icons.support_agent_rounded,
      title: 'Pusat Bantuan & CS 24/7',
      subtitle: 'Layanan bantuan pelanggan NOV Rent siap membantu kapan saja.',
      child: StreamBuilder(
        stream: FirebaseFirestore.instance
            .collection('settings')
            .doc('general')
            .snapshots(),
        builder: (context, snapshot) {
          final data = snapshot.data?.data() ?? <String, dynamic>{};
          final csNumber =
          (data['csPhone'] ?? data['whatsapp'] ?? '0812-3456-7890')
              .toString();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Kartu Kontak CS
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _softBlue,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFD0E2FF)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: _primaryBlue,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.chat_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'WhatsApp & Telepon Admin',
                            style: TextStyle(
                              fontSize: 12,
                              color: _mutedText,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            csNumber,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: _darkText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(
                            text: csNumber.replaceAll(RegExp(r'[^0-9+]'), ''),
                          ),
                        );
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Nomor WhatsApp CS berhasil disalin!'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy_rounded, size: 15),
                      label: const Text(
                        'Salin',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: _primaryBlue,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),
              const Text(
                'Pertanyaan yang Sering Diajukan (FAQ)',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: _darkText,
                ),
              ),
              const SizedBox(height: 10),

              _infoCard(
                title: 'Berapa lama proses verifikasi pembayaran?',
                description:
                'Estimasi verifikasi bukti transfer adalah 10–30 menit pada jam operasional (07:00 – 22:00 WIB). Transaksi di luar jam tersebut diproses pagi hari berikutnya.',
              ),
              _infoCard(
                title: 'Bagaimana cara memperpanjang masa sewa?',
                description:
                'Hubungi CS melalui WhatsApp minimal 6 jam sebelum jadwal pengembalian berakhir agar admin dapat mengecek ketersediaan unit.',
              ),
              _infoCard(
                title: 'Apa yang harus dilakukan jika terjadi kendala di jalan?',
                description:
                'Segera hubungi nomor darurat 24/7 di atas dengan menyertakan kode booking dan lokasi terkini untuk bantuan teknis atau unit pengganti.',
              ),
              _infoCard(
                title: 'Apakah pesanan yang sudah dibayar bisa dibatalkan?',
                description:
                'Pembatalan maksimal H-1 (24 jam sebelum jadwal mulai sewa) dapat diajukan melalui admin untuk proses pengembalian dana.',
              ),
            ],
          );
        },
      ),
    );
  }

  // ==========================================================
  // 2. SYARAT & KETENTUAN SEWA
  // ==========================================================
  static void showSyaratKetentuan(BuildContext context) {
    _showBaseSheet(
      context: context,
      icon: Icons.description_outlined,
      title: 'Syarat & Ketentuan Sewa',
      subtitle: 'Ketentuan umum penyewaan armada di NOV Rent.',
      child: Column(
        children: [
          _infoCard(
            title: '1. Jenis Layanan Sewa',
            description:
            'Tersedia pilihan Lepas Kunci (penyewa bertanggung jawab penuh atas kendaraan selama masa sewa) dan Dengan Sopir (tarif tambahan Rp150.000/hari, belum termasuk biaya makan dan inap sopir untuk rute luar kota).',
          ),
          _infoCard(
            title: '2. Pemesanan & Pembayaran',
            description:
            'Pembayaran dilakukan penuh melalui transfer ke rekening resmi NOV Rent maksimal 24 jam setelah pesanan dibuat, disertai unggahan bukti transfer yang jelas.',
          ),
          _infoCard(
            title: '3. Pengambilan & Pengantaran Unit',
            description:
            'Unit dapat diambil langsung di Pool NOV Rent sesuai jadwal atau diantar ke titik lokasi penyewa dengan biaya pengantaran yang dihitung berdasarkan jarak.',
          ),
          _infoCard(
            title: '4. Kebijakan BBM & Kebersihan Kabin',
            description:
            'Berlaku sistem fair-to-fair (posisi indikator BBM saat dikembalikan wajib sama dengan posisi awal). Dilarang merokok atau membawa hewan peliharaan tanpa kandang di dalam mobil.',
          ),
          _infoCard(
            title: '5. Keterlambatan & Asuransi',
            description:
            'Keterlambatan pengembalian dikenakan biaya overtime per jam sesuai tarif harian unit. Kendaraan dilindungi asuransi komprehensif standar; biaya risiko sendiri (own risk) akibat kelalaian pengemudi ditanggung penyewa.',
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // 3. KEBIJAKAN PRIVASI
  // ==========================================================
  static void showKebijakanPrivasi(BuildContext context) {
    _showBaseSheet(
      context: context,
      icon: Icons.verified_user_outlined,
      title: 'Kebijakan Privasi',
      subtitle: 'Komitmen NOV Rent dalam melindungi data pribadi pengguna.',
      child: Column(
        children: [
          _infoCard(
            title: '1. Data yang Kami Kumpulkan',
            description:
            'NOV Rent mengumpulkan informasi profil akun (nama lengkap, alamat email, nomor WhatsApp), detail transaksi sewa, bukti pembayaran, serta titik koordinat alamat apabila Anda memilih layanan antar unit.',
          ),
          _infoCard(
            title: '2. Tujuan Penggunaan Data',
            description:
            'Data digunakan semata-mata untuk memproses pemesanan armada, memverifikasi pembayaran, mengirimkan notifikasi status pesanan secara real-time, dan koordinasi serah terima kendaraan.',
          ),
          _infoCard(
            title: '3. Keamanan & Penyimpanan Data',
            description:
            'Seluruh data akun, riwayat pesanan, dan dokumen transaksi disimpan secara aman menggunakan infrastruktur cloud terenkripsi serta tidak diperjualbelikan kepada pihak ketiga.',
          ),
          _infoCard(
            title: '4. Hak & Kendali Pengguna',
            description:
            'Anda dapat memperbarui data profil kapan saja melalui halaman Akun atau menghubungi layanan pelanggan 24/7 untuk mengajukan penghapusan data akun.',
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // HELPER UI BOTTOM SHEET & CARD
  // ==========================================================
  static void _showBaseSheet({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.85,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 48,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD1D7E3),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 12, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: _softBlue,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(icon, color: _primaryBlue, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: _darkText,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitle,
                              style: const TextStyle(
                                fontSize: 12,
                                color: _mutedText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: const Icon(Icons.close_rounded, color: _mutedText),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: Color(0xFFEDF0F7)),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                    child: child,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static Widget _infoCard({
    required String title,
    required String description,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE6ECF5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: _darkText,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            description,
            style: const TextStyle(
              fontSize: 12.5,
              color: Color(0xFF525C70),
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}