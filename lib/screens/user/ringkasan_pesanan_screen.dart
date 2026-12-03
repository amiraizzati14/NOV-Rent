import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../providers/rental_provider.dart';
import '../../utils/app_constants.dart';
import '../../widgets/map_location_picker_sheet.dart';

class RingkasanPesananScreen extends StatefulWidget {
  final String carId;
  final bool withDriver;
  final DateTime? startDate;
  final DateTime? endDate;

  const RingkasanPesananScreen({
    super.key,
    required this.carId,
    this.withDriver = false,
    this.startDate,
    this.endDate,
  });

  @override
  State<RingkasanPesananScreen> createState() => _RingkasanPesananScreenState();
}

class _RingkasanPesananScreenState extends State<RingkasanPesananScreen> {
  static const Color primaryBlue = AppColors.primary;
  static const Color darkText = AppColors.textDark;
  static const Color mutedText = AppColors.textMuted;
  static const Color lightBg = AppColors.background;

  bool _deliverySelected = false;
  bool get _isDelivery => widget.withDriver || _deliverySelected;
  String _paymentMethod = 'BCA Virtual Account';
  String _paymentBank = 'BCA';

  // Data Lokasi Pengantaran (Jika _isDelivery == true)
  String? _deliveryAddress;
  String? _deliveryNotes;
  double? _deliveryLat;
  double? _deliveryLng;
  double? _deliveryDistance;

  late DateTime _start;
  late DateTime _end;
  int _rentalDays = 2;
  bool _isCheckingAvailability = false;

  final int _insuranceFee = 10000;
  final int _deliveryPricePerDay = 5000;
  final int _driverPricePerDay = 150000;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final rental = context.read<RentalProvider>();
    final homeStart = rental.homeStartDate;
    final homeEnd = rental.homeEndDate;

    // Explicit booking dates take priority. Home dates only supply
    // the initial schedule; the existing picker can edit it afterwards.
    if (widget.startDate != null && widget.endDate != null &&
        widget.endDate!.isAfter(widget.startDate!)) {
      _start = widget.startDate!;
      _end = widget.endDate!;
    } else if (homeStart != null && homeEnd != null &&
        homeEnd.isAfter(homeStart) &&
        !DateUtils.dateOnly(homeStart).isBefore(DateUtils.dateOnly(now))) {
      // Home selects calendar dates only. Use 09:00 for future dates.
      // If today has already passed 09:00, choose the next full hour so
      // the initial schedule is not invalid immediately after opening.
      _start = _defaultStartDateTime(homeStart, now);
      _end = DateTime(homeEnd.year, homeEnd.month, homeEnd.day, 9);

      // Keep the end strictly after the adjusted start.
      if (!_end.isAfter(_start)) {
        _end = _start.add(const Duration(days: 1));
      }
    } else {
      _start = widget.startDate ??
          DateTime(now.year, now.month, now.day + 1, 9);
      _end = widget.endDate ?? _start.add(const Duration(days: 2));
      if (!_end.isAfter(_start)) {
        _end = _start.add(const Duration(days: 2));
      }
    }

