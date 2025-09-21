import 'package:flutter/material.dart';
import 'package:solana/solana.dart';

/// Result of the send dialog. If user cancels, returns null from the dialog.
class SendSolInput {
  final String destination;
  final double amountSol;
  const SendSolInput({required this.destination, required this.amountSol});
}

/// Show a simple alert dialog to collect a destination address and SOL amount.
/// Returns `SendSolInput` on confirm or `null` if the user cancels.
Future<SendSolInput?> showSendSolDialog(BuildContext context) async {
  final addressCtrl = TextEditingController();
  final amountCtrl = TextEditingController();
  final formKey = GlobalKey<FormState>();

  bool validateAddress(String value) {
    try {
      // Will throw if invalid
      Ed25519HDPublicKey.fromBase58(value);
      return true;
    } catch (_) {
      return false;
    }
  }

  return showDialog<SendSolInput?>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: const Text('Send SOL'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: addressCtrl,
                decoration: const InputDecoration(
                  labelText: 'Destination address',
                  hintText: 'Base58 public key',
                ),
                autofillHints: const [AutofillHints.username],
                // validator: (v) {
                //   final value = v?.trim() ?? '';
                //   if (value.isEmpty) return 'Address is required';
                //   if (!validateAddress(value)) return 'Invalid Solana address';
                //   return null;
                // },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: amountCtrl,
                decoration: const InputDecoration(
                  labelText: 'Amount (SOL)',
                  hintText: 'e.g. 0.25',
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  signed: false,
                  decimal: true,
                ),
                validator: (v) {
                  final value = (v ?? '').trim();
                  if (value.isEmpty) return 'Amount is required';
                  final parsed = double.tryParse(value);
                  if (parsed == null) return 'Enter a valid number';
                  if (parsed <= 0) return 'Amount must be greater than 0';
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState?.validate() != true) return;
              final dest = addressCtrl.text.trim();
              final amt = double.parse(amountCtrl.text.trim());
              Navigator.of(
                context,
              ).pop(SendSolInput(destination: dest, amountSol: amt));
            },
            child: const Text('Send'),
          ),
        ],
      );
    },
  );
}
