import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/constants/app_constants.dart';

class UserProfileModel {
  final String id;
  final String email;
  final String displayName;
  final String? phone;
  final String currency;
  final String currencySymbol;
  final String status;
  final bool disabled;
  final String role;
  final DateTime? createdAt;
  final List<String> customCategories;
  final List<String> hiddenCategories;
  final List<String> customIncomeCategories;
  final List<String> customExpenseCategories;
  final List<String> hiddenIncomeCategories;
  final List<String> hiddenExpenseCategories;

  String get uid => id;
  bool get isDisabled => disabled || status == 'disabled';

  UserProfileModel({
    required this.id,
    required this.email,
    required this.displayName,
    this.phone,
    this.currency = 'INR',
    this.currencySymbol = '₹',
    this.status = 'active',
    this.disabled = false,
    this.role = 'user',
    this.createdAt,
    this.customCategories = const [],
    this.hiddenCategories = const [],
    this.customIncomeCategories = const [],
    this.customExpenseCategories = const [],
    this.hiddenIncomeCategories = const [],
    this.hiddenExpenseCategories = const [],
  });

  /// Returns the single unified, ordered category list used across Income, Expense,
  /// transactions, and category management screens, excluding hidden items and
  /// merging both unified and legacy custom category fields without duplicates.
  static List<String> getCategories(UserProfileModel? profile) {
    final hidden = <String>{
      ...(profile?.hiddenCategories ?? const <String>[]),
      ...(profile?.hiddenIncomeCategories ?? const <String>[]),
      ...(profile?.hiddenExpenseCategories ?? const <String>[]),
    };
    final custom = <String>[
      ...(profile?.customCategories ?? const <String>[]),
      ...(profile?.customIncomeCategories ?? const <String>[]),
      ...(profile?.customExpenseCategories ?? const <String>[]),
    ];

    final merged = <String>{
      ...AppConstants.allCategories.where((c) => !hidden.contains(c)),
      ...custom.where((c) => c.trim().isNotEmpty && !hidden.contains(c)),
    }.toList();

    if (merged.isEmpty) {
      return const ['Other'];
    }
    return merged;
  }

  /// Unified accessor retained for callers passing transaction [type].
  static List<String> getCategoriesForType(
    String type,
    UserProfileModel? profile,
  ) =>
      getCategories(profile);

  /// Pure computation helper for renaming an existing category across custom and hidden lists.
  static ({List<String> custom, List<String> hidden}) computeRenamedCategoryLists({
    required List<String> defaultCategories,
    required List<String> currentCustom,
    required List<String> currentHidden,
    required String oldName,
    required String newName,
  }) {
    final custom = List<String>.from(currentCustom);
    final hidden = List<String>.from(currentHidden);

    if (defaultCategories.contains(oldName) && !hidden.contains(oldName)) {
      hidden.add(oldName);
    }
    hidden.removeWhere((c) => c == newName);

    if (defaultCategories.contains(newName)) {
      custom.removeWhere((c) => c == oldName);
    } else {
      final oldIdx = custom.indexOf(oldName);
      if (oldIdx != -1) {
        if (custom.contains(newName)) {
          custom.removeAt(oldIdx);
        } else {
          custom[oldIdx] = newName;
        }
      } else if (!custom.contains(newName)) {
        custom.add(newName);
      }
    }

    return (
      custom: custom.toSet().toList(),
      hidden: hidden.toSet().toList(),
    );
  }

  factory UserProfileModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final status = data['status'] as String? ??
        (data['disabled'] == true ? 'disabled' : 'active');
    final disabled = data['disabled'] == true || status == 'disabled';
    final role = data['role'] as String? ?? 'user';

    DateTime? createdAt;
    if (data['createdAt'] is Timestamp) {
      createdAt = (data['createdAt'] as Timestamp).toDate();
    }

    final unifiedCustom = (data['customCategories'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        [];
    final unifiedHidden = (data['hiddenCategories'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        [];
    final incomeCats = (data['customIncomeCategories'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        [];
    final expenseCats = (data['customExpenseCategories'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        [];
    final hiddenIncomeCats = (data['hiddenIncomeCategories'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        [];
    final hiddenExpenseCats = (data['hiddenExpenseCategories'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        [];

    return UserProfileModel(
      id: doc.id,
      email: data['email'] as String? ?? '',
      displayName: data['displayName'] as String? ??
          (data['email'] as String? ?? '').split('@').first,
      phone: data['phone'] as String?,
      currency: data['currency'] as String? ?? 'INR',
      currencySymbol: data['currencySymbol'] as String? ?? '₹',
      status: status,
      disabled: disabled,
      role: role,
      createdAt: createdAt,
      customCategories: unifiedCustom,
      hiddenCategories: unifiedHidden,
      customIncomeCategories: incomeCats,
      customExpenseCategories: expenseCats,
      hiddenIncomeCategories: hiddenIncomeCats,
      hiddenExpenseCategories: hiddenExpenseCats,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'email': email,
      'displayName': displayName,
      'phone': phone,
      'currency': currency,
      'currencySymbol': currencySymbol,
      'status': status,
      'disabled': disabled,
      'role': role,
      if (createdAt != null) 'createdAt': Timestamp.fromDate(createdAt!),
      'updatedAt': Timestamp.now(),
    };
  }

  UserProfileModel copyWith({
    String? id,
    String? email,
    String? displayName,
    String? phone,
    String? currency,
    String? currencySymbol,
    String? status,
    bool? disabled,
    String? role,
    DateTime? createdAt,
    List<String>? customCategories,
    List<String>? hiddenCategories,
    List<String>? customIncomeCategories,
    List<String>? customExpenseCategories,
    List<String>? hiddenIncomeCategories,
    List<String>? hiddenExpenseCategories,
  }) {
    return UserProfileModel(
      id: id ?? this.id,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      phone: phone ?? this.phone,
      currency: currency ?? this.currency,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      status: status ?? this.status,
      disabled: disabled ?? this.disabled,
      role: role ?? this.role,
      createdAt: createdAt ?? this.createdAt,
      customCategories: customCategories ?? this.customCategories,
      hiddenCategories: hiddenCategories ?? this.hiddenCategories,
      customIncomeCategories:
          customIncomeCategories ?? this.customIncomeCategories,
      customExpenseCategories:
          customExpenseCategories ?? this.customExpenseCategories,
      hiddenIncomeCategories:
          hiddenIncomeCategories ?? this.hiddenIncomeCategories,
      hiddenExpenseCategories:
          hiddenExpenseCategories ?? this.hiddenExpenseCategories,
    );
  }
}
