import 'package:flutter/material.dart';
import 'screens/wallet_home_page.dart';

void main() {
  runApp(const SolanaWalletApp());
}

class SolanaWalletApp extends StatelessWidget {
  const SolanaWalletApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Solana Wallet',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF9945FF), // Solana purple
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF9945FF),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const WalletHomePage(),
    );
  }
}
