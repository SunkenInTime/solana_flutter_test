class TransactionData {
  final String id;
  final String type;
  final double amount;
  final String address;
  final DateTime timestamp;
  final String status;

  TransactionData({
    required this.id,
    required this.type,
    required this.amount,
    required this.address,
    required this.timestamp,
    required this.status,
  });
}
