import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../utils/app_constants.dart';

class FavoriteScreen extends StatefulWidget {
  const FavoriteScreen({super.key});

  @override
  State<FavoriteScreen> createState() => _FavoriteScreenState();
}

class _FavoriteScreenState extends State<FavoriteScreen> {

  static const _blue = AppColors.primaryBlue;
  static const _dark = AppColors.textDark;
  static const _muted = AppColors.textMuted;

  String _selectedCategory = 'Semua';

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: _emptyState(
          icon: LucideIcons.lockKeyhole,
          title: 'Masuk untuk melihat favorit',
          message: 'Simpan mobil yang kamu suka agar mudah ditemukan lagi.',
        ),
      );
    }

    final favoritesRef = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('favorites');

    return Scaffold(
      backgroundColor: AppColors.background,
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: favoritesRef.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _emptyState(
              icon: LucideIcons.cloudOff,
              title: 'Favorit belum bisa dimuat',
              message: 'Periksa koneksi internetmu lalu coba lagi.',
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: _blue));
          }

          final favorites = snapshot.data?.docs ?? [];
          if (favorites.isEmpty) {
            return _emptyState(
              icon: LucideIcons.heart,
              title: 'Belum ada favorit',
              message: 'Klik ikon hati pada mobil yang ingin kamu simpan.',
            );
          }

          final filteredFavorites = _selectedCategory == 'Semua'
              ? favorites
              : favorites.where((doc) {
                  return doc.data()['category']?.toString() ==
                      _selectedCategory;
                }).toList();

          return SafeArea(
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _buildHeader(favorites.length)),
                SliverToBoxAdapter(
                  child: _buildCategoryChips(favorites),
                ),
                if (filteredFavorites.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _filteredEmptyState(),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    sliver: SliverList.separated(
                      itemCount: filteredFavorites.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) =>
                          _favoriteCard(context, filteredFavorites[index]),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Mobil Favorit', style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.w800, color: _dark,
                )),
                SizedBox(height: 5),
                Text('Koleksi mobil yang kamu sukai', style: TextStyle(
                  fontSize: 12, color: _muted,
                )),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text('$count mobil', style: const TextStyle(
              color: _blue, fontSize: 10, fontWeight: FontWeight.w700,
            )),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryChips(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> favorites,
  ) {
    final categories = <String>{
      'Semua',
      ...favorites.map((doc) => doc.data()['category']?.toString() ?? ''),
    }.where((category) => category.isNotEmpty).toList();

    return SizedBox(
      height: 43,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 11),
        itemCount: categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, index) {
          final category = categories[index];
          final isSelected = category == _selectedCategory;
          return InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => setState(() => _selectedCategory = category),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFF142033) : Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF142033)
                      : const Color(0xFFE3E8F0),
                ),
              ),
              child: Text(
                category == 'Semua'
                    ? 'Semua (${favorites.length})'
                    : category,
                style: TextStyle(
                  color: isSelected ? Colors.white : const Color(0xFF3F4A5D),
                  fontSize: 10,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _filteredEmptyState() {
    return Center(
      child: Text(
        'Belum ada mobil kategori $_selectedCategory.',
        style: const TextStyle(color: _muted, fontSize: 13),
      ),
    );
  }

  Widget _favoriteCard(
    BuildContext context,
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    final imageUrl = data['imageUrl']?.toString() ?? '';
    final isAvailable = data['isAvailable'] == true;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/detail/${doc.id}'),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              _carImage(imageUrl),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 118,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(
                            data['name']?.toString() ?? 'Mobil',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _dark, fontSize: 14, fontWeight: FontWeight.w800,
                            ),
                          )),
                          _deleteButton(doc),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${data['brand'] ?? ''}  •  ${data['category'] ?? ''}',
                        style: const TextStyle(color: _muted, fontSize: 10),
                      ),
                      const SizedBox(height: 9),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                        decoration: BoxDecoration(
                          color: isAvailable ? const Color(0xFFE8FAF1) : const Color(0xFFFFF2E8),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(
                            isAvailable ? LucideIcons.circle : LucideIcons.info,
                            size: 7,
                            color: isAvailable ? AppColors.success : AppColors.warning,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isAvailable ? 'Tersedia' : 'Tidak tersedia',
                            style: TextStyle(
                              color: isAvailable ? AppColors.success : AppColors.warning,
                              fontSize: 9, fontWeight: FontWeight.w600,
                            ),
                          ),
                        ]),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          _spec(
                            LucideIcons.usersRound,
                            '${data['capacity'] ?? '-'} Kursi',
                          ),
                          const SizedBox(width: 8),
                          _spec(
                            LucideIcons.settings,
                            data['transmission']?.toString() ?? '-',
                          ),
                          const SizedBox(width: 8),
                          _spec(
                            LucideIcons.fuel,
                            data['fuelType']?.toString() ?? 'Bensin',
                          ),
                        ],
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

  Widget _carImage(String imageUrl) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: imageUrl.isEmpty
          ? _imagePlaceholder()
          : Image.network(
              imageUrl,
              width: 115,
              height: 118,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _imagePlaceholder(),
            ),
    );
  }

  Widget _imagePlaceholder() {
    return Container(
      width: 115,
      height: 118,
      color: AppColors.primarySoft,
      child: const Icon(LucideIcons.carFront, color: _blue, size: 34),
    );
  }

  Widget _spec(IconData icon, String text) {
    return Flexible(child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, color: const Color(0xFF98A2B3), size: 11),
      const SizedBox(width: 3),
      Flexible(child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: _muted, fontSize: 10),
      )),
    ]));
  }

  Widget _deleteButton(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    return InkWell(
      onTap: () => doc.reference.delete(),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 31,
        height: 31,
        decoration: const BoxDecoration(
          color: AppColors.dangerLight,
          shape: BoxShape.circle,
        ),
        child: const Icon(LucideIcons.heart, color: AppColors.danger, size: 16),
      ),
    );
  }

  Widget _emptyState({
    required IconData icon,
    required String title,
    required String message,
  }) {
    return Center(child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
          width: 94,
          height: 94,
          decoration: const BoxDecoration(color: AppColors.primaryLight, shape: BoxShape.circle),
          child: Icon(icon, color: _blue, size: 44),
        ),
        const SizedBox(height: 24),
        Text(title, textAlign: TextAlign.center, style: const TextStyle(
          color: _dark, fontSize: 20, fontWeight: FontWeight.w800,
        )),
        const SizedBox(height: 8),
        Text(message, textAlign: TextAlign.center, style: const TextStyle(
          color: _muted, fontSize: 13, height: 1.5,
        )),
      ]),
    ));
  }
}
