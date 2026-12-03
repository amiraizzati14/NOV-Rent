
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../providers/rental_provider.dart';
import '../../utils/app_constants.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const Color blue = AppColors.primaryBlue;
  static const Color dark = AppColors.textDark;

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  bool _isLoading = false;
  bool _hasSearched = false;

  DateTime? _startDate;
  DateTime? _endDate;

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _cars = [];

  @override
  void initState() {
    super.initState();

    final rental = context.read<RentalProvider>();
    _startDate = rental.homeStartDate;
    _endDate = rental.homeEndDate;
  }

  void _syncHomeDates() {
    context.read<RentalProvider>().setHomeRentalDates(
      startDate: _startDate,
      endDate: _endDate,
    );
  }

  // ==========================================
  // FORMAT HARGA & TANGGAL
  // ==========================================

  String _formatPrice(dynamic price) =>
      AppFormatters.rupiah(price);

  String _formatDate(DateTime? date) =>
      AppFormatters.dateWithYear(date);

  num _priceValue(dynamic value) {
    return value is num
        ? value
        : num.tryParse(value?.toString() ?? '') ?? 0;
  }

  // ==========================================
  // PILIH TANGGAL
  // ==========================================

  Future<void> _selectDate(bool isStart) async {
    final now = DateTime.now();

    final today = DateTime(
      now.year,
      now.month,
      now.day,
    );

    final firstDate = isStart
        ? today
        : (_startDate ?? today).add(
      const Duration(days: 1),
    );

    final initialDate =
    isStart ? (_startDate ?? today) : (_endDate ?? firstDate);

    final selected = await showDatePicker(
      context: context,
      initialDate:
      initialDate.isBefore(firstDate) ? firstDate : initialDate,
      firstDate: firstDate,
      lastDate: DateTime(now.year + 2),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: blue,
            ),
          ),
          child: child!,
        );
      },
    );

    if (selected == null || !mounted) return;

    setState(() {
      if (isStart) {
        _startDate = selected;

        if (_endDate != null &&
            !_endDate!.isAfter(selected)) {
          _endDate = null;
        }
      } else {
        _endDate = selected;
      }

      _hasSearched = false;
      _cars.clear();
    });

    _syncHomeDates();
  }

  // ==========================================
  // CARI MOBIL DARI FIRESTORE
  // ==========================================

  Future<void> _searchCars() async {
    if (_startDate == null || _endDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Silakan pilih tanggal mulai dan selesai.',
          ),
        ),
      );
      return;
    }

    if (!_endDate!.isAfter(_startDate!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tanggal selesai harus setelah tanggal mulai.',
          ),
        ),
      );
      return;
    }

    _syncHomeDates();

    setState(() {
      _isLoading = true;
      _hasSearched = false;
    });

    try {
      final snapshot = await _db
          .collection('cars')
          .where('isAvailable', isEqualTo: true)
          .get();

      if (!mounted) return;

      setState(() {
        _cars = snapshot.docs;
        _hasSearched = true;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengambil data mobil: $e'),
        ),
      );
    }
  }

  // ==========================================
  // GAMBAR MOBIL
  // ==========================================

  String _getImage(Map<String, dynamic> data) {
    if (data['imageUrl'] is String &&
        (data['imageUrl'] as String).isNotEmpty) {
      return data['imageUrl'];
    }

    final images = data['imageUrls'];

    if (images is List && images.isNotEmpty) {
      return images.first.toString();
    }

    return '';
  }

  Widget _carImage(
      String url, {
        double height = 150,
      }) {
    if (url.isEmpty) {
      return Container(
        height: height,
        width: double.infinity,
        color: const Color(0xFFF0F1F5),
        child: const Icon(
          Icons.directions_car,
          size: 50,
          color: Colors.grey,
        ),
      );
    }

    return Image.network(
      url,
      width: double.infinity,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) {
        return Container(
          height: height,
          color: const Color(0xFFF0F1F5),
          child: const Icon(
            Icons.directions_car,
            size: 50,
            color: Colors.grey,
          ),
        );
      },
    );
  }

  // ==========================================
  // KOTAK TANGGAL
  // ==========================================

  Widget _dateBox({
    required String title,
    required String date,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Material(
        color: const Color(0xFFF1F3F7),
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(13),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 14,
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  color: blue,
                  size: 19,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF687386),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        date,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: dark,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchCard() {
    return Column(
      children: [
        Row(
          children: [
            _dateBox(
              title: 'Mulai Sewa',
              date: _formatDate(_startDate),
              onTap: () => _selectDate(true),
            ),
            const SizedBox(width: 10),
            _dateBox(
              title: 'Selesai Sewa',
              date: _formatDate(_endDate),
              onTap: () => _selectDate(false),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _isLoading ? null : _searchCars,
            icon: _isLoading
                ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
                : const Icon(
              Icons.search_rounded,
              size: 22,
            ),
            label: Text(
              _isLoading
                  ? 'Mencari Mobil...'
                  : 'Cari Mobil Tersedia',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(0, 50),
              backgroundColor: blue,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // INFORMASI MOBIL
  // ==========================================

  Widget _infoItem(IconData icon, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 14,
          color: Colors.grey,
        ),
        const SizedBox(width: 5),
        Text(
          value,
          style: const TextStyle(
            fontSize: 10,
            color: Colors.grey,
          ),
        ),
      ],
    );
  }

  // ==========================================
  // BADGE
  // ==========================================

  Widget _badge(
      String label,
      Color background,
      Color foreground,
      ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 7,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          color: foreground,
        ),
      ),
    );
  }

  // ==========================================
  // CARD MOBIL
  // ==========================================

  Widget _carCard(
      QueryDocumentSnapshot<Map<String, dynamic>> car, {
        bool popular = false,
      }) {
    final data = car.data();

    final name = data['name']?.toString() ?? 'Mobil';
    final year = data['year']?.toString() ?? '-';
    final price = _formatPrice(data['pricePerDay']);
    final image = _getImage(data);

    final border = BorderRadius.circular(16);

    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: border,
        side: const BorderSide(
          color: Color(0xFFECECF1),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showCarDetail(car),
        child: popular
            ? Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                _carImage(image, height: 108),
                Positioned(
                  top: 10,
                  left: 10,
                  child: Row(
                    children: [
                      _badge(
                        year,
                        Colors.white,
                        const Color(0xFF747C8B),
                      ),
                      const SizedBox(width: 5),
                      _badge(
                        '🔥 Populer',
                        const Color(0xFFFFF3E8),
                        const Color(0xFFD76200),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (data['category'] ?? 'Mobil pilihan')
                        .toString()
                        .toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      letterSpacing: .7,
                      color: Color(0xFF747C8B),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: dark,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      _infoItem(
                        Icons.settings_outlined,
                        (data['transmission'] ?? '-').toString(),
                      ),
                      _infoItem(
                        Icons.people_outline,
                        '${data['capacity'] ?? '-'} Kursi',
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Mulai dari',
                    style: TextStyle(
                      fontSize: 10,
                      color: Color(0xFF747C8B),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: price,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: blue,
                                ),
                              ),
                              const TextSpan(
                                text: ' /hari',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF747C8B),
                                ),
                              ),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const CircleAvatar(
                        radius: 16,
                        backgroundColor: Color(0xFFEAF2FF),
                        child: Icon(
                          Icons.arrow_forward,
                          size: 19,
                          color: blue,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        )
            : Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: dark,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Tahun $year',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF747C8B),
                          ),
                        ),
                        const SizedBox(height: 7),
                        _infoItem(
                          Icons.settings_outlined,
                          (data['transmission'] ?? '-').toString(),
                        ),
                        const SizedBox(height: 5),
                        _infoItem(
                          Icons.people_outline,
                          '${data['capacity'] ?? '-'} Kursi',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 115,
                      child: _carImage(
                        image,
                        height: 80,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: price,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: dark,
                            ),
                          ),
                          const TextSpan(
                            text: ' /hari',
                            style: TextStyle(fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () => _showCarDetail(car),
                    style: FilledButton.styleFrom(
                      backgroundColor: blue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                      ),
                    ),
                    child: const Text(
                      'Pilih & Detail →',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // DETAIL MOBIL
  // ==========================================

  void _showCarDetail(
      QueryDocumentSnapshot<Map<String, dynamic>> car,
      ) {
    _syncHomeDates();
    context.push('/detail/${car.id}');
  }

  // ==========================================
  // HASIL KATALOG
  // ==========================================

  Widget _buildResults() {
    if (_cars.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(
          child: Text(
            'Belum ada mobil dengan status tersedia.',
          ),
        ),
      );
    }

    // Urutkan seluruh mobil berdasarkan harga.
    final sorted = [..._cars]
      ..sort(
            (a, b) => _priceValue(
          a.data()['pricePerDay'],
        ).compareTo(
          _priceValue(b.data()['pricePerDay']),
        ),
      );

    // Ambil mobil yang ditandai populer.
    final popularCars = _cars.where((car) {
      final isPop = car.data()['isPopular'];

      return isPop == true ||
          isPop?.toString().toLowerCase() == 'true';
    }).toList();

    // Jika mobil populer kurang dari 4,
    // lengkapi menggunakan mobil tersedia lainnya.
    final popular = [
      ...popularCars,
      ...sorted.where(
            (car) => !popularCars.any(
              (item) => item.id == car.id,
        ),
      ),
    ].take(4).toList();

    // Keseluruhan tetap menampilkan semua mobil.
    final catalog = sorted;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // =====================================
        // MOBIL POPULER - CAROUSEL
        // =====================================

        if (popular.isNotEmpty) ...[
          const Text(
            'Mobil Populer',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: dark,
            ),
          ),

          const SizedBox(height: 4),

          const Text(
            'Pilihan mobil untuk perjalananmu',
            style: TextStyle(
              fontSize: 11,
              color: Color(0xFF858B96),
            ),
          ),

          const SizedBox(height: 12),

          SizedBox(
            height: 264,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.only(right: 5),
              itemCount: popular.length,
              separatorBuilder: (_, __) =>
              const SizedBox(width: 13),
              itemBuilder: (context, index) {
                final car = popular[index];

                return SizedBox(
                  width: MediaQuery.of(context).size.width * 0.72,
                  child: _carCard(
                    car,
                    popular: true,
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 18),
        ],

        // =====================================
        // KESELURUHAN MOBIL
        // =====================================

        const Row(
          children: [
            Icon(
              Icons.circle,
              size: 7,
              color: blue,
            ),
            SizedBox(width: 7),
            Expanded(
              child: Text(
                'Keseluruhan',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              'Termurah ke termahal',
              style: TextStyle(
                fontSize: 10,
                color: blue,
              ),
            ),
            SizedBox(width: 3),
            Icon(
              Icons.sort,
              size: 15,
              color: blue,
            ),
          ],
        ),

        const SizedBox(height: 6),

        Text(
          '${catalog.length} mobil • '
              '${_formatDate(_startDate)} – ${_formatDate(_endDate)}',
          style: const TextStyle(
            fontSize: 10,
            color: Color(0xFF858B96),
          ),
        ),

        const SizedBox(height: 12),

        // Semua mobil tetap ditampilkan.
        for (final car in catalog) ...[
          _carCard(car),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  // ==========================================
  // HEADER NOTIFIKASI
  // ==========================================

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 15,
        vertical: 5,
      ),
      child: SizedBox(
        height: 43,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () {
                context.push('/notifikasi');
              },
              child: Container(
                decoration: const BoxDecoration(
                  color: Color(0x990B2545),
                  shape: BoxShape.circle,
                ),
                padding: const EdgeInsets.all(9),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(
                      Icons.notifications_none_rounded,
                      size: 24,
                      color: Colors.white,
                    ),

                    if (FirebaseAuth.instance.currentUser != null)
                      Positioned(
                        right: -5,
                        top: -5,
                        child: StreamBuilder<
                            QuerySnapshot<Map<String, dynamic>>>(
                          stream: _db
                              .collection('notifications')
                              .where(
                            'userId',
                            isEqualTo: FirebaseAuth
                                .instance.currentUser!.uid,
                          )
                              .snapshots(),
                          builder: (context, snapshot) {
                            if (snapshot.hasError ||
                                !snapshot.hasData) {
                              return const SizedBox.shrink();
                            }

                            final count =
                                snapshot.data!.docs.where((doc) {
                                  final data = doc.data();

                                  return data['isRead'] != true &&
                                      data['read'] != true;
                                }).length;

                            if (count == 0) {
                              return const SizedBox.shrink();
                            }

                            return Container(
                              padding:
                              const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.red,
                                borderRadius:
                                BorderRadius.circular(10),
                              ),
                              child: Text(
                                count > 99 ? '99+' : '$count',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // HERO BANNER
  // ==========================================

  Widget _buildHero() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final safeTop = MediaQuery.paddingOf(context).top;

        final bannerHeight =
            constraints.maxWidth * 1024 / 1536;

        final headerSpace = safeTop + 53;
        const overlap = 28.0;

        final spacerHeight = (
            bannerHeight - headerSpace - overlap
        ).clamp(0.0, double.infinity).toDouble();

        return Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: bannerHeight,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(28),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      'assets/banners/banner_1.jpg',
                      fit: BoxFit.contain,
                      alignment: Alignment.topCenter,
                      errorBuilder: (context, error, stackTrace) {
                        debugPrint('Banner: $error');

                        return const ColoredBox(
                          color: Color(0xFF103C70),
                          child: Center(
                            child: Text(
                              'Banner gagal dimuat',
                              style: TextStyle(
                                color: Colors.white,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),

            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: safeTop),

                _buildHeader(),

                SizedBox(height: spacerHeight),

                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x140B2545),
                          blurRadius: 22,
                          offset: Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Temukan mobil untuk perjalananmu.',
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                            color: dark,
                          ),
                        ),

                        const SizedBox(height: 8),

                        const Text(
                          'Bersih, terawat, dan siap mengantar petualangan Anda.',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: Color(0xFF687386),
                          ),
                        ),

                        const SizedBox(height: 16),

                        _buildSearchCard(),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  // ==========================================
  // MAIN BUILD
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF9FD),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _buildHero(),

            Padding(
              padding: const EdgeInsets.fromLTRB(
                15,
                20,
                15,
                25,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_isLoading)
                    const Padding(
                      padding: EdgeInsets.all(30),
                      child: Center(
                        child: Column(
                          children: [
                            CircularProgressIndicator(
                              color: blue,
                            ),
                            SizedBox(height: 12),
                            Text(
                              'Sedang mengambil data mobil...',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (_hasSearched)
                    _buildResults()
                  else
                    const Padding(
                      padding: EdgeInsets.symmetric(
                        vertical: 35,
                        horizontal: 15,
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.directions_car_outlined,
                            size: 43,
                            color: blue,
                          ),
                          SizedBox(height: 10),
                          Text(
                            'Cari Mobil untuk Perjalananmu',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(height: 5),
                          Text(
                            'Pilih tanggal sewa kemudian tekan Cari Mobil Tersedia untuk melihat katalog mobil.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey,
                              height: 1.5,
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
    );
  }
}
