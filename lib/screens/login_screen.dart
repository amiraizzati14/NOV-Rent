import 'package:firebase_auth/firebase_auth.dart'
    hide AuthProvider;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';

import '../providers/auth_provider.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscureText = true;
  bool _isLoading = false;

  static const _blue = Color(0xFF2D7BFA);
  static const _dark = Color(0xFF151F32);
  static const _background = Color(0xFFEFF4FB);

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_isLoading) return;

    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();

    setState(() => _isLoading = true);

    try {
      final auth = context.read<AuthProvider>();

      await auth.login(
        _emailController.text.trim(),
        _passwordController.text,
      );

      if (!mounted) return;

      // Arahkan berdasarkan role pengguna
      if (auth.role == 'admin') {
        context.go('/admin');
      } else if (auth.role == 'customer') {
        context.go('/home');
      } else {
        await auth.logout();

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Role akun tidak dikenali.'),
          ),
        );
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      String message;

      switch (e.code) {
        case 'invalid-credential':
        case 'wrong-password':
        case 'user-not-found':
          message = 'Email atau kata sandi salah.';
          break;

        case 'invalid-email':
          message = 'Format email tidak valid.';
          break;

        case 'user-disabled':
          message = 'Akun ini telah dinonaktifkan.';
          break;

        case 'too-many-requests':
          message =
          'Terlalu banyak percobaan. Coba lagi nanti.';
          break;

        case 'network-request-failed':
          message = 'Periksa koneksi internet kamu.';
          break;

        default:
          message = e.message ?? 'Login gagal.';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Login gagal: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  bool _resetting = false;
  static const _muted = Color(0xFF64758F);
  static const _hint = Color(0xFF8EA1BD);
  static const _line = Color(0xFFDFE7F2);

  void _notice(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _resetPassword() async {
    if (_isLoading || _resetting) return;
    final email = _emailController.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      _notice('Masukkan email yang valid terlebih dahulu.');
      return;
    }
    setState(() => _resetting = true);
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (mounted) _notice('Jika email terdaftar, periksa kotak masuk untuk reset kata sandi.');
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      if (e.code == 'user-not-found') {
        _notice('Jika email terdaftar, periksa kotak masuk untuk reset kata sandi.');
      } else {
        _notice('Tautan reset belum dapat dikirim. Coba lagi nanti.');
      }
    } catch (_) {
      if (mounted) _notice('Tautan reset belum dapat dikirim. Coba lagi nanti.');
    } finally {
      if (mounted) setState(() => _resetting = false);
    }
  }

  OutlineInputBorder _border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: color),
  );

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
    Widget? suffixIcon,
  }) => InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: _hint, fontSize: 14),
    prefixIcon: Icon(icon, color: _hint, size: 19),
    prefixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 44),
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: const Color(0xFFF7F9FB),
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15),
    border: _border(_line),
    enabledBorder: _border(_line),
    focusedBorder: _border(_blue),
    errorBorder: _border(Colors.redAccent),
    focusedErrorBorder: _border(Colors.redAccent),
  );

  Widget _label(String label) => Padding(
    padding: const EdgeInsets.only(left: 2, bottom: 6),
    child: Text(label, style: const TextStyle(
      fontSize: 13, color: _dark, fontWeight: FontWeight.w500,
    )),
  );

  Widget _intro() => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text.rich(TextSpan(
        style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800,
            height: 1.13, letterSpacing: -1.1, color: _dark),
        children: [
          TextSpan(text: 'Perjalananmu,\n'),
          TextSpan(text: 'pilihanmu.', style: TextStyle(color: _blue)),
        ],
      )),
      SizedBox(height: 9),
      Text('Sewa mobil mudah & cepat.',
          style: TextStyle(fontSize: 14, color: _muted)),
    ],
  );

  Widget _loginCard() => Container(
    padding: const EdgeInsets.fromLTRB(20, 23, 20, 20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Masuk ke akunmu', style: TextStyle(color: _dark, fontSize: 21,
          fontWeight: FontWeight.w700, letterSpacing: -0.4)),
      const SizedBox(height: 6),
      const Text('Masukkan email dan kata sandi.',
          style: TextStyle(fontSize: 13, color: _muted)),
      const SizedBox(height: 17),
      _label('Email'),
      TextFormField(
        controller: _emailController,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.email],
        autocorrect: false,
        style: const TextStyle(color: _dark, fontSize: 14),
        decoration: _inputDecoration(hint: 'nama@email.com', icon: Icons.alternate_email_rounded),
        validator: (value) {
          final email = value?.trim() ?? '';
          if (email.isEmpty) return 'Email wajib diisi';
          if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) return 'Masukkan email yang valid';
          return null;
        },
      ),
      const SizedBox(height: 14),
      _label('Kata Sandi'),
      TextFormField(
        controller: _passwordController,
        obscureText: _obscureText,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.password],
        autocorrect: false,
        enableSuggestions: false,
        style: const TextStyle(color: _dark, fontSize: 14),
        decoration: _inputDecoration(hint: 'Masukkan kata sandi', icon: Icons.lock_outline_rounded,
          suffixIcon: IconButton(
            tooltip: _obscureText ? 'Tampilkan kata sandi' : 'Sembunyikan kata sandi',
            onPressed: () => setState(() => _obscureText = !_obscureText),
            icon: Icon(_obscureText ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                color: _hint, size: 18),
          ),
        ),
        validator: (value) => value == null || value.isEmpty ? 'Kata sandi wajib diisi' : null,
        onFieldSubmitted: (_) => _login(),
      ),
      const SizedBox(height: 8),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: (_isLoading || _resetting) ? null : _resetPassword,
          style: TextButton.styleFrom(foregroundColor: _blue),
          child: const Text('Lupa kata sandi?'),
        ),
      ),
      const SizedBox(height: 7),
      Container(
        width: double.infinity, height: 49,
        child: ElevatedButton(
          onPressed: _isLoading ? null : _login,
          style: ElevatedButton.styleFrom(backgroundColor: _blue, foregroundColor: Colors.white,
              elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
          child: _isLoading ? const SizedBox(width: 22, height: 22,
              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) :
          const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('Masuk ke Akun', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            SizedBox(width: 9), Icon(Icons.arrow_forward_rounded, size: 17),
          ]),
        ),
      ),
    ]),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _background,
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: AutofillGroup(
            child: Form(key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 56, 24, 26),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  _intro(), const SizedBox(height: 30),
                  _loginCard(), const SizedBox(height: 23),
                  Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text('Belum punya akun?', style: TextStyle(color: _muted, fontSize: 13)),
                        TextButton(onPressed: _isLoading ? null : () => context.push('/register'),
                            style: TextButton.styleFrom(foregroundColor: _blue,
                                padding: const EdgeInsets.symmetric(horizontal: 6)),
                            child: const Text('Daftar Sekarang', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                      ]),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
