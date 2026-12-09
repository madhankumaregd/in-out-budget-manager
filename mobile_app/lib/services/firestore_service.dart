import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/constants/app_constants.dart';
import '../models/account_model.dart';
import '../models/transaction_model.dart';
import '../models/user_profile_model.dart';
import 'rate_limiter_service.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ─── USER PROFILE (REAL-TIME STREAM & SERVER CHECK) ───
  Stream<UserProfileModel?> getUserProfileStream(String userId) {
    if (userId.isEmpty) return Stream.value(null);
    return _firestore
        .collection('users')
        .doc(userId)
        .snapshots()
        .map((doc) => doc.exists ? UserProfileModel.fromFirestore(doc) : null);
  }

  /// Fetches the authoritative user profile from Firestore server so stale
  /// offline cache snapshots cannot keep a reactivated account locked out.
  Future<UserProfileModel?> getUserProfileFromServer(String userId) async {
    if (userId.isEmpty) return null;
    try {
      final doc = await _firestore
          .collection('users')
          .doc(userId)
          .get(const GetOptions(source: Source.server));
      return doc.exists ? UserProfileModel.fromFirestore(doc) : null;
    } on FirebaseException catch (e) {
      if (e.code == 'unavailable') {
        final fallback =
            await _firestore.collection('users').doc(userId).get();
        return fallback.exists ? UserProfileModel.fromFirestore(fallback) : null;
      }
      rethrow;
    }
  }

  Future<void> updateUserProfile(String userId, Map<String, dynamic> data) async {
    await _firestore.collection('users').doc(userId).update({
      ...data,
      'updatedAt': Timestamp.now(),
    });
  }

  // ─── ACCOUNTS (REAL-TIME STREAM) ───
  Stream<List<AccountModel>> getUserAccountsStream(String userId) {
    if (userId.isEmpty) return Stream.value([]);
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('accounts')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => AccountModel.fromFirestore(doc)).toList());
  }

  Future<String> createAccount(String userId, {
    required String name,
    required String type,
    required double initialBalance,
    String currency = 'INR',
  }) async {
    final docRef = await _firestore
        .collection('users')
        .doc(userId)
        .collection('accounts')
        .add({
      'name': name.trim(),
      'type': type,
      'balance': initialBalance,
      'currency': currency,
      'createdAt': Timestamp.now(),
    });
    return docRef.id;
  }

  Future<void> updateAccount(
    String userId,
    String accountId, {
    required String name,
    required String type,
    required double balance,
  }) async {
    await _firestore
        .collection('users')
        .doc(userId)
        .collection('accounts')
        .doc(accountId)
        .update({
      'name': name.trim(),
      'type': type,
      'balance': balance,
      'updatedAt': Timestamp.now(),
    });
  }

  static String _sanitizeCategoryName(String raw) {
    final clean = raw.replaceAll(RegExp(r'<[^>]*>'), '').trim();
    if (clean.isEmpty) {
      throw Exception('Category name cannot be empty');
    }
    final lower = clean.toLowerCase();
    if (lower == 'transfer' || lower == 'initial balance') {
      throw Exception('"$clean" is a reserved category name');
    }
    return clean;
  }

  Future<void> addCustomCategory(
    String userId,
    String category, [
    String type = 'expense',
  ]) async {
    final clean = _sanitizeCategoryName(category);
    final Map<String, dynamic> payload = {
      'hiddenCategories': FieldValue.arrayRemove([clean]),
      'hiddenIncomeCategories': FieldValue.arrayRemove([clean]),
      'hiddenExpenseCategories': FieldValue.arrayRemove([clean]),
      'updatedAt': Timestamp.now(),
    };
    if (!AppConstants.allCategories.contains(clean)) {
      payload['customCategories'] = FieldValue.arrayUnion([clean]);
    }
    await _firestore
        .collection('users')
        .doc(userId)
        .set(payload, SetOptions(merge: true));
  }

  /// Renames an existing [oldCategory] to [newCategory] in the unified category list
  /// and propagates the updated category name across all matching user transactions and trash items.
  Future<int> renameCategory({
    String type = 'expense',
    required String userId,
    required String oldCategory,
    required String newCategory,
  }) async {
    final cleanOld = oldCategory.trim();
    final cleanNew = _sanitizeCategoryName(newCategory);
    if (cleanOld.isEmpty || cleanOld == cleanNew) return 0;

    final userRef = _firestore.collection('users').doc(userId);
    final userSnap = await userRef.get();
    final userData = userSnap.data() ?? {};

    List<String> mergeFieldLists(List<String> keys) {
      final seen = <String>{};
      final merged = <String>[];
      for (final key in keys) {
        final raw = userData[key] as List<dynamic>?;
        if (raw == null) continue;
        for (final item in raw) {
          final val = item.toString().trim();
          if (val.isNotEmpty && seen.add(val)) {
            merged.add(val);
          }
        }
      }
      return merged;
    }

    final currentCustom = mergeFieldLists([
      'customCategories',
      'customIncomeCategories',
      'customExpenseCategories',
    ]);
    final currentHidden = mergeFieldLists([
      'hiddenCategories',
      'hiddenIncomeCategories',
      'hiddenExpenseCategories',
    ]);

    final updatedLists = UserProfileModel.computeRenamedCategoryLists(
      defaultCategories: AppConstants.allCategories,
      currentCustom: currentCustom,
      currentHidden: currentHidden,
      oldName: cleanOld,
      newName: cleanNew,
    );

    await userRef.set({
      'customCategories': updatedLists.custom,
      'hiddenCategories': updatedLists.hidden,
      'customIncomeCategories': <String>[],
      'customExpenseCategories': <String>[],
      'hiddenIncomeCategories': <String>[],
      'hiddenExpenseCategories': <String>[],
      'updatedAt': Timestamp.now(),
    }, SetOptions(merge: true));

    // Propagate rename across all non-transfer transactions (both income and expense)
    final txSnap = await userRef
        .collection('transactions')
        .where('category', isEqualTo: cleanOld)
        .get();
    final matchingTxs = txSnap.docs
        .where((doc) => (doc.data()['type'] as String? ?? '') != 'transfer')
        .toList();

    // Propagate rename to matching soft-deleted transactions in user's trash
    final trashSnap = await userRef
        .collection('trash')
        .where('itemType', isEqualTo: 'transaction')
        .get();
    final matchingTrash = trashSnap.docs.where((doc) {
      final d = doc.data();
      if ((d['type'] as String? ?? '') == 'transfer') return false;
      final topCat = (d['category'] as String? ?? '').trim();
      final innerCat = d['data'] is Map<String, dynamic>
          ? ((d['data'] as Map<String, dynamic>)['category'] as String? ?? '')
              .trim()
          : '';
      return topCat == cleanOld || innerCat == cleanOld;
    }).toList();

    final updates = <({DocumentReference ref, Map<String, dynamic> data})>[];
    final nowTs = Timestamp.now();

    for (final doc in matchingTxs) {
      updates.add((
        ref: doc.reference,
        data: {'category': cleanNew, 'updatedAt': nowTs},
      ));
    }
    for (final doc in matchingTrash) {
      final d = doc.data();
      final trashUpdate = <String, dynamic>{
        'category': cleanNew,
      };
      if (d['title'] == cleanOld) {
        trashUpdate['title'] = cleanNew;
      }
      if (d['data'] is Map<String, dynamic>) {
        final inner = Map<String, dynamic>.from(d['data'] as Map<String, dynamic>);
        inner['category'] = cleanNew;
        trashUpdate['data'] = inner;
      }
      updates.add((ref: doc.reference, data: trashUpdate));
    }

    const int maxBatchSize = 400;
    for (int i = 0; i < updates.length; i += maxBatchSize) {
      final end = (i + maxBatchSize < updates.length)
          ? i + maxBatchSize
          : updates.length;
      final batch = _firestore.batch();
      for (int j = i; j < end; j++) {
        batch.update(updates[j].ref, updates[j].data);
      }
      await batch.commit();
    }

    return matchingTxs.length;
  }

  Future<void> deleteAccount(String userId, String accountId) async {
    final accRef = _firestore
        .collection('users')
        .doc(userId)
        .collection('accounts')
        .doc(accountId);
    final accDoc = await accRef.get();
    if (!accDoc.exists) return;

    final batch = _firestore.batch();
    final trashPayload = {
      'originalId': accountId,
      'itemType': 'account',
      'data': accDoc.data(),
      'userId': userId,
      'title': accDoc.data()?['name'] ?? 'Account',
      'amount': (accDoc.data()?['balance'] as num?)?.toDouble() ?? 0.0,
      'type': 'account',
      'deletedAt': Timestamp.now(),
      'expiresAt': Timestamp.fromDate(DateTime.now().add(const Duration(days: 30))),
    };

    batch.set(_firestore.collection('users').doc(userId).collection('trash').doc(accountId), trashPayload);
    batch.delete(accRef);
    await batch.commit();

    // Resilient mirror to global trash (non-blocking, won't fail account deletion if permissions differ)
    try {
      await _firestore.collection('trash').doc('${userId}_$accountId').set(trashPayload);
    } catch (_) {}
  }

  // ─── TRANSACTIONS (REAL-TIME STREAM) ───
  Stream<List<TransactionModel>> getUserTransactionsStream(String userId) {
    if (userId.isEmpty) return Stream.value([]);
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('transactions')
        .orderBy('date', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => TransactionModel.fromFirestore(doc))
            .toList());
  }

  Future<String> createTransaction(String userId, {
    required String type, // 'income' | 'expense' | 'transfer'
    required double amount,
    required String category,
    required String fromAccountId,
    String? toAccountId,
    required DateTime date,
    String description = '',
  }) async {
    // ── Security: Rate Limit Check (> 20 tx / 30 min -> 1 hr restrict) ──
    final rateCheck = await RateLimiterService.checkTransactionRate(userId);
    if (!rateCheck.allowed) {
      throw Exception(rateCheck.error ?? 'Too many transactions. Please wait before adding more.');
    }

    // ── Security: Amount Validation ──
    if (amount <= 0) throw Exception("Amount must be greater than 0");
    if (amount > 10000000) throw Exception("Amount exceeds maximum transaction limit of 10,000,000");
    final safeAmount = (amount * 100).round() / 100.0;

    // ── Security: Input Sanitization ──
    final cleanDesc = description.replaceAll(RegExp(r'<[^>]*>'), '').trim();
    final cleanCategory = category.replaceAll(RegExp(r'<[^>]*>'), '').trim();

    final accountsRef = _firestore.collection('users').doc(userId).collection('accounts');
    final transactionsRef = _firestore.collection('users').doc(userId).collection('transactions');

    if (type == 'transfer') {
      if (toAccountId == null || toAccountId.isEmpty) {
        throw Exception("Please select a destination account");
      }
      if (fromAccountId == toAccountId) {
        throw Exception("Source and destination accounts must be different");
      }

      final txDoc = transactionsRef.doc();
      await _firestore.runTransaction((tx) async {
        final fromRef = accountsRef.doc(fromAccountId);
        final toRef = accountsRef.doc(toAccountId);
        final fromSnap = await tx.get(fromRef);
        final toSnap = await tx.get(toRef);
        if (!fromSnap.exists) throw Exception("Source account not found");
        if (!toSnap.exists) throw Exception("Destination account not found");

        final fromBalance = (fromSnap.data()?['balance'] as num?)?.toDouble() ?? 0.0;
        final toBalance = (toSnap.data()?['balance'] as num?)?.toDouble() ?? 0.0;
        if (fromBalance < safeAmount) {
          throw Exception(
            "Insufficient balance! Available: ${fromBalance.toStringAsFixed(2)}, required: ${safeAmount.toStringAsFixed(2)}",
          );
        }

        tx.set(txDoc, {
          'type': 'transfer',
          'amount': safeAmount,
          'category': cleanCategory.isNotEmpty ? cleanCategory : 'Transfer',
          'fromAccountId': fromAccountId,
          'toAccountId': toAccountId,
          'date': Timestamp.fromDate(date),
          'description': cleanDesc,
          'createdAt': Timestamp.now(),
        });
        tx.update(fromRef, {'balance': fromBalance - safeAmount});
        tx.update(toRef, {'balance': toBalance + safeAmount});
      });

      await RateLimiterService.recordTransaction(userId);
      return txDoc.id;
    } else {
      final txDoc = transactionsRef.doc();
      await _firestore.runTransaction((tx) async {
        final accRef = accountsRef.doc(fromAccountId);
        final accountSnap = await tx.get(accRef);
        if (!accountSnap.exists) throw Exception("Selected account not found");

        final currentBalance = (accountSnap.data()?['balance'] as num?)?.toDouble() ?? 0.0;
        if (type == 'expense' && currentBalance < safeAmount) {
          throw Exception(
            "Insufficient balance! Available: ${currentBalance.toStringAsFixed(2)}, required: ${safeAmount.toStringAsFixed(2)}",
          );
        }

        final newBalance = type == 'income'
            ? currentBalance + safeAmount
            : currentBalance - safeAmount;

        tx.set(txDoc, {
          'type': type,
          'amount': safeAmount,
          'category': cleanCategory,
          'fromAccountId': fromAccountId,
          'date': Timestamp.fromDate(date),
          'description': cleanDesc,
          'createdAt': Timestamp.now(),
        });
        tx.update(accRef, {'balance': newBalance});
      });

      await RateLimiterService.recordTransaction(userId);
      return txDoc.id;
    }
  }

  /// Atomically transfers funds from multiple source accounts into [toAccountId].
  Future<List<String>> createSplitTransfer(
    String userId, {
    required List<({String fromAccountId, double amount})> splits,
    required String toAccountId,
    required DateTime date,
    String description = '',
  }) async {
    if (splits.isEmpty) {
      throw Exception('Please add at least one source account split');
    }
    if (toAccountId.isEmpty) {
      throw Exception('Please select a destination account');
    }

    final cleanDesc = description.replaceAll(RegExp(r'<[^>]*>'), '').trim();
    final safeSplits = <({String fromAccountId, double amount})>[];
    final requiredBySource = <String, double>{};
    double totalTransfer = 0.0;

    for (final s in splits) {
      if (s.fromAccountId.isEmpty) {
        throw Exception('Please select a source account for every split');
      }
      if (s.fromAccountId == toAccountId) {
        throw Exception('Source account cannot be the same as destination');
      }
      if (s.amount <= 0) {
        throw Exception('Every split amount must be greater than 0');
      }
      if (s.amount > 10000000) {
        throw Exception('Amount exceeds maximum transaction limit of 10,000,000');
      }
      final safeAmt = (s.amount * 100).round() / 100.0;
      safeSplits.add((fromAccountId: s.fromAccountId, amount: safeAmt));
      requiredBySource[s.fromAccountId] =
          (requiredBySource[s.fromAccountId] ?? 0.0) + safeAmt;
      totalTransfer += safeAmt;
    }

    final accountsRef = _firestore.collection('users').doc(userId).collection('accounts');
    final transactionsRef =
        _firestore.collection('users').doc(userId).collection('transactions');
    final createdIds = <String>[];

    await _firestore.runTransaction((tx) async {
      final uniqueFromIds = requiredBySource.keys.toList();
      final fromSnaps = await Future.wait(
        uniqueFromIds.map((id) => tx.get(accountsRef.doc(id))),
      );
      final toRef = accountsRef.doc(toAccountId);
      final toSnap = await tx.get(toRef);
      if (!toSnap.exists) {
        throw Exception('Destination account not found');
      }

      final fromBalances = <String, double>{};
      for (int i = 0; i < uniqueFromIds.length; i++) {
        final id = uniqueFromIds[i];
        final snap = fromSnaps[i];
        if (!snap.exists) {
          throw Exception('Selected source account not found');
        }
        final bal = (snap.data()?['balance'] as num?)?.toDouble() ?? 0.0;
        final needed = requiredBySource[id] ?? 0.0;
        if (bal < needed) {
          final name = (snap.data()?['name'] as String?) ?? id;
          throw Exception(
            'Insufficient balance in "$name"! Available: ${bal.toStringAsFixed(2)}, required: ${needed.toStringAsFixed(2)}',
          );
        }
        fromBalances[id] = bal;
      }

      final toBal = (toSnap.data()?['balance'] as num?)?.toDouble() ?? 0.0;
      final nowTs = Timestamp.now();

      for (final id in uniqueFromIds) {
        tx.update(accountsRef.doc(id), {
          'balance': (fromBalances[id] ?? 0.0) - (requiredBySource[id] ?? 0.0),
        });
      }
      tx.update(toRef, {'balance': toBal + totalTransfer});

      for (final split in safeSplits) {
        final txDoc = transactionsRef.doc();
        createdIds.add(txDoc.id);
        tx.set(txDoc, {
          'type': 'transfer',
          'amount': split.amount,
          'category': 'Transfer (Split)',
          'fromAccountId': split.fromAccountId,
          'toAccountId': toAccountId,
          'date': Timestamp.fromDate(date),
          'description': cleanDesc,
          'createdAt': nowTs,
        });
      }
    });

    for (var i = 0; i < safeSplits.length; i++) {
      await RateLimiterService.recordTransaction(userId);
    }
    return createdIds;
  }

  Future<void> updateTransaction(
    String userId,
    String transactionId, {
    required String newType,
    required double newAmount,
    required String newCategory,
    required String newFromAccountId,
    String? newToAccountId,
    required DateTime newDate,
    String newDescription = '',
  }) async {
    // ── Security: Amount Validation ──
    if (newAmount <= 0) throw Exception("Amount must be greater than 0");
    if (newAmount > 10000000) throw Exception("Amount exceeds maximum transaction limit of 10,000,000");
    final safeNewAmount = (newAmount * 100).round() / 100.0;

    // ── Security: Input Sanitization ──
    final cleanDesc = newDescription.replaceAll(RegExp(r'<[^>]*>'), '').trim();
    final cleanCategory = newCategory.replaceAll(RegExp(r'<[^>]*>'), '').trim();
    final txRef = _firestore
        .collection('users')
        .doc(userId)
        .collection('transactions')
        .doc(transactionId);
    final accountsRef = _firestore.collection('users').doc(userId).collection('accounts');

    await _firestore.runTransaction((tx) async {
      final txDoc = await tx.get(txRef);
      if (!txDoc.exists) throw Exception("Transaction not found");

      final oldTx = TransactionModel.fromFirestore(txDoc);
      final affectedIds = {
        oldTx.fromAccountId,
        ?oldTx.toAccountId,
        newFromAccountId,
        ?newToAccountId,
      };

      final accountSnaps = await Future.wait(
        affectedIds.map((id) => tx.get(accountsRef.doc(id))),
      );

      final existing = <String, bool>{};
      final balances = <String, double>{};
      for (final snap in accountSnaps) {
        existing[snap.id] = snap.exists;
        balances[snap.id] = (snap.data()?['balance'] as num?)?.toDouble() ?? 0.0;
      }

      if (existing[newFromAccountId] != true) {
        throw Exception("Selected account not found");
      }
      if (newType == 'transfer' && (newToAccountId == null || existing[newToAccountId] != true)) {
        throw Exception("Destination account not found");
      }

      final deltas = <String, double>{for (final id in affectedIds) id: 0.0};

      // 1. Revert old transaction
      if (oldTx.type == 'income') {
        deltas[oldTx.fromAccountId] = (deltas[oldTx.fromAccountId] ?? 0) - oldTx.amount;
      } else if (oldTx.type == 'expense') {
        deltas[oldTx.fromAccountId] = (deltas[oldTx.fromAccountId] ?? 0) + oldTx.amount;
      } else if (oldTx.type == 'transfer') {
        deltas[oldTx.fromAccountId] = (deltas[oldTx.fromAccountId] ?? 0) + oldTx.amount;
        if (oldTx.toAccountId != null) {
          deltas[oldTx.toAccountId!] = (deltas[oldTx.toAccountId!] ?? 0) - oldTx.amount;
        }
      }

      // 2. Apply new transaction
      if (newType == 'income') {
        deltas[newFromAccountId] = (deltas[newFromAccountId] ?? 0) + safeNewAmount;
      } else if (newType == 'expense') {
        deltas[newFromAccountId] = (deltas[newFromAccountId] ?? 0) - safeNewAmount;
      } else if (newType == 'transfer') {
        if (newToAccountId == null || newFromAccountId == newToAccountId) {
          throw Exception("Invalid transfer accounts");
        }
        deltas[newFromAccountId] = (deltas[newFromAccountId] ?? 0) - safeNewAmount;
        deltas[newToAccountId] = (deltas[newToAccountId] ?? 0) + safeNewAmount;
      }

      // 3. Balance verification
      for (final id in affectedIds) {
        if (existing[id] != true) continue;
        final current = balances[id] ?? 0.0;
        final finalBal = current + (deltas[id] ?? 0.0);
        if (finalBal < 0 && (id == newFromAccountId || (deltas[id] ?? 0.0) < 0)) {
          throw Exception("Insufficient balance to modify this transaction");
        }
      }

      // 4. Atomic updates
      for (final id in affectedIds) {
        if (existing[id] == true && (deltas[id] ?? 0.0) != 0) {
          final current = balances[id] ?? 0.0;
          tx.update(accountsRef.doc(id), {'balance': current + deltas[id]!});
        }
      }

      tx.update(txRef, {
        'type': newType,
        'amount': safeNewAmount,
        'category': newType == 'transfer' ? 'Transfer' : cleanCategory,
        'fromAccountId': newFromAccountId,
        'toAccountId': newType == 'transfer' ? newToAccountId : null,
        'date': Timestamp.fromDate(newDate),
        'description': cleanDesc,
        'updatedAt': Timestamp.now(),
      });
    });
  }

  Future<void> deleteTransaction(String userId, String transactionId) async {
    final txRef = _firestore
        .collection('users')
        .doc(userId)
        .collection('transactions')
        .doc(transactionId);
    final txDoc = await txRef.get();
    if (!txDoc.exists) return;

    final tx = TransactionModel.fromFirestore(txDoc);
    final accountsRef = _firestore.collection('users').doc(userId).collection('accounts');

    // 1. Revert account balances (non-blocking, won't fail transaction deletion if account is missing or deleted)
    if (tx.type == 'transfer') {
      if (tx.fromAccountId.isNotEmpty) {
        try {
          final fromDoc = accountsRef.doc(tx.fromAccountId);
          final fromSnap = await fromDoc.get();
          if (fromSnap.exists) {
            final fromBal = (fromSnap.data()?['balance'] as num?)?.toDouble() ?? 0.0;
            await fromDoc.set({'balance': fromBal + tx.amount}, SetOptions(merge: true));
          }
        } catch (_) {}
      }

      if (tx.toAccountId != null && tx.toAccountId!.isNotEmpty) {
        try {
          final toDoc = accountsRef.doc(tx.toAccountId!);
          final toSnap = await toDoc.get();
          if (toSnap.exists) {
            final toBal = (toSnap.data()?['balance'] as num?)?.toDouble() ?? 0.0;
            await toDoc.set({'balance': toBal - tx.amount}, SetOptions(merge: true));
          }
        } catch (_) {}
      }
    } else {
      if (tx.fromAccountId.isNotEmpty) {
        try {
          final accDoc = accountsRef.doc(tx.fromAccountId);
          final accSnap = await accDoc.get();
          if (accSnap.exists) {
            final curBal = (accSnap.data()?['balance'] as num?)?.toDouble() ?? 0.0;
            final adjustment = tx.type == 'income' ? -tx.amount : tx.amount;
            await accDoc.set({'balance': curBal + adjustment}, SetOptions(merge: true));
          }
        } catch (_) {}
      }
    }

    // 2. Soft-delete: Move to trash collection (per website architecture)
    final userTrashRef = _firestore
        .collection('users')
        .doc(userId)
        .collection('trash')
        .doc(transactionId);

    final trashPayload = {
      'originalId': transactionId,
      'itemType': 'transaction',
      'data': txDoc.data(),
      'userId': userId,
      'title': tx.description.isNotEmpty ? tx.description : tx.category,
      'amount': tx.amount,
      'type': tx.type,
      'category': tx.category,
      'deletedAt': Timestamp.now(),
      'expiresAt': Timestamp.fromDate(
        DateTime.now().add(const Duration(days: 30)),
      ),
    };

    final batch = _firestore.batch();
    batch.set(userTrashRef, trashPayload);
    batch.delete(txRef);
    await batch.commit();

    // 3. Resilient mirror to global trash (non-blocking, won't fail transaction deletion if permissions differ)
    try {
      final globalTrashRef = _firestore.collection('trash').doc('${userId}_$transactionId');
      await globalTrashRef.set(trashPayload);
    } catch (_) {}
  }
}
