
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../services/car_service.dart';

class KatalogScreen extends StatefulWidget {
  const KatalogScreen({super.key});

  @override
  State<KatalogScreen> createState() => _KatalogScreenState();
}

class _KatalogScreenState extends State<KatalogScreen> {
  final CarService _carService = CarService();
  final TextEditingController _searchController =
  TextEditingController();

  String _searchQuery = '';

  static const Color blue = Color(0xFF075BC5);
  static const Color background = Color(0xFFF8F9FC);

  String _formatPrice(dynamic value) {
    final price = value is num
        ? value
        : num.tryParse(value?.toString() ?? '') ?? 0;

    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp',
      decimalDigits: 0,
    ).format(price);
  }

  String _getImage(Map<String, dynamic> data) {
    final imageUrl = data['imageUrl'];

    if (imageUrl is String && imageUrl.isNotEmpty) {
      return imageUrl;
    }

    final images = data['imageUrls'];

    if (images is List && images.isNotEmpty) {
      return images.first.toString();
    }

    return '';
  }

  Widget _buildCarImage(String url) {
    if (url.isEmpty) {
      return Container(
        color: const Color(0xFFF0F2F6),
        child: const Center(
          child: Icon(
            Icons.directions_car,
            size: 55,
            color: Colors.grey,
          ),
        ),
      );
    }

    return Image.network(
      url,
      width: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) {
        return Container(
          color: const Color(0xFFF0F2F6),
          child: const Center(
            child: Icon(
              Icons.directions_car,
              size: 55,
              color: Colors.grey,
            ),
          ),
        );
      },
    );
  }

  Widget _buildCarCard(
      QueryDocumentSnapshot<Map<String, dynamic>> car,
      ) {
    final data = car.data();

    final name = data['name']?.toString() ?? 'Nama Mobil';
    final year = data['year']?.toString() ?? '-';
    final price = _formatPrice(data['pricePerDay']);
    final image = _getImage(data);
    final transmission =
        data['transmission']?.toString() ?? '-';
    final capacity = data['capacity']?.toString() ?? '-';

    final bool? isAvailable =
    data['isAvailable'] is bool
        ? data['isAvailable'] as bool
        : null;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          context.push('/detail/${car.id}');
        },
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFFE9EBF0),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 1.55,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _buildCarImage(image),

                    Positioned(
                      top: 9,
                      left: 9,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          year,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),

                    if (isAvailable != true)
                      Positioned(
                        bottom: 8,
                        left: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(
                              alpha: 0.7,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            isAvailable == false
                                ? 'Tidak Tersedia'
                                : 'Status Belum Diatur',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data['category']?.toString() ??
                            'Mobil Pilihan',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.grey,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF202533),
                        ),
                      ),

                      const SizedBox(height: 8),

                      Row(
                        children: [
                          const Icon(
                            Icons.settings_outlined,
                            size: 13,
                            color: Colors.grey,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              transmission,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10,
                                color: Colors.grey,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 5),

                      Row(
                        children: [
                          const Icon(
                            Icons.people_outline,
                            size: 13,
                            color: Colors.grey,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$capacity Kursi',
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),

                      const Spacer(),

                      const Text(
                        'Harga sewa',
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.grey,
                        ),
                      ),

                      const SizedBox(height: 3),

                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: price,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: blue,
                                ),
                              ),
                              const TextSpan(
                                text: ' /hari',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmpty(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.directions_car_outlined,
              size: 65,
              color: Colors.grey,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,

      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Katalog Mobil',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: Color(0xFF202533),
          ),
        ),
      ),

      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                setState(() {
                  _searchQuery = value.toLowerCase().trim();
                });
              },
              decoration: InputDecoration(
                hintText: 'Cari nama atau kategori mobil...',
                prefixIcon: const Icon(
                  Icons.search,
                  color: blue,
                ),
                filled: true,
                fillColor: Colors.white,
                contentPadding:
                const EdgeInsets.symmetric(vertical: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: Color(0xFFE8EAF0),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: Color(0xFFE8EAF0),
                  ),
                ),
              ),
            ),
          ),

          Expanded(
            child: StreamBuilder<
                QuerySnapshot<Map<String, dynamic>>>(
              stream: _carService.watchCars(),

              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _buildEmpty(
                    'Gagal mengambil data mobil.\n${snapshot.error}',
                  );
                }

                if (snapshot.connectionState ==
                    ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: blue,
                    ),
                  );
                }

                final allCars = snapshot.data?.docs ?? [];

                final filteredCars = allCars.where((car) {
                  final data = car.data();

                  final name =
                  (data['name'] ?? '').toString().toLowerCase();

                  final category =
                  (data['category'] ?? '')
                      .toString()
                      .toLowerCase();

                  return name.contains(_searchQuery) ||
                      category.contains(_searchQuery);
                }).toList();

                filteredCars.sort((a, b) {
                  final priceA =
                  a.data()['pricePerDay'] is num
                      ? a.data()['pricePerDay'] as num
                      : num.tryParse(
                      a.data()['pricePerDay']
                          ?.toString() ??
                          '') ??
                      0;

                  final priceB =
                  b.data()['pricePerDay'] is num
                      ? b.data()['pricePerDay'] as num
                      : num.tryParse(
                      b.data()['pricePerDay']
                          ?.toString() ??
                          '') ??
                      0;

                  return priceA.compareTo(priceB);
                });

                if (allCars.isEmpty) {
                  return _buildEmpty(
                    'Belum ada mobil yang ditambahkan ke database.',
                  );
                }

                if (filteredCars.isEmpty) {
                  return _buildEmpty(
                    'Mobil yang kamu cari tidak ditemukan.',
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        16, 0, 16, 12,
                      ),
                      child: Text(
                        '${filteredCars.length} Mobil Ditemukan',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF687386),
                        ),
                      ),
                    ),

                    Expanded(
                      child: GridView.builder(
                        padding: const EdgeInsets.fromLTRB(
                          16, 0, 16, 20,
                        ),
                        gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          mainAxisExtent: 275,
                        ),
                        itemCount: filteredCars.length,
                        itemBuilder: (context, index) {
                          return _buildCarCard(
                            filteredCars[index],
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
