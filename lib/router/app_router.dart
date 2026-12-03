import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

// AUTH & SPLASH
import '../screens/user/splash_screen.dart';
import '../screens/login_screen.dart';
import '../screens/register_screen.dart';

// USER
import '../screens/user/home_screen.dart';
import '../screens/user/favorite_screen.dart';
import '../screens/user/pesanan_screen.dart';
import '../screens/user/account_screen.dart';
import '../screens/user/detail_screen.dart';
import '../screens/user/ringkasan_pesanan_screen.dart';
import '../screens/user/konfirmasi_pembayaran_screen.dart';
import '../screens/user/notifikasi_screen.dart';
import '../screens/user/status_pembayaran_screen.dart';

// ADMIN
import '../screens/Admin/halaman_pesanan_screen.dart';
import '../screens/Admin/admin_dashboard_screen.dart';
import '../screens/Admin/armada_screen.dart';
import '../screens/Admin/admin_shell.dart';
import '../screens/Admin/manajemen_sopir_screen.dart';
import '../screens/Admin/admin_detail_pesanan_screen.dart';

// MAIN SHELL
import '../widget/main_shell.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

final GoRouter appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/splash',
  routes: [
    GoRoute(
      path: '/splash',
      builder: (context, state) => const SplashScreen(),
    ),
    GoRoute(
      path: '/login',
      builder: (context, state) => const LoginScreen(),
    ),
    GoRoute(
      path: '/register',
      builder: (context, state) => const RegisterScreen(),
    ),
    ShellRoute(
      builder: (context, state, child) => AdminShell(child: child),
      routes: [
        GoRoute(
          path: '/admin',
          builder: (context, state) => const AdminDashboardScreen(),
        ),
        GoRoute(
          path: '/admin/armada',
          builder: (context, state) => const ArmadaScreen(),
        ),
        GoRoute(
          path: '/admin/pesanan',
          builder: (context, state) => const HalamanPesanan(),
        ),
        GoRoute(
          path: '/admin/driver',
          builder: (context, state) => const ManajemenSopirScreen(),
        ),
      ],
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) => MainShell(child: navigationShell),
      branches: [
        StatefulShellBranch(routes: [
          GoRoute(path: '/home', builder: (context, state) => const HomeScreen()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/favorite', builder: (context, state) => const FavoriteScreen()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
            path: '/pesanan',
            builder: (context, state) => const PesananScreen(),
            routes: [
              GoRoute(
                path: 'status/:orderId',
                redirect: (context, state) => state.extra is Map<String, dynamic> ? null : '/pesanan',
                builder: (context, state) {
                  final data = state.extra as Map<String, dynamic>;
                  String value(String key, [String fallback = '-']) => data[key]?.toString() ?? fallback;
                  return StatusPembayaranScreen(
                    orderId: state.pathParameters['orderId']!,
                    bookingCode: value('bookingCode'),
                    carName: value('carName', 'Mobil'),
                    carCategory: value('carCategory', 'Mobil'),
                    carYear: value('carYear'),
                    transmission: value('transmission', 'Automatic'),
                    carImage: value('carImage', ''),
                    startDate: value('startDate'),
                    endDate: value('endDate'),
                    duration: value('duration'),
                    rentalType: value('rentalType'),
                    totalPayment: value('totalPayment'),
                    proofFileName: value('proofFileName', 'Bukti transfer'),
                    proofFileSize: value('proofFileSize', 'File terunggah'),
                    senderName: value('senderName', ''),
                    senderBank: value('senderBank'),
                    transferTime: value('transferTime'),
                    proofImageUrl: data['proofImageUrl']?.toString(),
                    onViewOrder: () => context.go('/pesanan'),
                  );
                },
              ),
            ],
          ),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/account', builder: (context, state) => const AccountScreen()),
        ]),
      ],
    ),
    GoRoute(
      path: '/detail/:id',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => DetailScreen(carId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/ringkasan-pesanan/:id',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => RingkasanPesananScreen(
        carId: state.pathParameters['id']!,
        withDriver: state.uri.queryParameters['withDriver'] == 'true',
      ),
    ),
    GoRoute(
      path: '/konfirmasi-pembayaran',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => KonfirmasiPembayaranScreen(
        data: state.extra as Map<String, dynamic>? ?? {},
      ),
    ),
    GoRoute(
      path: '/admin/pesanan/:orderId',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => AdminDetailPesananScreen(orderId: state.pathParameters['orderId']!),
    ),
    GoRoute(
      path: '/notifikasi',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const NotifikasiScreen(),
    ),
  ],
);
