import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'dart:typed_data';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:solana/dto.dart';
import 'package:solana/solana.dart';
import 'package:solana_test/send_dialog.dart';

/// Represents a simple SOL transfer extracted from a TransactionDetails JSON.
class TransferInfo {
  final int lamports;
  final String source;
  final String destination;

  TransferInfo({
    required this.lamports,
    required this.source,
    required this.destination,
  });

  /// Parses the JSON from TransactionDetails.toJson() and extracts the first transfer instruction.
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

class _WalletHomePageState extends State<WalletHomePage>
    with TickerProviderStateMixin {
  // double _balance = 45.782; // Mock balance in SOL

  final String _walletAddress = '9Bpqyf4DrNuk4pkmYAeWEMLURN2cEDc1DpvCBXGZ8dS1';

  // AccountMeta account = AccountMeta(
  //   pubKey: Ed25519HDPublicKey.fromBase58(
  //     'D6EfsmMCb8Aehy1eKLyDRbhhWk4GiPYF9Tm135VGZDsF',
  //   ),
  //   isSigner: true,
  //   isWriteable: true,
  // );

  bool _isBalanceVisible = true;

  late TabController _tabController;

  // Reuse one client and memoize futures to avoid rate-limit
  late final SolanaClient _client;
  late Future<String> _balanceFuture;
  late Future<List<TransferInfo>> _txFuture;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);

    _client = SolanaClient(
      rpcUrl: Uri.parse('https://api.devnet.solana.com'),
      websocketUrl: Uri.parse('wss://api.devnet.solana.com/'),
    );

    _balanceFuture = getBalance();
    _txFuture = getTransactions();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _toggleBalanceVisibility() {
    setState(() {
      _isBalanceVisible = !_isBalanceVisible;
    });
  }