    _rentalDays = _calculateRentalDays(_start, _end);
  }

  DateTime _defaultStartDateTime(DateTime selectedDate, DateTime now) {
    var start = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      9,
    );

    // A date selected on Home has no time component. If the default 09:00
    // has already passed today, move to the next full local hour.
    if (!start.isAfter(now)) {
      start = DateTime(now.year, now.month, now.day, now.hour + 1);
    }

    return start;
  }

  String _formatCurrency(num value) => AppFormatters.rupiah(value);
  String _formatDateShort(DateTime date) => AppFormatters.dateShort(date);
  String _getInitials(String name) => AppFormatters.initials(name);

  int _calculateRentalDays(DateTime start, DateTime end) {
    return math.max(1, (end.difference(start).inMicroseconds /
        const Duration(days: 1).inMicroseconds).ceil());
  }

  String _formatTime(DateTime date) =>
      '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')} WIB';

  Future<void> _showSchedulePicker(int pricePerDay) async {
    var start = _start;
    var end = _end;
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final limit = DateTime(math.max(now.year + 2, math.max(start.year, end.year)), 12, 31);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (ctx, update) {
          Future<void> pick(bool isStart, bool dateOnly) async {
            final current = isStart ? start : end;
            DateTime? next;
            if (dateOnly) {
              final first = isStart ? today : DateUtils.dateOnly(start);
              final initial = DateUtils.dateOnly(current);
              final date = await showDatePicker(
                context: ctx,
                initialDate: initial.isBefore(first) ? first : initial,
                firstDate: first,
                lastDate: initial.isAfter(limit) ? initial : (first.isAfter(limit) ? first : limit),
              );
              if (date != null) {
                next = DateTime(date.year, date.month, date.day,
                    current.hour, current.minute);
              }
            } else {
              final time = await showTimePicker(
                context: ctx,
                initialTime: TimeOfDay.fromDateTime(current),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
                  child: child!,
                ),
              );
              if (time != null) {
                next = DateTime(current.year, current.month, current.day,
                    time.hour, time.minute);
              }
            }
            if (next == null || !ctx.mounted) return;
            final selected = next;
            update(() {
              if (isStart) {
                final duration = end.difference(start);
                start = selected;
                if (!end.isAfter(start)) {
                  end = start.add(duration > Duration.zero ? duration : const Duration(days: 1));
                }
              } else {
                end = selected;
              }
            });
          }

          Widget field(String label, DateTime value, bool isStart) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
              Row(children: [
                Expanded(child: OutlinedButton.icon(
                  onPressed: () => pick(isStart, true),
                  icon: const Icon(Icons.calendar_today_outlined, size: 16),
                  label: Text(_formatDateShort(value)),
                )),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () => pick(isStart, false),
                  icon: const Icon(Icons.access_time, size: 16),
                  label: Text(_formatTime(value)),
                ),
              ]),
            ],
          );
          final valid = start.isAfter(DateTime.now()) && end.isAfter(start);
          final days = _calculateRentalDays(start, end);
          final total = days * (pricePerDay +
              (_isDelivery ? _deliveryPricePerDay : 0) +
              (widget.withDriver ? _driverPricePerDay : 0)) + _insuranceFee;
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Ubah Jadwal Sewa', style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold, color: darkText)),
                  const SizedBox(height: 16),
                  field('Mulai Sewa', start, true),
                  const SizedBox(height: 12),
                  field('Selesai Sewa', end, false),
                  const Divider(),
                  if (!valid)
                    const Text('Pilih jadwal mulai yang belum lewat dan selesai setelah mulai.',
                        style: TextStyle(color: Colors.red))
                  else ...[
                    Text('Durasi sewa: $days hari'),
                    Text('Total pembayaran: ${_formatCurrency(total)}',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: primaryBlue)),
                  ],
                  const SizedBox(height: 16),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: primaryBlue,
                        foregroundColor: Colors.white),
                    onPressed: !valid ? null : () {
                      if (!mounted || !start.isAfter(DateTime.now()) || !end.isAfter(start)) return;
                      setState(() {
                        _start = start;
                        _end = end;
                        _rentalDays = days;
                      });
                      Navigator.pop(sheetContext);
                    },
                    child: const Text('Simpan Perubahan'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showPaymentPicker() {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final methods = [
          {'bank': 'BCA', 'name': 'BCA Virtual Account'},
          {'bank': 'BRI', 'name': 'BRI Virtual Account'},
          {'bank': 'Mandiri', 'name': 'Mandiri Virtual Account'},
        ];

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Pilih Metode Pembayaran',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                ...methods.map((m) {
                  final isSel = _paymentMethod == m['name'];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEBF2FF),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        m['bank']!,
                        style: const TextStyle(
                          color: primaryBlue,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    title: Text(
                      m['name']!,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    trailing: isSel
                        ? const Icon(Icons.check_circle, color: primaryBlue)
                        : const Icon(Icons.circle_outlined, color: Colors.grey),
                    onTap: () {
                      setState(() {
                        _paymentBank = m['bank']!;
                        _paymentMethod = m['name']!;
                      });
                      Navigator.pop(ctx);
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Rumus Haversine untuk kalkulasi jarak GPS dalam kilometer
  static double _calculateDistance(
      double lat1, double lon1, double lat2, double lon2) {
    const double p = 0.017453292519943295; // Math.PI / 180
    final a = 0.5 -
        math.cos((lat2 - lat1) * p) / 2 +
        math.cos(lat1 * p) *
            math.cos(lat2 * p) *
            (1 - math.cos((lon2 - lon1) * p)) /
            2;
    return 12742 * math.asin(math.sqrt(math.max(0.0, a)));
  }

  Future<void> _openMapLocationPicker({
    double poolLat = PoolConfig.lat,
    double poolLng = PoolConfig.lng,
    String poolAddress = PoolConfig.address,
  }) async {
    final result = await MapLocationPickerSheet.show(
      context,
      poolLat: poolLat,
      poolLng: poolLng,
      poolAddress: poolAddress,
      initialLat: _deliveryLat ?? poolLat,
      initialLng: _deliveryLng ?? poolLng,
      initialNotes: _deliveryNotes,
      maxDistanceKm: PoolConfig.maxDeliveryDistanceKm,
    );

    if (result != null) {
      setState(() {
        _deliveryAddress = result.address;
        _deliveryNotes = result.notes;
        _deliveryLat = result.latitude;
        _deliveryLng = result.longitude;
        _deliveryDistance = result.distanceKm;
      });
    }
  }

  String _reservationDateKey(DateTime value) {
    final date = DateUtils.dateOnly(value);
    return '${date.year.toString().padLeft(4, '0')}'
        '${date.month.toString().padLeft(2, '0')}'
        '${date.day.toString().padLeft(2, '0')}';
  }

  Set<String> _selectedReservationDateKeys() {
    final keys = <String>{};
    var day = DateUtils.dateOnly(_start);
    final lastDay = DateUtils.dateOnly(_end);
    while (!day.isAfter(lastDay)) {
      keys.add(_reservationDateKey(day));
      day = day.add(const Duration(days: 1));
    }
    return keys;
  }

  Future<bool> _checkScheduleAvailability() async {
    final snapshot = await FirebaseFirestore.instance
        .collection('carReservations')
        .where('carId', isEqualTo: widget.carId)
        .get(const GetOptions(source: Source.server));

    final selectedDates = _selectedReservationDateKeys();
    return !snapshot.docs.any((doc) {
      final reservation = doc.data();
      return reservation['isActive'] != false &&
          selectedDates.contains(reservation['dateKey']?.toString());
    });
  }

  Future<void> _handlePayment(
      Map<String, dynamic> car,
      Map<String, dynamic> user, {
        double poolLat = PoolConfig.lat,
        double poolLng = PoolConfig.lng,
        String poolAddress = PoolConfig.address,
      }) async {
    if (_isCheckingAvailability) return;

    if (!_start.isAfter(DateTime.now()) || !_end.isAfter(_start)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Jadwal sewa tidak valid. Silakan ubah jadwal.'),
      ));
      return;
    }
    // Validasi lokasi pengantaran bila user memilih "Diantar ke Alamat"
    if (_isDelivery) {
      if (_deliveryAddress == null ||
          _deliveryLat == null ||
          _deliveryLng == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
                'Silakan tentukan titik lokasi pengantaran di peta terlebih dahulu.'),
            backgroundColor: AppColors.danger,
            action: SnackBarAction(
              label: 'Pilih Titik',
              textColor: Colors.white,
              onPressed: () => _openMapLocationPicker(
                poolLat: poolLat,
                poolLng: poolLng,
                poolAddress: poolAddress,
              ),
            ),
          ),
        );
        return;
      }

      final double distanceCheck = _calculateDistance(
        poolLat,
        poolLng,
        _deliveryLat!,
        _deliveryLng!,
      );

      if (distanceCheck > PoolConfig.maxDeliveryDistanceKm) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Jarak pengantaran (${distanceCheck.toStringAsFixed(1)} km) melebihi batas maksimal 5 km dari pool.',
            ),
            backgroundColor: AppColors.danger,
            action: SnackBarAction(
              label: 'Ubah Lokasi',
              textColor: Colors.white,
              onPressed: () => _openMapLocationPicker(
                poolLat: poolLat,
                poolLng: poolLng,
                poolAddress: poolAddress,
              ),
            ),
          ),
        );
        return;
      }
    }

    // Pemeriksaan awal dari server. Pemeriksaan final tetap dilakukan
    // kembali secara atomik saat pesanan disimpan di halaman konfirmasi.
    setState(() => _isCheckingAvailability = true);
    try {
      final available = await _checkScheduleAvailability();
      if (!mounted) return;
      if (!available) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Mobil sudah dipesan pada jadwal tersebut. Silakan pilih tanggal lain.',
            ),
          ),
        );
        return;
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Jadwal belum dapat diverifikasi. Periksa koneksi lalu coba lagi.',
          ),
        ),
      );
      return;
    } finally {
      if (mounted) setState(() => _isCheckingAvailability = false);
    }

    final pricePerDay = (car['pricePerDay'] as num?)?.toInt() ?? 350000;
    final unitTotal = pricePerDay * _rentalDays;
    final deliveryFee = _isDelivery ? _deliveryPricePerDay * _rentalDays : 0;
    final driverFee = widget.withDriver ? _driverPricePerDay * _rentalDays : 0;
    final grandTotal = unitTotal + _insuranceFee + deliveryFee + driverFee;

    final bookingData = <String, dynamic>{
      'carId': widget.carId,
      'carName': car['name'] ?? 'Toyota Avanza 1.3 G',
      'year': car['year']?.toString() ?? '2023',
      'carImage': car['imageUrl'] ??
          (car['imageUrls'] is List && (car['imageUrls'] as List).isNotEmpty
              ? car['imageUrls'][0]
              : ''),
      'transmission': car['transmission']?.toString() ?? 'Matic (A/T)',
      'capacity': (car['capacity'] as num?)?.toInt() ?? 7,
      'fuelType': car['fuelType']?.toString() ?? 'Bensin',
      'pricePerDay': pricePerDay,
      'startDate': _start,
      'endDate': _end,
      'rentalDays': _rentalDays,
      'withDriver': widget.withDriver,
      'serviceType': widget.withDriver ? 'dengan_sopir' : 'lepas_kunci',
      'driverId': null,
      'isDelivery': _isDelivery,
      'deliveryAddress': _isDelivery ? _deliveryAddress : null,
      'deliveryNotes': _isDelivery ? _deliveryNotes : null,
      'deliveryLat': _isDelivery ? _deliveryLat : null,
      'deliveryLng': _isDelivery ? _deliveryLng : null,
      'deliveryDistance': _isDelivery ? _deliveryDistance : null,
      'deliveryFee': deliveryFee,
      'driverFee': driverFee,
      'insuranceFee': _insuranceFee,
      'grandTotal': grandTotal,
      'paymentBank': _paymentBank,
      'paymentMethod': _paymentMethod,
      'userName': user['name'] ?? 'Customer',
      'userPhone': user['phone'] ?? '-',
      'userEmail': user['email'] ?? FirebaseAuth.instance.currentUser?.email ?? '',
    };

    context.push('/konfirmasi-pembayaran', extra: bookingData);
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Ringkasan & Pembayaran')),
        body: const Center(child: Text('Silakan login terlebih dahulu.')),
      );
    }

    const double poolLat = PoolConfig.lat;
    const double poolLng = PoolConfig.lng;
    const String poolAddress = PoolConfig.address;

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('cars')
          .doc(widget.carId)
          .snapshots(),
      builder: (context, carSnapshot) {
        if (carSnapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: lightBg,
            body: Center(
                child: CircularProgressIndicator(color: primaryBlue)),
          );
        }

        if (!carSnapshot.hasData || !carSnapshot.data!.exists) {
          return Scaffold(
            appBar: AppBar(title: const Text('Ringkasan & Pembayaran')),
            body: const Center(child: Text('Data mobil tidak ditemukan.')),
          );
        }

        final car = carSnapshot.data!.data()!;

        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .doc(currentUser.uid)
              .snapshots(),
          builder: (context, userSnapshot) {
            final user = userSnapshot.data?.data() ?? {};

            final String carName = car['name']?.toString() ?? 'Mobil';
            final String year = car['year']?.toString() ?? '2023';
            final String transmission =
                car['transmission']?.toString() ?? 'Manual';
            final int capacity = (car['capacity'] as num?)?.toInt() ?? 7;
            final int pricePerDay =
                (car['pricePerDay'] as num?)?.toInt() ?? 350000;
            final String imageUrl = car['imageUrl']?.toString() ??
                (car['imageUrls'] is List &&
                    (car['imageUrls'] as List).isNotEmpty
                    ? (car['imageUrls'] as List).first.toString()
                    : '');

            final String userName = user['name']?.toString() ?? 'Pengguna';
            final String userPhone =
                user['phone']?.toString() ?? '+62 812-3456-7890';
            final String verificationStatus =
                (user['verificationStatus'] as String?)?.toLowerCase() ??
                    'unverified';

            // Hitung kalkulasi harga
            final int unitTotal = pricePerDay * _rentalDays;
            final int deliveryFee =
            _isDelivery ? _deliveryPricePerDay * _rentalDays : 0;
            final int driverFee =
            widget.withDriver ? _driverPricePerDay * _rentalDays : 0;
            final int grandTotal =
                unitTotal + _insuranceFee + deliveryFee + driverFee;

            return Scaffold(
              backgroundColor: lightBg,
              appBar: AppBar(
                backgroundColor: Colors.white,
                elevation: 0,
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new,
                      size: 20, color: darkText),
                  onPressed: () => Navigator.pop(context),
                ),
                title: const Text(
                  'Ringkasan & Pembayaran',
                  style: TextStyle(
                    color: darkText,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                centerTitle: false,
                actions: [
                  IconButton(
                    icon: const Icon(Icons.more_vert, color: darkText),
                    onPressed: () {},
                  ),
                ],
              ),
              body: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                children: [
                  // ===============================
                  // 1. CAR CARD
                  // ===============================
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE9ECF2)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            width: 85,
                            height: 60,
                            color: const Color(0xFFF2F4F7),
                            child: imageUrl.isNotEmpty
                                ? Image.network(
                              imageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                              const Icon(
                                Icons.directions_car,
                                color: Colors.grey,
                              ),
                            )
                                : const Icon(Icons.directions_car,
                                color: Colors.grey),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF2F6),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '$transmission • $capacity Kursi',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: Color(0xFF5A6474),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                '$carName ($year)',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: darkText,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: _formatCurrency(pricePerDay),
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: primaryBlue,
                                      ),
                                    ),
                                    const TextSpan(
                                      text: ' /hari',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: mutedText,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // ===============================
                  // 2. RINGKASAN JADWAL SEWA
                  // ===============================
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Ringkasan Jadwal Sewa', style: TextStyle(
                          fontSize: 14, fontWeight: FontWeight.bold, color: darkText)),
                      TextButton.icon(
                        onPressed: () => _showSchedulePicker(pricePerDay),
                        icon: const Icon(Icons.edit_outlined, size: 14, color: primaryBlue),
                        label: const Text('Ubah Jadwal', style: TextStyle(
                            fontSize: 12, color: primaryBlue, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border:
                            Border.all(color: const Color(0xFFE9ECF2)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Mulai Sewa',
                                  style: TextStyle(
                                      fontSize: 11, color: mutedText)),
                              const SizedBox(height: 4),
                              Text(_formatDateShort(_start),
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: darkText)),
                              const SizedBox(height: 2),
                              Text(_formatTime(_start),
                                  style: const TextStyle(
                                      fontSize: 11, color: mutedText)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border:
                            Border.all(color: const Color(0xFFE9ECF2)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Selesai Sewa',
                                  style: TextStyle(
                                      fontSize: 11, color: mutedText)),
                              const SizedBox(height: 4),
                              Text(_formatDateShort(_end),
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: darkText)),
                              const SizedBox(height: 2),
                              Text(_formatTime(_end),
                                  style: const TextStyle(
                                      fontSize: 11, color: mutedText)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 18),

                  // ===============================
                  // 3. DATA PENYEWA
                  // ===============================
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Data Penyewa',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: darkText,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF0FA),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.security,
                                size: 12, color: Color(0xFF5A6474)),
                            SizedBox(width: 4),
                            Text('Terlindungi',
                                style: TextStyle(
                                    fontSize: 10,
                                    color: Color(0xFF5A6474),
                                    fontWeight: FontWeight.w500)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE9ECF2)),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: const Color(0xFFDEE6F3),
                              child: Text(
                                _getInitials(userName),
                                style: const TextStyle(
                                    color: Color(0xFF2C3E55),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    userName,
                                    style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: darkText),
                                  ),
                                  const SizedBox(height: 3),
                                  Row(
                                    children: [
                                      const Icon(Icons.phone,
                                          size: 12, color: mutedText),
                                      const SizedBox(width: 4),
                                      Text(
                                        userPhone,
                                        style: const TextStyle(
                                            fontSize: 12, color: mutedText),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (!widget.withDriver || verificationStatus == 'verified')
                          _buildVerificationBadge(verificationStatus),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // ===============================
                  // 4. METODE SERAH TERIMA
                  // ===============================
                  const Text(
                    'Metode Serah Terima',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: darkText),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.withDriver
                        ? 'Tentukan alamat penjemputan Anda'
                        : 'Pilih cara menerima kendaraan',
                    style: const TextStyle(fontSize: 11, color: mutedText),
                  ),
                  const SizedBox(height: 10),

                  if (!widget.withDriver) ...[
                    // Pilihan 1: Ambil Sendiri
                    InkWell(
                      onTap: () => setState(() => _deliverySelected = false),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: !_isDelivery
                              ? const Color(0xFFF2F7FF)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: !_isDelivery
                                ? primaryBlue
                                : const Color(0xFFE9ECF2),
                            width: !_isDelivery ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.storefront_outlined,
                                color: primaryBlue, size: 22),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Ambil Sendiri di Rental',
                                      style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: darkText)),
                                  SizedBox(height: 2),
                                  Text('GRATIS',
                                      style: TextStyle(
                                          fontSize: 11,
                                          color: primaryBlue,
                                          fontWeight: FontWeight.w700)),
                                ],
                              ),
                            ),
                            Icon(
                              !_isDelivery
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_off,
                              color: !_isDelivery ? primaryBlue : Colors.grey,
                              size: 20,
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 8),

                  ],

                  // Pilihan 2: Diantar ke Alamat
                  InkWell(
                    onTap: () {
                      setState(() => _deliverySelected = true);
                      if (_deliveryAddress == null) {
                        _openMapLocationPicker(
                          poolLat: poolLat,
                          poolLng: poolLng,
                          poolAddress: poolAddress,
                        );
                      }
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: _isDelivery
                            ? const Color(0xFFF2F7FF)
                            : const Color(0xFFFAFAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _isDelivery
                              ? primaryBlue
                              : const Color(0xFFE9ECF2),
                          width: _isDelivery ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.local_shipping_outlined,
                              color:
                              _isDelivery ? primaryBlue : Colors.grey,
                              size: 22),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Diantar ke Alamat',
                                    style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: darkText)),
                                SizedBox(height: 2),
                                Text('+Rp5.000',
                                    style: TextStyle(
                                        fontSize: 11, color: mutedText)),
                              ],
                            ),
                          ),
                          Icon(
                            _isDelivery
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            color: _isDelivery ? primaryBlue : Colors.grey,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Info Box Pool (Ambil Sendiri)
                  if (!_isDelivery)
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
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEBF2FF),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(Icons.storefront,
                                    color: primaryBlue, size: 22),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                  CrossAxisAlignment.start,
                                  children: [
                                    const Text('Pool NOV Rent',
                                        style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                            color: darkText)),
                                    const SizedBox(height: 4),
                                    Text(
                                      poolAddress,
                                      style: const TextStyle(
                                          fontSize: 11,
                                          color: Color(0xFF4A5568),
                                          height: 1.4),
                                    ),
                                    const SizedBox(height: 6),
                                    const Row(
                                      children: [
                                        Icon(Icons.access_time,
                                            size: 13, color: primaryBlue),
                                        SizedBox(width: 4),
                                        Text(
                                            'Buka Setiap Hari: 07:00 - 22:00 WIB',
                                            style: TextStyle(
                                                fontSize: 11,
                                                color: Color(0xFF4A5568))),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    final mapsUrl =
                                        'https://www.google.com/maps/search/?api=1&query=$poolLat,$poolLng';
                                    Clipboard.setData(
                                        ClipboardData(text: mapsUrl));
                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(
                                      SnackBar(
                                        content: Text(
                                            'Link Google Maps ($poolLat, $poolLng) disalin!'),
                                        duration:
                                        const Duration(seconds: 2),
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.explore_outlined,
                                      size: 16),
                                  label: const Text('Buka di Google Maps',
                                      style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600)),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: darkText,
                                    side: const BorderSide(
                                        color: Color(0xFFE2E8F0)),
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                        BorderRadius.circular(10)),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 8),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    Clipboard.setData(ClipboardData(
                                      text: poolAddress,
                                    ));
                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                            'Alamat pool berhasil disalin!'),
                                        duration: Duration(seconds: 2),
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.copy, size: 16),
                                  label: const Text('Salin',
                                      style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600)),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: darkText,
                                    side: const BorderSide(
                                        color: Color(0xFFE2E8F0)),
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                        BorderRadius.circular(10)),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 8),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.discount_outlined,
                                  size: 16, color: primaryBlue),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Petugas pool kami akan menyambut Anda, melakukan cek fisik unit bersama, dan serah terima kunci serta dokumen STNK.',
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF4A5568),
                                      height: 1.4),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              const Icon(Icons.calendar_today_outlined,
                                  size: 15, color: primaryBlue),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment:
                                CrossAxisAlignment.start,
                                children: [
                                  const Text('Jadwal Pengambilan',
                                      style: TextStyle(
                                          fontSize: 10, color: mutedText)),
                                  Text(
                                    '${_formatDateShort(_start)} • ${_formatTime(_start)}',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: darkText),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    )
                  else
                    _buildDeliveryLocationCard(
                      poolLat,
                      poolLng,
                      poolAddress,
                    ),

                  const SizedBox(height: 18),

                  // ===============================
                  // 5. METODE PEMBAYARAN
                  // ===============================
                  const Text(
                    'Metode Pembayaran',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: darkText),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE9ECF2)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEBF2FF),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            _paymentBank,
                            style: const TextStyle(
                              color: primaryBlue,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _paymentMethod,
                                style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: darkText),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Konfirmasi otomatis Instan',
                                style: TextStyle(
                                    fontSize: 11, color: mutedText),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: _showPaymentPicker,
                          child: const Text('Ganti',
                              style: TextStyle(
                                  color: primaryBlue,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold)),
                        ),
                        const Icon(Icons.radio_button_checked,
                            color: primaryBlue, size: 18),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // ===============================
                  // 6. RINCIAN PEMBAYARAN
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
                        const Text(
                          'Rincian Pembayaran',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: darkText),
                        ),
                        const SizedBox(height: 12),
                        _priceRow(
                          'Sewa Unit ($_rentalDays hari × ${_formatCurrency(pricePerDay)})',
                          _formatCurrency(unitTotal),
                        ),
                        const SizedBox(height: 8),
                        _priceRow(
                          'Biaya Layanan & Asuransi',
                          _formatCurrency(_insuranceFee),
                        ),
                        const SizedBox(height: 8),
                        _priceRow(
                          'Biaya Antar ($_rentalDays hari × ${_formatCurrency(_deliveryPricePerDay)})',
                          _isDelivery
                              ? _formatCurrency(deliveryFee)
                              : 'Rp0',
                        ),
                        if (widget.withDriver) ...[
                          const SizedBox(height: 8),
                          _priceRow(
                            'Biaya Sopir ($_rentalDays hari × ${_formatCurrency(_driverPricePerDay)})',
                            _formatCurrency(driverFee),
                          ),
                        ] else ...[
                          const SizedBox(height: 8),
                          _priceRow(
                            'Biaya Sopir ($_rentalDays hari × ${_formatCurrency(_driverPricePerDay)})',
                            'Rp0',
                          ),
                        ],
                        const SizedBox(height: 12),
                        const Divider(height: 1, color: Color(0xFFE9ECF2)),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Total Tagihan Saat Ini',
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: darkText),
                            ),
                            Text(
                              _formatCurrency(grandTotal),
                              style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: primaryBlue),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAF2FF),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.info_outline,
                                  size: 15, color: primaryBlue),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  !_isDelivery
                                      ? 'Ambil sendiri tidak dikenakan biaya antar.'
                                      : 'Mobil akan diantarkan tepat waktu ke lokasi Anda.',
                                  style: const TextStyle(
                                      fontSize: 11, color: primaryBlue),
                                ),
                              ),
                            ],
                          ),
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
                              const Text('Total Pembayaran',
                                  style: TextStyle(
                                      fontSize: 11, color: mutedText)),
                              Text(
                                _formatCurrency(grandTotal),
                                style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: darkText),
                              ),
                            ],
                          ),
                          Text(
                            !_isDelivery ? 'Ambil Sendiri' : 'Diantar',
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: primaryBlue),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          onPressed: () => _handlePayment(
                            car,
                            user,
                            poolLat: poolLat,
                            poolLng: poolLng,
                            poolAddress: poolAddress,
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryBlue,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Text('Bayar Sekarang',
                                  style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(width: 8),
                              Text(_formatCurrency(grandTotal),
                                  style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(width: 6),
                              const Icon(Icons.arrow_forward, size: 16),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildVerificationBadge(String verificationStatus) {
    final isVerified = verificationStatus == 'verified';
    final isPending = verificationStatus == 'pending';
    final isRejected = verificationStatus == 'rejected';

    final Color bg = isVerified
        ? const Color(0xFFF0F5FF)
        : isPending
        ? AppColors.warningLight
        : isRejected
        ? AppColors.dangerLight
        : const Color(0xFFF5F7FA);
    final Color border = isVerified
        ? const Color(0xFFD6E4FF)
        : isPending
        ? AppColors.warning.withValues(alpha: 0.25)
        : isRejected
        ? AppColors.danger.withValues(alpha: 0.25)
        : const Color(0xFFE2E8F0);
    final Color fg = isVerified
        ? primaryBlue
        : isPending
        ? AppColors.warning
        : isRejected
        ? AppColors.danger
        : const Color(0xFF4A5568);
    final IconData leadingIcon = isVerified
        ? Icons.verified_user_rounded
        : isPending
        ? Icons.hourglass_top_rounded
        : isRejected
        ? Icons.error_outline_rounded
        : Icons.badge_outlined;
    final IconData trailingIcon = isVerified
        ? Icons.check_circle
        : isPending
        ? Icons.schedule_rounded
        : Icons.arrow_forward_ios_rounded;
    final String label = isVerified
        ? 'KTP & SIM A Terverifikasi'
        : isPending
        ? 'Verifikasi KTP & SIM A Sedang Ditinjau'
        : isRejected
        ? 'Unggah Ulang KTP & SIM A di Pembayaran'
        : 'Verifikasi KTP & SIM A di Tahap Pembayaran';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Icon(leadingIcon, color: fg, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ),
          Icon(trailingIcon, color: fg, size: isVerified || isPending ? 18 : 13),
        ],
      ),
    );
  }

  Widget _priceRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: const TextStyle(fontSize: 12, color: Color(0xFF4A5568))),
        Text(value,
            style: const TextStyle(
                fontSize: 12, fontWeight: FontWeight.w600, color: darkText)),
      ],
    );
  }

  Widget _buildDeliveryLocationCard(
      double poolLat,
      double poolLng,
      String poolAddress,
      ) {
    if (_deliveryAddress == null) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE9ECF2)),
        ),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEBF2FF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.add_location_alt_outlined,
                      color: primaryBlue, size: 24),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Titik Lokasi Pengantaran',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: darkText,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Tentukan titik antar di peta. Kami melayani pengantaran maksimal 5 km dari Pool NOV Rent.',
                        style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFF4A5568),
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _openMapLocationPicker(
                  poolLat: poolLat,
                  poolLng: poolLng,
                  poolAddress: poolAddress,
                ),
                icon: const Icon(Icons.map_outlined, size: 18),
                label: const Text(
                  'Pilih Titik di Peta (Maks. 5 km)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final double actualDistance = (_deliveryLat != null && _deliveryLng != null)
        ? _calculateDistance(poolLat, poolLng, _deliveryLat!, _deliveryLng!)
        : (_deliveryDistance ?? 0.0);
    final bool isOutOfRange = actualDistance > 5.0;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isOutOfRange
              ? AppColors.danger.withOpacity(0.5)
              : const Color(0xFFE9ECF2),
          width: isOutOfRange ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isOutOfRange
                      ? AppColors.dangerLight
                      : const Color(0xFFEBF2FF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.location_on,
                  color: isOutOfRange ? AppColors.danger : primaryBlue,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Titik Pengantaran Dipilih',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: darkText,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isOutOfRange
                      ? AppColors.dangerLight
                      : AppColors.successLight,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isOutOfRange
                        ? AppColors.danger.withOpacity(0.2)
                        : AppColors.success.withOpacity(0.2),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isOutOfRange
                          ? Icons.warning_amber_rounded
                          : Icons.check_circle_outline,
                      size: 13,
                      color:
                      isOutOfRange ? AppColors.danger : AppColors.success,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _deliveryLat != null
                          ? '${actualDistance.toStringAsFixed(1)} km'
                          : '-',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color:
                        isOutOfRange ? AppColors.danger : AppColors.success,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            _deliveryAddress!,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: darkText,
              height: 1.3,
            ),
          ),
          if (_deliveryNotes != null && _deliveryNotes!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.edit_note, size: 16, color: mutedText),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Patokan: $_deliveryNotes',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF4A5568),
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          if (isOutOfRange) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.dangerLight,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.danger.withOpacity(0.2)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.error_outline,
                      size: 16, color: AppColors.danger),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Jarak pengantaran melebihi batas maksimal 5 km (${actualDistance.toStringAsFixed(1)} km). Anda tidak dapat memesan dengan titik ini. Silakan ubah titik atau pilih Ambil Sendiri di Rental.',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.danger,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _openMapLocationPicker(
                    poolLat: poolLat,
                    poolLng: poolLng,
                    poolAddress: poolAddress,
                  ),
                  icon: const Icon(Icons.edit_location_alt_outlined, size: 16),
                  label: const Text('Ubah Titik Peta',
                      style:
                      TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: primaryBlue,
                    side: const BorderSide(color: Color(0xFFD0E1FD)),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    final mapsUrl =
                        'https://www.google.com/maps/search/?api=1&query=$_deliveryLat,$_deliveryLng';
                    Clipboard.setData(ClipboardData(text: mapsUrl));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Link Google Maps lokasi antar disalin!'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                  icon: const Icon(Icons.explore_outlined, size: 16),
                  label: const Text('Buka di Maps',
                      style:
                      TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: darkText,
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.local_shipping_outlined, size: 16, color: primaryBlue),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Mobil akan diantarkan langsung ke titik ini oleh driver profesional kami sebelum waktu sewa dimulai.',
                  style: TextStyle(
                      fontSize: 11, color: Color(0xFF4A5568), height: 1.4),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.calendar_today_outlined,
                  size: 15, color: primaryBlue),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Jadwal Pengantaran',
                      style: TextStyle(fontSize: 10, color: mutedText)),
                  Text(
                    '${_formatDateShort(_start)} • ${_formatTime(_start)}',
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: darkText),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
