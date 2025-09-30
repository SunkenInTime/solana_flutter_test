import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:solana/dto.dart';
import 'package:solana/solana.dart';
import 'package:solana_test/send_dialog.dart';

class TransferInfo {
  final int lamports;
  final String source;
  final String destination;

  TransferInfo({
    required this.lamports,
    required this.source,
    required this.destination,
  });

  factory TransferInfo.fromJson(Map<String, dynamic> json) {
    final instructions =
        (json['transaction']['message']['instructions'] as List);
    final transfer = instructions.firstWhere((i) => i['parsed'] != null);
    final info = transfer['parsed']['info'];
    return TransferInfo(
      lamports: info['lamports'] as int,
      source: info['source'] as String,
      destination: info['destination'] as String,
    );
  }
}

class WalletHomePage extends StatefulWidget {
  const WalletHomePage({super.key});

  @override
  State<WalletHomePage> createState() => _WalletHomePageState();
}

class _WalletHomePageState extends State<WalletHomePage> {
  final String _walletAddress = '9Bpqyf4DrNuk4pkmYAeWEMLURN2cEDc1DpvCBXGZ8dS1';

  late final SolanaClient _client;
  late final StreamSubscription<Account> _accountSubscription;
  String _balance = '0';
  List<TransferInfo> _transactions = [];
  bool _isLoading = false;
  late final Stream<Account> _accountStream;
  @override
  void initState() {
    super.initState();

    _client = SolanaClient(
      rpcUrl: Uri.parse('http://127.0.0.1:8899'),
      websocketUrl: Uri.parse('ws://127.0.0.1:8900'),
    );

    _accountStream =
        _client
            .createSubscriptionClient()
            .accountSubscribe(_walletAddress)
            .asBroadcastStream();

    _accountSubscription = _accountStream.listen((account) {
      final newBalance = (account.lamports / lamportsPerSol).toStringAsFixed(3);
      if (!mounted) return;
      setState(() => _balance = newBalance);
    }, onError: (error) => log('Account stream error: $error'));
    _loadData();
  }

