import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/theme.dart';
import 'storage_reload_stub.dart'
    if (dart.library.html) 'storage_reload_web.dart'
    as reload;

class StorageUnavailableApp extends StatelessWidget {
  const StorageUnavailableApp({super.key, required this.reason});

  final String reason;

  @override
  Widget build(BuildContext context) {
    final alreadyOpen = reason.contains(
      'Database is already open in another tab.',
    );
    return MaterialApp(
      title: 'Sadar',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppPalette.bg,
        colorScheme: const ColorScheme.dark(
          primary: AppPalette.accent,
          surface: AppPalette.card,
        ),
        textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme),
      ),
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      alreadyOpen
                          ? 'Sadar sedang terbuka di tab lain'
                          : 'Penyimpanan lokal belum tersedia',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      alreadyOpen
                          ? 'Tutup tab Sadar lainnya, lalu muat ulang halaman ini.'
                          : 'Sadar tidak bisa membuka penyimpanan lokal dengan aman. '
                                'Buka situs di browser utama dan izinkan penyimpanan situs.',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: AppPalette.textDim,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: reload.reloadPage,
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