  void _copyAddress() {
    Clipboard.setData(ClipboardData(text: _walletAddress));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Wallet address copied to clipboard'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<String> getBalance([
    String? customAddress,
    bool isRounded = false,
  ]) async {
    try {
      final result = await _client.rpcClient.getBalance(
        customAddress ?? _walletAddress,
        commitment: Commitment.confirmed,
      );
      if (isRounded) {
        return (result.value / lamportsPerSol).toStringAsFixed(3);
      }
      return (Decimal.fromInt(result.value)).toString();
    } catch (e) {
      // If rate limited, return cached value or "Rate Limited"
      if (e.toString().contains('429')) {
        return 'Rate Limited';
      }
      rethrow;
    }
  }

  Future<List<TransferInfo>> getTransactions() async {
    try {
      final hits = await _client.rpcClient.getTransactionsList(
        Ed25519HDPublicKey.fromBase58(_walletAddress),
      );

      // log(hits.first.toJson().toString());
      final transfers =
          hits.map((tx) => TransferInfo.fromJson(tx.toJson())).toList();
      if (transfers.isNotEmpty) {
        log(
          'First transfer: lamports=${transfers.first.lamports}, from=${transfers.first.source}, to=${transfers.first.destination}',
        );
      }
      return transfers;
    } catch (e) {
      // If rate limited, return empty list instead of crashing
      if (e.toString().contains('429')) {
        log('Rate limited on getTransactions, returning empty list');
        return [];
      }
      rethrow;
    }
  }

  Future<void> sendSol(SendSolInput input) async {
    // final randomKeyPair = await Ed25519HDKeyPair.random();

    // reuse _client
    final instruction = SystemInstruction.transfer(
      fundingAccount: Ed25519HDPublicKey.fromBase58(_walletAddress),
      recipientAccount: Ed25519HDPublicKey.fromBase58(input.destination),
      lamports: (input.amountSol * lamportsPerSol).toInt(),
    );

    log((input.amountSol * lamportsPerSol).toInt().toString());

    // Get the current directory and build path to keypair
    // final currentDir = Directory.current.path;
    final keypairPath = '/Users/dara/Dev/Projects/solana_test/keypair.json';
    log('Looking for keypair at: $keypairPath');

    Ed25519HDKeyPair keyPair;
    // final rawPrivateKey = jsonDecode(await File(keypairPath).readAsString());
    // keyPair = await Ed25519HDKeyPair.fromPrivateKeyBytes(
    //   privateKey: Uint8List.fromList(List<int>.from(rawPrivateKey)),
    // );
    final rawPrivateKey = jsonDecode(await File(keypairPath).readAsString());

    // The JSON file contains a 64-byte array, we need only the first 32 bytes for the private key
    final privateKeyBytes = Uint8List.fromList(
      List<int>.from(rawPrivateKey).take(32).toList(),
    );

    keyPair = await Ed25519HDKeyPair.fromPrivateKeyBytes(
      privateKey: privateKeyBytes,
    );
    log('Loaded keypair from file');

    final message = Message(instructions: [instruction]);
    final signature = await _client.sendAndConfirmTransaction(
      message: message,
      signers: [keyPair],
      commitment: Commitment.confirmed,
    );
    //Sender balance
    final senderBalance = await getBalance();
    log('Sender balance: $senderBalance SOL');

    //receiver balance
    final receiverBalance = await getBalance(input.destination);
    log('Receiver balance: $receiverBalance SOL');
    log('Transaction signature: $signature');

    // Refresh cached data after a send
    _reloadData();
  }

  // Quick helper to refresh data on demand
  void _reloadData() {
    setState(() {
      _balanceFuture = getBalance();
      _txFuture = getTransactions();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Solana Wallet'),
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _reloadData),
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('QR Scanner not implemented')),
              );
            },
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              switch (value) {
                case 'settings':
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Settings not implemented')),
                  );
                  break;
                case 'backup':
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Backup not implemented')),
                  );
                  break;
              }
            },
            itemBuilder:
                (BuildContext context) => [
                  const PopupMenuItem(
                    value: 'settings',
                    child: Text('Settings'),
                  ),
                  const PopupMenuItem(
                    value: 'backup',
                    child: Text('Backup Wallet'),
                  ),
                ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Balance Card
          Container(
            width: double.infinity,
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Theme.of(context).colorScheme.primary,
                  Theme.of(context).colorScheme.secondary,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Theme.of(context).colorScheme.primary.withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total Balance',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        _isBalanceVisible
                            ? Icons.visibility
                            : Icons.visibility_off,
                        color: Theme.of(context).colorScheme.onPrimary,
                      ),
                      onPressed: _toggleBalanceVisibility,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                FutureBuilder(
                  future: getBalance(null, true), // was: getBalance()
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const CircularProgressIndicator(); // Show loading indicator while waiting
                    } else if (snapshot.hasError) {
                      return Text(
                        'Error: ${snapshot.error}',
                      ); // Show error message if there's an error
                    } else {
                      return Text(
                        _isBalanceVisible ? '${snapshot.data} SOL' : '•••••••',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onPrimary,
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                        ),
                      );
                    }
                  },
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.onPrimary.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.account_balance_wallet,
                        size: 16,
                        color: Theme.of(context).colorScheme.onPrimary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${_walletAddress.substring(0, 8)}...${_walletAddress.substring(_walletAddress.length - 8)}',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onPrimary,
                            fontSize: 12,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: _copyAddress,
                        child: Icon(
                          Icons.copy,
                          size: 16,
                          color: Theme.of(context).colorScheme.onPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Action Buttons
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      SendSolInput? result = await showSendSolDialog(context);
                      if (result != null && mounted) {
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Send ${result.amountSol} SOL to ${result.destination}...',
                            ),
                          ),
                        );

                        sendSol(result);

                        // TODO: hook up actual send logic here
                      }
                    },
                    icon: const Icon(Icons.send),
                    label: const Text('Send'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder:
                            (context) => AlertDialog(
                              title: const Text('Receive SOL'),
                              content: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'Share this address to receive SOL:',
                                  ),
                                  const SizedBox(height: 16),
                                  Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color:
                                          Theme.of(
                                            context,
                                          ).colorScheme.surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: SelectableText(
                                      _walletAddress,
                                      style: const TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.of(context).pop(),
                                  child: const Text('Close'),
                                ),
                                ElevatedButton(
                                  onPressed: () {
                                    _copyAddress();
                                    Navigator.of(context).pop();
                                  },
                                  child: const Text('Copy'),
                                ),
                              ],
                            ),
                      );
                    },
                    icon: const Icon(Icons.qr_code),
                    label: const Text('Receive'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Tabs
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: TabBar(
              controller: _tabController,
              tabs: const [Tab(text: 'TransactionDatas'), Tab(text: 'Tokens')],
            ),
          ),

          // Tab Content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                FutureBuilder<List<TransferInfo>>(
                  future: _txFuture, // was: getTransactions()
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    } else if (snapshot.hasError) {
                      return Center(child: Text('Error: ${snapshot.error}'));
                    } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                      return const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.receipt_long,
                              size: 64,
                              color: Colors.grey,
                            ),
                            SizedBox(height: 16),
                            Text('No transactions yet'),
                          ],
                        ),
                      );
                    }

                    final transfers = snapshot.data!;
                    return ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: transfers.length,
                      itemBuilder: (context, index) {
                        final transfer = transfers[index];
                        final isSent = transfer.source == _walletAddress;
                        final otherAddress =
                            isSent ? transfer.destination : transfer.source;
                        final solAmount = (transfer.lamports / lamportsPerSol);

                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor:
                                  isSent
                                      ? Colors.red.withOpacity(0.2)
                                      : Colors.green.withOpacity(0.2),
                              child: Icon(
                                isSent
                                    ? Icons.arrow_upward
                                    : Icons.arrow_downward,
                                color: isSent ? Colors.red : Colors.green,
                              ),
                            ),
                            title: Text(
                              isSent ? 'Sent SOL' : 'Received SOL',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${isSent ? 'To' : 'From'}: ${otherAddress.substring(0, 8)}...${otherAddress.substring(otherAddress.length - 8)}',
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 12,
                                  ),
                                ),
                                const Text(
                                  'Just now', // You can add timestamp later
                                  style: TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${isSent ? '-' : '+'}${solAmount.toStringAsFixed(3)} SOL',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: isSent ? Colors.red : Colors.green,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.green.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Text(
                                    'confirmed',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.green,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),

                // Tokens Tab
                const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.token, size: 64, color: Colors.grey),
                      SizedBox(height: 16),
                      Text('No tokens found'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
