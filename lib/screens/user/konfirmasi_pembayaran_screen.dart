import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';
import '../../services/cloudinary_service.dart';
import '../../utils/app_constants.dart';

class KonfirmasiPembayaranScreen extends StatefulWidget {
  final Map<String, dynamic> data;

  const KonfirmasiPembayaranScreen({
    super.key,
    required this.data,
  });

  @override
  State<KonfirmasiPembayaranScreen> createState() => _KonfirmasiPembayaranScreenState();
}

class _KonfirmasiPembayaranScreenState extends State<KonfirmasiPembayaranScreen> {
  static const Color primaryBlue = AppColors.primary;
  static const Color darkText = AppColors.textDark;
  static const Color mutedText = AppColors.textMuted;
  static const Color lightBg = AppColors.background;

  final ImagePicker _picker = ImagePicker();
  XFile? _proofFile;
  Uint8List? _proofBytes;

  late String _orderNumber;
  bool _isSubmitting = false;

  // Countdown Timer 24 Jam
  late int _remainingSeconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Generate nomor order unik, contoh: #NOV-20241118-8849
    final now = DateTime.now();
    final dateStr = '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final randomNum = 1000 + Random().nextInt(9000);
    _orderNumber = 'NOV-$dateStr-$randomNum';

    // 23 jam 59 menit 59 detik
    _remainingSeconds = 24 * 3600 - 1;
    _startTimer();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds > 0) {
        if (mounted) setState(() => _remainingSeconds--);
      } else {
        _timer?.cancel();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _formatTimer(int totalSeconds) {
    final hours = (totalSeconds ~/ 3600).toString().padLeft(2, '0');
    final minutes = ((totalSeconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  String _formatCurrency(num value) => AppFormatters.rupiah(value);
  String _formatDate(DateTime date) => AppFormatters.dateWithYear(date);

  Future<void> _pickProof() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Ambil foto dari Kamera'),
              onTap: () => Navigator.pop(sheet, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Pilih dari Galeri'),
              onTap: () => Navigator.pop(sheet, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );

    if (source == null || !mounted) return;

    try {
      final file = await _picker.pickImage(source: source);
      if (file == null) return;

      if (await file.length() > 5 * 1024 * 1024) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Ukuran foto maksimal 5 MB.')),
          );
        }
        return;
      }

      final bytes = await file.readAsBytes();
      if (!mounted) return;

      setState(() {
        _proofFile = file;
        _proofBytes = bytes;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memilih foto: $e')),
        );
      }
    }
  }

  Future<void> _submitPayment({
    required String bankName,
    required String accountNumber,
    required String accountHolder,
  }) async {
    if (_isSubmitting) return;
    if (_proofFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan pilih foto bukti pembayaran terlebih dahulu.')),
      );
      return;
    }

    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    setState(() => _isSubmitting = true);

    try {
      // 1. Upload bukti transfer ke Cloudinary
      final proofUrl = await CloudinaryService.uploadImage(
        file: _proofFile!,
        folder: 'payments/${currentUser.uid}',
      );

      final carId = widget.data['carId']?.toString() ?? '';
      final startDate = widget.data['startDate'] as DateTime;
      final endDate = widget.data['endDate'] as DateTime;
      final rentalDays = widget.data['rentalDays'] as int? ?? 1;
      final deliveryMethod = widget.data['isDelivery'] == true ? 'diantar' : 'ambil_sendiri';
      final deliveryAddress = widget.data['deliveryAddress']?.toString();
      final deliveryFee = widget.data['deliveryFee'] as int? ?? 0;
      final driverFee = widget.data['driverFee'] as int? ?? 0;
      final insuranceFee = widget.data['insuranceFee'] as int? ?? 10000;
      final grandTotal = widget.data['grandTotal'] as int? ?? 700000;
      final withDriver = widget.data['withDriver'] == true;
      final unitPrice = (widget.data['pricePerDay'] as num?)?.toInt();
      if (carId.isEmpty || unitPrice == null || unitPrice <= 0 ||
          !endDate.isAfter(startDate) || rentalDays <= 0) {
        throw StateError('Data kendaraan atau jadwal sewa tidak valid.');
      }
      final db = FirebaseFirestore.instance;
      final orderRef = db.collection('orders').doc();
      final paymentRef = db.collection('payments').doc();
      // Cari kandidat sopir sebelum transaksi.
      final availableDrivers = withDriver
          ? await db.collection('drivers')
          .where('status', isEqualTo: 'available').get()
          : null;

      await db.runTransaction((transaction) async {
        String? driverId;
        Map<String, dynamic>? driverSnapshot;

        if (withDriver) {
          for (final candidate in availableDrivers!.docs) {
            final driverDoc = await transaction.get(candidate.reference);
            final driverData = driverDoc.data();
            if (driverData == null || driverData['status'] != 'available') {
              continue;
            }
            driverId = driverDoc.id;
            driverSnapshot = {
              'name': driverData['name'] ?? '',
              'phone': driverData['phone'] ?? '',
              'photoUrl': driverData['photo'] ?? '',
            };
            transaction.update(candidate.reference, {
              'status': 'reserved',
              'updatedAt': FieldValue.serverTimestamp(),
            });
            break;
          }
          if (driverId == null) {
            throw StateError('Tidak ada sopir yang tersedia saat ini.');
          }
        }

        transaction.set(orderRef, {
          'carId': carId,
          'userId': currentUser.uid,
          'userName': widget.data['userName']?.toString() ?? '',
          'userPhone': widget.data['userPhone']?.toString() ?? '',
          'userEmail': widget.data['userEmail']?.toString() ?? currentUser.email ?? '',
          'carName': widget.data['carName']?.toString() ?? '',
          'carImage': widget.data['carImage']?.toString() ?? '',
          'serviceType': withDriver ? 'dengan_sopir' : 'lepas_kunci',
          'driverId': driverId,
          'driverSnapshot': driverSnapshot,
          'orderNumber': _orderNumber,
          'deliveryAddress': deliveryMethod == 'diantar' ? deliveryAddress : null,
          'deliveryFee': deliveryFee,
          'deliveryMethod': deliveryMethod,
          'driverFee': withDriver ? driverFee : 0,
          'startDate': Timestamp.fromDate(startDate),
          'endDate': Timestamp.fromDate(endDate),
          'orderStatus': 'menunggu_verifikasi',
          'paymentStatus': 'menunggu_pembayaran',
          'paymentMethod': widget.data['paymentMethod']?.toString() ?? '',
          'paymentBank': widget.data['paymentBank']?.toString() ?? bankName,
          'rentalDays': rentalDays,
          'unitPricePerDay': unitPrice,
          'insuranceFee': insuranceFee,
          'grandTotal': grandTotal,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          // Pertahankan kompatibilitas pembaca lama.
          'created_at': FieldValue.serverTimestamp(),
          'updated_at': FieldValue.serverTimestamp(),
        });
        transaction.set(paymentRef, {
          'userId': currentUser.uid,
          'orderId': orderRef.id,
          'status': 'pending',
          'proofImageUrl': proofUrl,
          'created_at': FieldValue.serverTimestamp(),
          'updated_at': FieldValue.serverTimestamp(),
        });
        void addNotification(String event, String title, String message, String type) {
          transaction.set(db.collection('notifications').doc('${orderRef.id}_$event'), {
            'userId': currentUser.uid,
            'orderId': orderRef.id,
            'title': title,
            'message': message,
            'type': type,
            'isRead': false,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
        addNotification('created', 'Pesanan berhasil dibuat',
            'Pesanan $_orderNumber berhasil dibuat.', 'order_received');
        addNotification('proof', 'Bukti pembayaran diterima',
            'Bukti pembayaran pesanan $_orderNumber sedang diperiksa admin.', 'order');
        if (driverId != null) {
          addNotification('driver', 'Sopir telah ditentukan',
              'Sopir ${driverSnapshot?['name'] ?? ''} telah ditetapkan untuk pesanan $_orderNumber.', 'driver');
        }
      });

      if (!mounted) return;

      // 4. Tampilkan dialog sukses
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => PopScope(
          canPop: false,
          child: Dialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 76,
                        height: 76,
                        decoration: const BoxDecoration(
                          color: Color(0xFFE9F7EF),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.check_circle_rounded,
                            color: Color(0xFF239B56), size: 52),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Bukti Pembayaran Terkirim!',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800,
                          color: darkText, height: 1.25),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Bukti pembayaran berhasil dikirim. Pesananmu sedang menunggu verifikasi admin.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: mutedText, height: 1.55),
                    ),
                    const SizedBox(height: 22),
                    Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF5F7FA),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE8EDF4)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(children: [
                            Expanded(child: Text('Nomor Pesanan',
                                style: TextStyle(fontSize: 12, color: mutedText))),
                            Icon(Icons.receipt_long_outlined, color: primaryBlue, size: 20),
                          ]),
                          const SizedBox(height: 6),
                          Text('#$_orderNumber', style: const TextStyle(
                              color: primaryBlue, fontSize: 15, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 12),
                          const Divider(height: 1, color: Color(0xFFE1E5EB)),
                          const SizedBox(height: 12),
                          const Text('Status pesanan', style: TextStyle(fontSize: 12, color: mutedText)),
                          const SizedBox(height: 7),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF2DB),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.schedule_rounded, size: 15, color: Color(0xFF98610B)),
                                SizedBox(width: 6),
                                Flexible(child: Text('Menunggu Verifikasi', style: TextStyle(
                                    color: Color(0xFF98610B), fontSize: 11, fontWeight: FontWeight.w600))),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        if (!mounted) return;
                        context.go('/pesanan/status/${orderRef.id}', extra: <String, dynamic>{
                          'bookingCode': _orderNumber,
                          'carName': widget.data['carName']?.toString() ?? 'Mobil',
                          'carCategory': widget.data['carCategory']?.toString() ?? 'Mobil',
                          'carYear': widget.data['year']?.toString() ?? '-',
                          'transmission': widget.data['transmission']?.toString() ?? 'Automatic',
                          'carImage': widget.data['carImage']?.toString() ?? '',
                          'startDate': AppFormatters.dateWithYear(startDate),
                          'endDate': AppFormatters.dateWithYear(endDate),
                          'duration': '$rentalDays Hari',
                          'rentalType': withDriver ? 'Dengan Sopir' : 'Lepas Kunci',
                          'totalPayment': AppFormatters.rupiah(grandTotal),
                          'proofFileName': 'Bukti transfer',
                          'proofFileSize': 'File terunggah',
                          'senderName': widget.data['userName']?.toString() ?? '',
                          'senderBank': widget.data['paymentBank']?.toString() ?? bankName,
                          'transferTime': '-',
                          'proofImageUrl': proofUrl,
                        });
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        minimumSize: const Size(0, 50),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('Lihat Pesanan', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                          SizedBox(width: 8),
                          Icon(Icons.arrow_forward_rounded, size: 19),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text('Pantau status pesananmu di menu Pesanan.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11, color: mutedText)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengirim bukti pembayaran: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String carName = widget.data['carName']?.toString() ?? 'Toyota Avanza 1.3 G';
    final String year = widget.data['year']?.toString() ?? '2023';
    final String carImage = widget.data['carImage']?.toString() ?? '';
    final String transmission = widget.data['transmission']?.toString() ?? 'Matic (A/T)';
    final int capacity = widget.data['capacity'] as int? ?? 7;
    final String fuelType = widget.data['fuelType']?.toString() ?? 'Bensin';
    final DateTime startDate = widget.data['startDate'] as DateTime? ?? DateTime.now();
    final DateTime endDate = widget.data['endDate'] as DateTime? ?? DateTime.now().add(const Duration(days: 2));
    final int rentalDays = widget.data['rentalDays'] as int? ?? 2;
    final bool withDriver = widget.data['withDriver'] == true;
    final bool isDelivery = widget.data['isDelivery'] == true;
    final String? deliveryAddress = widget.data['deliveryAddress']?.toString();
    final double? deliveryDistance =
    (widget.data['deliveryDistance'] as num?)?.toDouble();
    final int grandTotal = widget.data['grandTotal'] as int? ?? 700000;
    final String paymentBank = widget.data['paymentBank']?.toString() ?? 'BCA';
    const String poolAddress = PoolConfig.address;

    // Cari rekening sesuai bank yang dipilih
    String targetBankName = 'Bank Central Asia';
    String targetAccountHolder = 'PT NOV RENT DYNAMIC INDONESIA';
    String targetAccountNumber = '8820 4910 2341';

    if (paymentBank.toUpperCase() == 'BRI') {
      targetBankName = 'Bank Rakyat Indonesia';
      targetAccountNumber = '0341 0100 2345 508';
    } else if (paymentBank.toUpperCase() == 'MANDIRI') {
      targetBankName = 'Bank Mandiri';
      targetAccountNumber = '1410 0293 8472 1';
    }

    return Scaffold(
      backgroundColor: lightBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: darkText),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Konfirmasi Pembayaran',
          style: TextStyle(
            color: darkText,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: false,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ===============================
          // LANGKAH TERAKHIR & TIMER
          // ===============================
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE9ECF2)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.circle, color: primaryBlue, size: 10),
                    SizedBox(width: 8),
                    Text(
                      'Langkah Terakhir',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF4A5568)),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFDECEE),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.access_time, color: Color(0xFFD92D20), size: 13),
                      const SizedBox(width: 4),
                      Text(
                        _formatTimer(_remainingSeconds),
                        style: const TextStyle(
                          color: Color(0xFFD92D20),
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // ===============================
          // CARD 1: RINGKASAN SEWA
          // ===============================
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE9ECF2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEBF2FF),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'Ringkasan Sewa',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: primaryBlue),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '#$_orderNumber',
                      style: const TextStyle(fontSize: 11, color: mutedText, fontWeight: FontWeight.w500),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F2F5),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        withDriver ? 'Dengan Sopir' : 'Lepas Kunci',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF4A5568)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: 80,
                        height: 60,
                        color: const Color(0xFFF2F4F7),
                        child: carImage.isNotEmpty
                            ? Image.network(
                          carImage,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Icon(Icons.directions_car, color: Colors.grey),
                        )
                            : const Icon(Icons.directions_car, color: Colors.grey),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            carName,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: darkText),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Tahun $year · Warna Standar',
                            style: const TextStyle(fontSize: 11, color: mutedText),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              _badgeChip(transmission),
                              _badgeChip('$capacity Kursi'),
                              _badgeChip(fuelType),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Divider(height: 1, color: Color(0xFFE9ECF2)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.calendar_today_outlined, size: 15, color: mutedText),
                    const SizedBox(width: 8),
                    const Text('Durasi Sewa', style: TextStyle(fontSize: 11, color: mutedText)),
                    const Spacer(),
                    Text(
                      '${_formatDate(startDate)} – ${_formatDate(endDate)} ($rentalDays Hari)',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: darkText),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      isDelivery
                          ? Icons.local_shipping_outlined
                          : Icons.storefront_outlined,
                      size: 15,
                      color: mutedText,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      isDelivery ? 'Lokasi Antar' : 'Metode Ambil',
                      style: const TextStyle(fontSize: 11, color: mutedText),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            isDelivery
                                ? (deliveryAddress != null &&
                                deliveryAddress.isNotEmpty
                                ? deliveryAddress
                                : 'Diantar ke Alamat')
                                : poolAddress,
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: darkText),
                            textAlign: TextAlign.end,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (isDelivery && deliveryDistance != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Jarak: ${deliveryDistance.toStringAsFixed(1)} km dari Pool',
                              style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: primaryBlue),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // ===============================
          // CARD 2: REKENING BANK TUJUAN
          // ===============================
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE9ECF2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEBF2FF),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        paymentBank,
                        style: const TextStyle(
                          color: primaryBlue,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                targetBankName,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: darkText),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(
                                  color: primaryBlue,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text('Resmi', style: TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            targetAccountHolder,
                            style: const TextStyle(fontSize: 11, color: mutedText),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Kotak Nomor Rekening
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F8FA),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('NOMOR REKENING TUJUAN', style: TextStyle(fontSize: 10, color: mutedText, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          Text(
                            targetAccountNumber,
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: darkText, letterSpacing: 1),
                          ),
                        ],
                      ),
                      TextButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: targetAccountNumber.replaceAll(' ', '')));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Nomor rekening berhasil disalin!'), duration: Duration(seconds: 2)),
                          );
                        },
                        icon: const Icon(Icons.copy, size: 14, color: primaryBlue),
                        label: const Text('Salin', style: TextStyle(color: primaryBlue, fontSize: 12, fontWeight: FontWeight.bold)),
                        style: TextButton.styleFrom(
                          backgroundColor: const Color(0xFFEBF2FF),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 10),

                // Kotak Total Tagihan
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F8FA),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('TOTAL TAGIHAN BERSIH', style: TextStyle(fontSize: 10, color: mutedText, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          Text(
                            _formatCurrency(grandTotal),
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: primaryBlue),
                          ),
                          const SizedBox(height: 2),
                          const Text('Termasuk pajak', style: TextStyle(fontSize: 10, color: mutedText)),
                        ],
                      ),
                      TextButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: grandTotal.toString()));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Nominal tagihan berhasil disalin!'), duration: Duration(seconds: 2)),
                          );
                        },
                        icon: const Icon(Icons.copy, size: 14, color: primaryBlue),
                        label: const Text('Salin', style: TextStyle(color: primaryBlue, fontSize: 12, fontWeight: FontWeight.bold)),
                        style: TextButton.styleFrom(
                          backgroundColor: const Color(0xFFEBF2FF),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // ===============================
          // CARD 3: BUKTI PEMBAYARAN
          // ===============================
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE9ECF2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Text('Bukti Pembayaran', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: darkText)),
                    SizedBox(width: 4),
                    Icon(Icons.circle, size: 6, color: Colors.red),
                  ],
                ),
                const SizedBox(height: 2),
                const Text('Format: JPG, PNG, atau PDF · Maks. 5 MB', style: TextStyle(fontSize: 11, color: mutedText)),
                const SizedBox(height: 12),

                // Area Upload / Preview
                InkWell(
                  onTap: _pickProof,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F6FB),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        if (_proofBytes != null) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.memory(
                              _proofBytes!,
                              height: 130,
                              fit: BoxFit.contain,
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Text('Foto dipilih. Ketuk untuk mengganti.', style: TextStyle(fontSize: 11, color: primaryBlue, fontWeight: FontWeight.w600)),
                        ] else ...[
                          Container(
                            width: 54,
                            height: 54,
                            decoration: const BoxDecoration(
                              color: Color(0xFFD6E4FF),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.cloud_upload_outlined, color: primaryBlue, size: 28),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Ketuk untuk unggah bukti transfer',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: darkText),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Pilih berkas struk ATM, tangkapan layar m-\nBanking, atau struk internet banking Anda',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 11, color: mutedText, height: 1.4),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDCE6F5),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.insert_photo_outlined, size: 14, color: Color(0xFF3A4B68)),
                                SizedBox(width: 6),
                                Text('Pilih Dokumen / Foto', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF3A4B68))),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // Kendala transfer? Hubungi CS
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.help_outline, size: 14, color: mutedText),
                        SizedBox(width: 6),
                        Text('Mengalami kendala transfer?', style: TextStyle(fontSize: 11, color: mutedText)),
                      ],
                    ),
                    TextButton(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Menghubungi Customer Service NOV Rent...')),
                        );
                      },
                      child: const Text('Hubungi CS 24/7', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: primaryBlue)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFEAECF0))),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('TOTAL PEMBAYARAN', style: TextStyle(fontSize: 10, color: mutedText, fontWeight: FontWeight.w600)),
                      Text(
                        _formatCurrency(grandTotal),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: primaryBlue),
                      ),
                    ],
                  ),
                  SizedBox(
                    height: 44,
                    child: ElevatedButton(
                      onPressed: _proofFile == null || _isSubmitting
                          ? null
                          : () => _submitPayment(
                        bankName: targetBankName,
                        accountNumber: targetAccountNumber,
                        accountHolder: targetAccountHolder,
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryBlue,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: const Color(0xFFE2E6EE),
                        disabledForegroundColor: const Color(0xFF8A94A6),
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      child: _isSubmitting
                          ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                          : const Row(
                        children: [
                          Text('Kirim Bukti Pembayaran', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                          SizedBox(width: 6),
                          Icon(Icons.arrow_forward, size: 15),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Row(
                children: [
                  Icon(Icons.lock_outline, size: 12, color: mutedText),
                  SizedBox(width: 4),
                  Text(
                    'Lengkapi bukti transfer dan nama pengirim untuk mengirim',
                    style: TextStyle(fontSize: 10, color: mutedText),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _badgeChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F2F5),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 10, color: Color(0xFF5A6474), fontWeight: FontWeight.w500),
      ),
    );
  }
}
