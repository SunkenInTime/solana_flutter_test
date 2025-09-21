import 'package:flutter/material.dart';

class SendTransactionPage extends StatefulWidget {
  final double currentBalance;
  final Function(double amount, String address) onTransactionSent;

  const SendTransactionPage({
    super.key,
    required this.currentBalance,
    required this.onTransactionSent,
  });

  @override
  State<SendTransactionPage> createState() => _SendTransactionPageState();
}

class _SendTransactionPageState extends State<SendTransactionPage> {
  final _formKey = GlobalKey<FormState>();
  final _addressController = TextEditingController();
  final _amountController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _addressController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  void _sendTransaction() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    // Simulate network delay
    await Future.delayed(const Duration(seconds: 2));

    final amount = double.parse(_amountController.text);
    final address = _addressController.text;

    widget.onTransactionSent(amount, address);

    if (mounted) {
      setState(() {
        _isLoading = false;
      });

      Navigator.of(context).pop();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Transaction sent successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Send SOL'),
        backgroundColor: Theme.of(context).colorScheme.surface,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Available Balance',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${widget.currentBalance.toStringAsFixed(3)} SOL',
                        style: Theme.of(
                          context,
                        ).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              TextFormField(
                controller: _addressController,
                decoration: const InputDecoration(
                  labelText: 'Recipient Address',
                  hintText: 'Enter Solana wallet address',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.account_balance_wallet),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter a recipient address';
                  }
                  if (value.length < 32) {
                    return 'Invalid Solana address';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 16),

              TextFormField(
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Amount',
                  hintText: '0.00',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.monetization_on),
                  suffixText: 'SOL',
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter an amount';
                  }
                  final amount = double.tryParse(value);
                  if (amount == null || amount <= 0) {
                    return 'Please enter a valid amount';
                  }
                  if (amount > widget.currentBalance) {
                    return 'Insufficient balance';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 24),

              Row(
                children: [
                  TextButton(
                    onPressed:
                        () =>
                            _amountController.text = (widget.currentBalance *
                                    0.25)
                                .toStringAsFixed(3),
                    child: const Text('25%'),
                  ),
                  TextButton(
                    onPressed:
                        () =>
                            _amountController.text = (widget.currentBalance *
                                    0.5)
                                .toStringAsFixed(3),
                    child: const Text('50%'),
                  ),
                  TextButton(
                    onPressed:
                        () =>
                            _amountController.text = (widget.currentBalance *
                                    0.75)
                                .toStringAsFixed(3),
                    child: const Text('75%'),
                  ),
                  TextButton(
                    onPressed:
                        () =>
                            _amountController.text = widget.currentBalance
                                .toStringAsFixed(3),
                    child: const Text('MAX'),
                  ),
                ],
              ),

              const Spacer(),

              ElevatedButton(
                onPressed: _isLoading ? null : _sendTransaction,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child:
                    _isLoading
                        ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                        : const Text('Send Transaction'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
