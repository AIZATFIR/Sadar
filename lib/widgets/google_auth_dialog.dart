import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import '../services/firebase_account_service.dart';
import '../services/shared_focus_goal_sync_service.dart';

Future<void> showGoogleAuthDialog(BuildContext context, WidgetRef ref) async {
  SystemSound.play(SystemSoundType.click);
  HapticFeedback.mediumImpact();

  return showDialog<void>(
    context: context,
    builder: (ctx) => const _GoogleAuthModal(),
  );
}

class _GoogleAuthModal extends ConsumerStatefulWidget {
  const _GoogleAuthModal();

  @override
  ConsumerState<_GoogleAuthModal> createState() => _GoogleAuthModalState();
}

class _GoogleAuthModalState extends ConsumerState<_GoogleAuthModal> {
  bool _isLoading = false;
  bool _goalShareLoading = false;
  bool _goalShareEnabled = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadGoalShareConsent();
  }

  Future<void> _loadGoalShareConsent() async {
    final user = ref.read(firebaseAccountServiceProvider).currentUser;
    if (user == null || user.isAnonymous) return;
    final enabled = await ref
        .read(sharedFocusGoalSyncServiceProvider)
        .hasConsent(user.uid);
    if (mounted) setState(() => _goalShareEnabled = enabled);
  }

  Future<void> _handleGoalShare() async {
    final user = ref.read(firebaseAccountServiceProvider).currentUser;
    if (user == null || user.isAnonymous) return;
    final sync = ref.read(sharedFocusGoalSyncServiceProvider);

    if (!_goalShareEnabled) {
      final allowed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppPalette.card,
          title: const Text('Izinkan tujuan dari Fitrah?'),
          content: const Text(
            'Sadar akan membaca tujuan yang kamu sematkan di Fitrah '
            '(judul, alasan, dan tanggal target) agar tampil pada cue tujuan. '
            'Jadwal, aktivitas, dan sesi fokus tetap di perangkat ini. '
            'Pengambilan hanya berjalan saat kamu menekan tombol sinkronkan.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Izinkan'),
            ),
          ],
        ),
      );
      if (allowed != true) return;
      await sync.grantConsent(user.uid);
      if (mounted) setState(() => _goalShareEnabled = true);
    }

    setState(() {
      _goalShareLoading = true;
      _errorMessage = null;
    });
    try {
      final goal = await sync.pullPinnedGoal();
      if (!mounted) return;
      if (goal == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Belum ada tujuan yang disematkan di Fitrah.'),
          ),
        );
        return;
      }

      ref.invalidate(sharedFocusGoalProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Tujuan “${goal.title}” tampil di Sadar.')),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = error is StateError || error is FormatException
              ? error.toString().replaceFirst('Bad state: ', '')
              : 'Tujuan belum bisa diambil. Periksa koneksi lalu coba lagi.';
        });
      }
    } finally {
      if (mounted) setState(() => _goalShareLoading = false);
    }
  }

  Future<void> _revokeGoalShare() async {
    final user = ref.read(firebaseAccountServiceProvider).currentUser;
    if (user == null || user.isAnonymous) return;
    await ref.read(sharedFocusGoalSyncServiceProvider).revokeConsent(user.uid);
    if (mounted) setState(() => _goalShareEnabled = false);
  }

  Future<void> _handleGoogleSignIn() async {
    SystemSound.play(SystemSoundType.click);
    HapticFeedback.mediumImpact();
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final accountService = ref.read(firebaseAccountServiceProvider);
      final cred = await accountService.signInWithGoogle();
      final user = cred?.user ?? accountService.currentUser;

      if (user != null) {
        final email = user.email ?? '';
        await _loadGoalShareConsent();

        if (mounted) {
          setState(() => _isLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: const Color(0xFF34A853),
              content: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, color: Colors.white),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Akun terhubung: $email. Kebiasaan dan refleksi tetap lokal.',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          );
        }
      } else {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    } catch (e) {
      debugPrint('Google Sign In error: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString().replaceAll('Exception:', '').trim();
        });
      }
    }
  }

  Future<void> _handleEmailSignIn() async {
    final credentials =
        await showDialog<({String email, String password, bool createAccount})>(
          context: context,
          builder: (_) => const EmailAuthCredentialsDialog(),
        );
    if (!mounted || credentials == null) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final account = ref.read(firebaseAccountServiceProvider);
      final credential = credentials.createAccount
          ? await account.registerWithEmail(
              credentials.email,
              credentials.password,
            )
          : await account.signInWithEmail(
              credentials.email,
              credentials.password,
            );
      final user = credential?.user ?? account.currentUser;
      if (user != null) await _loadGoalShareConsent();
    } catch (_) {
      if (mounted) {
        setState(
          () => _errorMessage =
              'Belum bisa masuk. Periksa email dan kata sandi, lalu coba lagi.',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleSignOut() async {
    SystemSound.play(SystemSoundType.click);
    HapticFeedback.lightImpact();
    setState(() => _isLoading = true);

    try {
      await ref.read(firebaseAccountServiceProvider).signOut();

      if (mounted) {
        setState(() => _isLoading = false);
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Akun Google berhasil terputus.')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user =
        ref.watch(authStateChangesProvider).valueOrNull ??
        ref.watch(firebaseAccountServiceProvider).currentUser;
    final signedIn = user != null && (user.email?.isNotEmpty ?? false);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Container(
          decoration: BoxDecoration(
            color: AppPalette.card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: AppPalette.accent.withValues(alpha: 0.4),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.5),
                blurRadius: 24,
                spreadRadius: 4,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Google Brand Multi-Color Top Accent Bar
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 5,
                        color: const Color(0xFF4285F4),
                      ),
                    ), // Blue
                    Expanded(
                      child: Container(
                        height: 5,
                        color: const Color(0xFFEA4335),
                      ),
                    ), // Red
                    Expanded(
                      child: Container(
                        height: 5,
                        color: const Color(0xFFFBBC05),
                      ),
                    ), // Yellow
                    Expanded(
                      child: Container(
                        height: 5,
                        color: const Color(0xFF34A853),
                      ),
                    ), // Green
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Google Brand Header
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: const Center(
                            child: Text(
                              'G',
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF4285F4),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Hubungkan akun',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppPalette.text,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Opsional · Google atau email',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppPalette.textDim,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.close_rounded,
                            color: AppPalette.textDim,
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    if (signedIn) ...[
                      // Signed In Status Card with Real Profile Info
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF34A853,
                          ).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: const Color(
                              0xFF34A853,
                            ).withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          children: [
                            if (user.photoURL != null &&
                                user.photoURL!.isNotEmpty)
                              CircleAvatar(
                                radius: 22,
                                backgroundImage: NetworkImage(user.photoURL!),
                              )
                            else
                              Container(
                                width: 44,
                                height: 44,
                                decoration: const BoxDecoration(
                                  color: Color(0xFF34A853),
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: Text(
                                    (user.displayName?.isNotEmpty == true)
                                        ? user.displayName![0].toUpperCase()
                                        : (user.email?.isNotEmpty == true
                                              ? user.email![0].toUpperCase()
                                              : 'U'),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                    ),
                                  ),
                                ),
                              ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.check_circle_rounded,
                                        color: Color(0xFF34A853),
                                        size: 14,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        user.displayName?.isNotEmpty == true
                                            ? user.displayName!
                                            : 'Akun terhubung',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w900,
                                          color: Color(0xFF34A853),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    user.email ?? '',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: AppPalette.text,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Kebiasaan dan refleksi tetap lokal. Tujuan dari Fitrah hanya dibaca setelah kamu mengizinkan.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppPalette.textDim,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _goalShareLoading || _isLoading
                              ? null
                              : _handleGoalShare,
                          icon: _goalShareLoading
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(
                                  _goalShareEnabled
                                      ? Icons.sync_rounded
                                      : Icons.download_rounded,
                                ),
                          label: Text(
                            _goalShareEnabled
                                ? 'Ambil tujuan terbaru dari Fitrah'
                                : 'Aktifkan dan ambil tujuan Fitrah',
                          ),
                        ),
                      ),
                      if (_goalShareEnabled) ...[
                        const SizedBox(height: 4),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _goalShareLoading
                                ? null
                                : _revokeGoalShare,
                            child: const Text('Matikan izin tujuan'),
                          ),
                        ),
                      ],
                      if (_errorMessage != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _errorMessage!,
                          style: const TextStyle(
                            color: AppPalette.danger,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppPalette.danger,
                              side: const BorderSide(color: AppPalette.danger),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                            onPressed: _isLoading ? null : _handleSignOut,
                            icon: const Icon(Icons.logout_rounded, size: 18),
                            label: const Text('Disconnect Account'),
                          ),
                          const Spacer(),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppPalette.accent,
                              foregroundColor: Colors.black,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 12,
                              ),
                            ),
                            onPressed: () => Navigator.pop(context),
                            child: const Text(
                              'Selesai',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      const Text(
                        'Masuk dengan akun untuk menyiapkan berbagi tujuan lintas app. Tidak ada data yang dibaca sebelum kamu mengaktifkannya.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppPalette.text,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // OAuth Scopes Authorization List
                      const Text(
                        'AKSES AKUN:',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppPalette.textDim,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const _ScopeItem(
                        title:
                            'Firebase Authentication untuk Google atau email',
                      ),
                      const _ScopeItem(
                        title: 'Kebiasaan dan refleksi tidak dikirim',
                      ),

                      if (_errorMessage != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppPalette.danger.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: AppPalette.danger.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(
                              color: AppPalette.danger,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),

                      // Official Google Sign-In Button
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF4285F4),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 2,
                        ),
                        onPressed: _isLoading ? null : _handleGoogleSignIn,
                        icon: _isLoading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: const Text(
                                  'G',
                                  style: TextStyle(
                                    color: Color(0xFF4285F4),
                                    fontWeight: FontWeight.w900,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                        label: Text(
                          _isLoading
                              ? 'Membuka Google OAuth...'
                              : 'Lanjutkan dengan Google',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: TextButton(
                          onPressed: _isLoading ? null : _handleEmailSignIn,
                          child: const Text('Masuk atau daftar dengan email'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScopeItem extends StatelessWidget {
  const _ScopeItem({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          const Icon(
            Icons.check_circle_outline_rounded,
            size: 15,
            color: Color(0xFF34A853),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 11,
                color: AppPalette.text,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class EmailAuthCredentialsDialog extends StatefulWidget {
  const EmailAuthCredentialsDialog({super.key});

  @override
  State<EmailAuthCredentialsDialog> createState() =>
      _EmailAuthCredentialsDialogState();
}

class _EmailAuthCredentialsDialogState
    extends State<EmailAuthCredentialsDialog> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _createAccount = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    final email = _email.text.trim();
    final password = _password.text;
    if (!email.contains('@') || password.isEmpty) {
      setState(() => _error = 'Masukkan email dan kata sandi.');
      return;
    }
    if (_createAccount && password.length < 6) {
      setState(() => _error = 'Kata sandi baru minimal 6 karakter.');
      return;
    }
    Navigator.pop(context, (
      email: email,
      password: password,
      createAccount: _createAccount,
    ));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: AppPalette.card,
    title: Text(_createAccount ? 'Buat akun' : 'Masuk ke akun'),
    content: SingleChildScrollView(
      child: AutofillGroup(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(labelText: 'Email'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: true,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(labelText: 'Kata sandi'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ],
            TextButton(
              onPressed: () => setState(() {
                _createAccount = !_createAccount;
                _error = null;
              }),
              child: Text(
                _createAccount ? 'Sudah punya akun? Masuk' : 'Buat akun baru',
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: _submit,
        child: Text(_createAccount ? 'Daftar' : 'Masuk'),
      ),
    ],
  );
}