  @override
  void dispose() {
    _accountSubscription.cancel();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final balance = await _getBalance();
      final transactions = await _getTransactions();
      setState(() {
        log(balance.toString());
        _balance = balance;
        _transactions = transactions;
        _isLoading = false;
      });
    } catch (e) {
      log('Error loading data: $e');
      setState(() => _isLoading = false);
    }
  }

  Future<String> _getBalance() async {
    try {
      final result = await _client.rpcClient.getBalance(
        _walletAddress,
        commitment: Commitment.confirmed,
      );
      return (result.value / lamportsPerSol).toStringAsFixed(3);
    } catch (e) {
      if (e.toString().contains('429')) return 'Rate Limited';
      rethrow;
    }
  }

  Future<List<TransferInfo>> _getTransactions() async {
    try {
      // Normally you would fetch signatures first, then fetch each transaction:
      // but the Solana Dart SDK provides a convenient method to get recent transactions directly.
      final transactions = await _client.rpcClient.getTransactionsList(
        Ed25519HDPublicKey.fromBase58(_walletAddress),
        limit: 10,
        commitment: Commitment.confirmed,
      );

      return transactions
          .map((tx) => TransferInfo.fromJson(tx.toJson()))
          .toList();
    } catch (e) {
      if (e.toString().contains('429')) return [];
      rethrow;
    }
  }

  Future<void> _sendSol(SendSolInput input) async {
    try {
      final instruction = SystemInstruction.transfer(
        fundingAccount: Ed25519HDPublicKey.fromBase58(_walletAddress),
        recipientAccount: Ed25519HDPublicKey.fromBase58(input.destination),
        lamports: (input.amountSol * lamportsPerSol).toInt(),
      );

      final keypairPath = '/Users/dara/Dev/Projects/solana_test/keypair.json';
      final rawPrivateKey = jsonDecode(await File(keypairPath).readAsString());
      final privateKeyBytes = Uint8List.fromList(
        List<int>.from(rawPrivateKey).take(32).toList(),
      );

      final keyPair = await Ed25519HDKeyPair.fromPrivateKeyBytes(
        privateKey: privateKeyBytes,
      );

      final message = Message(instructions: [instruction]);
      final signature = await _client.sendAndConfirmTransaction(
        message: message,
        signers: [keyPair],
        commitment: Commitment.confirmed,
      );

      log('Transaction signature: $signature');
      await _loadData(); // Refresh data
    } catch (e) {
      log('Send error: $e');
      rethrow;
    }
  }

  Future<void> _airdrop() async {
    try {
      final signature = await _client.rpcClient.requestAirdrop(
        _walletAddress,
        5 * lamportsPerSol,
        commitment: Commitment.confirmed,
      );
      log('Airdrop signature: $signature');
      // await _loadData(); // Refresh data
    } catch (e) {
      log('Airdrop error: $e');
      rethrow;
    }
  }

  void _copyAddress() {
    Clipboard.setData(ClipboardData(text: _walletAddress));
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Address copied!')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Solana Wallet'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadData),
        ],
      ),
      body: Column(
        children: [
          // Balance Card
          Card(
            margin: const EdgeInsets.all(16),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Text('Balance', style: TextStyle(fontSize: 16)),
                  const SizedBox(height: 8),
                  Text(
                    '$_balance SOL',
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  InkWell(
                    onTap: _copyAddress,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color.fromARGB(255, 0, 0, 0),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${_walletAddress.substring(0, 8)}...${_walletAddress.substring(_walletAddress.length - 8)}',
                            style: const TextStyle(fontFamily: 'monospace'),
                          ),
                          const SizedBox(width: 8),
                          const Icon(Icons.copy, size: 16),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Action Buttons
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 7,
              children: [
                Flexible(
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      await _airdrop();

                      if (!mounted) return;
                      messenger.showSnackBar(
                        const SnackBar(content: Text('Airdrop successful!')),
                      );
                      await Future.delayed(const Duration(seconds: 2));

                      await _loadData();
                    },
                    icon: const Icon(Icons.downloading),
                    label: const Text('Airdrop'),
                  ),
                ),

                Flexible(
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);

                      final result = await showSendSolDialog(context);
                      if (result != null) {
                        await _sendSol(result);
                        if (!mounted) return;
                        messenger.showSnackBar(
                          const SnackBar(content: Text('Transaction sent!')),
                        );
                      }
                    },
                    icon: const Icon(Icons.send),
                    label: const Text('Send'),
                  ),
                ),

                Flexible(
                  child: ElevatedButton.icon(
                    onPressed: _copyAddress,
                    icon: const Icon(Icons.qr_code),
                    label: const Text('Receive'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      side: BorderSide(
                        color: Theme.of(context).colorScheme.secondary,
                      ),
                      foregroundColor: Theme.of(context).colorScheme.secondary,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Transactions
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Transactions',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ),

          Expanded(
            child:
                _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _transactions.isEmpty
                    ? const Center(child: Text('No transactions'))
                    : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _transactions.length,
                      itemBuilder: (context, index) {
                        final tx = _transactions[index];
                        final isSent = tx.source == _walletAddress;
                        final amount = (tx.lamports / lamportsPerSol)
                            .toStringAsFixed(3);
                        final otherAddress =
                            isSent ? tx.destination : tx.source;

                        return Card(
                          child: ListTile(
                            leading: Icon(
                              isSent
                                  ? Icons.arrow_upward
                                  : Icons.arrow_downward,
                              color: isSent ? Colors.red : Colors.green,
                            ),
                            title: Text(isSent ? 'Sent' : 'Received'),
                            subtitle: Text(
                              '${otherAddress.substring(0, 8)}...${otherAddress.substring(otherAddress.length - 8)}',
                              style: const TextStyle(fontFamily: 'monospace'),
                            ),
                            trailing: Text(
                              '${isSent ? '-' : '+'}$amount SOL',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: isSent ? Colors.red : Colors.green,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
          ),
        ],
      ),
    );
  }
}
