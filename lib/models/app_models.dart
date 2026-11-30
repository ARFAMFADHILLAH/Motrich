class Wallet {
  final String id;
  final String userId;
  final String name;
  final String type; // Cash, Bank, E-Wallet
  double balance;

  Wallet({required this.id, required this.userId, required this.name, required this.type, required this.balance});

  Map<String, dynamic> toJson() => {'id': id, 'user_id': userId, 'name': name, 'type': type, 'balance': balance};
  factory Wallet.fromJson(Map<String, dynamic> json) => Wallet(
        id: json['id'].toString(),
        userId: json['user_id']?.toString() ?? '',
        name: json['name'],
        type: json['type'],
        balance: (json['balance'] as num).toDouble(),
      );
}

class TransactionModel {
  final String id;
  final String userId;
  final String title;
  final double amount;
  final bool isIncome;
  final String category;
  final String walletId;
  final DateTime date;

  TransactionModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.amount,
    required this.isIncome,
    required this.category,
    required this.walletId,
    required this.date,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'title': title,
        'amount': amount,
        'is_income': isIncome,
        'category': category,
        'wallet_id': walletId,
        'date': date.toIso8601String(),
      };

  factory TransactionModel.fromJson(Map<String, dynamic> json) => TransactionModel(
        id: json['id'].toString(),
        userId: json['user_id']?.toString() ?? '',
        title: json['title'],
        amount: (json['amount'] as num).toDouble(),
        isIncome: json['is_income'] ?? json['isIncome'] ?? false,
        category: json['category'],
        walletId: (json['wallet_id'] ?? json['walletId'] ?? '').toString(),
        date: DateTime.parse(json['date']),
      );
}

class SavingGoal {
  final String id;
  final String userId;
  final String title;
  final double targetAmount;
  double currentAmount;

  SavingGoal({required this.id, required this.userId, required this.title, required this.targetAmount, required this.currentAmount});

  Map<String, dynamic> toJson() => {'id': id, 'user_id': userId, 'title': title, 'target_amount': targetAmount, 'current_amount': currentAmount};
  factory SavingGoal.fromJson(Map<String, dynamic> json) => SavingGoal(
        id: json['id'].toString(),
        userId: json['user_id']?.toString() ?? '',
        title: json['title'],
        targetAmount: (json['target_amount'] ?? json['targetAmount'] as num).toDouble(),
        currentAmount: (json['current_amount'] ?? json['currentAmount'] as num).toDouble(),
      );
}

class Bill {
  final String id;
  final String userId;
  final String title;
  final double amount;
  final DateTime dueDate;
  bool isPaid;

  Bill({required this.id, required this.userId, required this.title, required this.amount, required this.dueDate, required this.isPaid});

  Map<String, dynamic> toJson() => {'id': id, 'user_id': userId, 'title': title, 'amount': amount, 'due_date': dueDate.toIso8601String(), 'is_paid': isPaid};
  factory Bill.fromJson(Map<String, dynamic> json) => Bill(
        id: json['id'].toString(),
        userId: json['user_id']?.toString() ?? '',
        title: json['title'],
        amount: (json['amount'] as num).toDouble(),
        dueDate: DateTime.parse(json['due_date'] ?? json['dueDate']),
        isPaid: json['is_paid'] ?? json['isPaid'] ?? false,
      );
}

class Debt {
  final String id;
  final String userId;
  final String name;
  final double amount;
  final bool isPayable;
  bool isSettled;

  Debt({required this.id, required this.userId, required this.name, required this.amount, required this.isPayable, required this.isSettled});

  Map<String, dynamic> toJson() => {'id': id, 'user_id': userId, 'name': name, 'amount': amount, 'is_payable': isPayable, 'is_settled': isSettled};
  factory Debt.fromJson(Map<String, dynamic> json) => Debt(
        id: json['id'].toString(),
        userId: json['user_id']?.toString() ?? '',
        name: json['name'],
        amount: (json['amount'] as num).toDouble(),
        isPayable: json['is_payable'] ?? json['isPayable'] ?? true,
        isSettled: json['is_settled'] ?? json['isSettled'] ?? false,
      );
}
