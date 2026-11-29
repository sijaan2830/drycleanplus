import 'dart:async';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LoyaltyOrderEntry {
  final String orderDocId;
  final String orderId;
  final double paidAmount;
  final DateTime date;

  LoyaltyOrderEntry({
    required this.orderDocId,
    required this.orderId,
    required this.paidAmount,
    required this.date,
  });

  factory LoyaltyOrderEntry.fromMap(Map<String, dynamic> m) {
    final rawDate = m['dateIso'] ?? m['date'];
    DateTime dt = DateTime.now();
    if (rawDate is Timestamp) {
      dt = rawDate.toDate();
    } else if (rawDate is String) {
      dt = DateTime.tryParse(rawDate) ?? DateTime.now();
    }
    return LoyaltyOrderEntry(
      orderDocId: '${m['orderDocId'] ?? ''}',
      orderId: '${m['orderId'] ?? ''}',
      paidAmount: (m['paidAmount'] as num?)?.toDouble() ?? 0.0,
      date: dt,
    );
  }
}

class LoyaltyRewardRecord {
  final int round;
  final DateTime unlockedAt;
  final double totalSpent;
  final double creditEarned;
  final String status;
  final List<LoyaltyOrderEntry> orders;

  LoyaltyRewardRecord({
    required this.round,
    required this.unlockedAt,
    required this.totalSpent,
    required this.creditEarned,
    required this.status,
    required this.orders,
  });

  factory LoyaltyRewardRecord.fromMap(Map<String, dynamic> m) {
    final rawDate = m['unlockedAtIso'] ?? m['unlockedAt'];
    DateTime dt = DateTime.now();
    if (rawDate is Timestamp) {
      dt = rawDate.toDate();
    } else if (rawDate is String) {
      dt = DateTime.tryParse(rawDate) ?? DateTime.now();
    }
    final list = ((m['orders'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => LoyaltyOrderEntry.fromMap(Map<String, dynamic>.from(e)))
        .toList();
    return LoyaltyRewardRecord(
      round: (m['round'] as num?)?.toInt() ?? 1,
      unlockedAt: dt,
      totalSpent: (m['totalSpent'] as num?)?.toDouble() ?? 0.0,
      creditEarned: (m['creditEarned'] as num?)?.toDouble() ?? 0.0,
      status: '${m['status'] ?? 'available'}',
      orders: list,
    );
  }
}

class LoyaltyLiveOrder {
  final String orderDocId;
  final String orderId;
  final String status;
  final double amount;
  final bool isEstimate;
  final DateTime createdAt;

  const LoyaltyLiveOrder({
    required this.orderDocId,
    required this.orderId,
    required this.status,
    required this.amount,
    required this.isEstimate,
    required this.createdAt,
  });
}

/// Real-time Loyalty Card provider streaming `users/{uid}.loyalty` and active `orders`.
class LoyaltyProvider extends ChangeNotifier {
  StreamSubscription<User?>? _authSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _ordersSub;

  String? _uid;
  bool _loaded = false;
  String _cardNumber = '0000';
  int _activeRound = 1;
  int _currentCount = 0;
  double _currentTotalPaid = 0.0;
  double _availableCredit = 0.0;
  double _totalCreditEarned = 0.0;
  int _lifetimeQualifyingOrders = 0;
  List<LoyaltyOrderEntry> _currentRoundOrders = const [];
  List<LoyaltyRewardRecord> _rewardHistory = const [];
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _rawOrders = const [];
  List<LoyaltyLiveOrder> _inProgressOrders = const [];
  LoyaltyRewardRecord? _lastUnlockedReward;
  int _celebratedRound = 0;
  bool _useCreditInCheckout = false;

  bool get loaded => _loaded;
  bool get isSignedIn => _uid != null && _uid!.isNotEmpty;
  String get cardNumber => _cardNumber;
  int get activeRound => _activeRound;
  int get currentCount => _currentCount;
  double get currentTotalPaid => _currentTotalPaid;
  double get availableCredit => _availableCredit;
  double get totalCreditEarned => _totalCreditEarned;
  int get lifetimeQualifyingOrders => _lifetimeQualifyingOrders;
  List<LoyaltyOrderEntry> get currentRoundOrders => _currentRoundOrders;
  List<LoyaltyRewardRecord> get rewardHistory => _rewardHistory;
  List<LoyaltyLiveOrder> get inProgressOrders => _inProgressOrders;
  int get inProgressCount => _inProgressOrders.length;
  LoyaltyRewardRecord? get lastUnlockedReward => _lastUnlockedReward;

  /// Every £1 spent adds 20p (1/5 of cumulative round spend so far).
  double get nextRewardBuilding => ((_currentTotalPaid / 5.0) * 100).roundToDouble() / 100.0;
  double get averageOrderSoFar => _currentCount > 0 ? (_currentTotalPaid / _currentCount) : 0.0;
  int get ordersRemaining => math.max(0, 5 - _currentCount);

  bool get hasUncelebratedReward =>
      _lastUnlockedReward != null &&
      _lastUnlockedReward!.creditEarned > 0 &&
      _lastUnlockedReward!.round > _celebratedRound &&
      _availableCredit > 0;

  bool get useCreditInCheckout => _useCreditInCheckout && _availableCredit > 0;

  void setUseCreditInCheckout(bool value) {
    final next = value && _availableCredit > 0;
    if (_useCreditInCheckout != next) {
      _useCreditInCheckout = next;
      notifyListeners();
    }
  }

  static String _cardNumberForUid(String uid) {
    if (uid.isEmpty) return '0000';
    int hash = 0;
    for (final code in uid.codeUnits) {
      hash = (hash * 31 + code) & 0x7fffffff;
    }
    return ((hash % 9000) + 1000).toString().padLeft(4, '0');
  }

  Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _celebratedRound = prefs.getInt('loyalty_celebrated_round') ?? 0;
    } catch (_) {}

    _authSub?.cancel();
    _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
      final uid = (user != null && !user.isAnonymous) ? user.uid : null;
      _bindUser(uid);
    });
    final cur = FirebaseAuth.instance.currentUser;
    _bindUser((cur != null && !cur.isAnonymous) ? cur.uid : null);
  }

  void _bindUser(String? uid) {
    if (_uid == uid && _userSub != null) return;
    _userSub?.cancel();
    _ordersSub?.cancel();
    _uid = uid;

    if (uid == null || uid.isEmpty) {
      _loaded = true;
      _cardNumber = '0000';
      _activeRound = 1;
      _currentCount = 0;
      _currentTotalPaid = 0.0;
      _availableCredit = 0.0;
      _totalCreditEarned = 0.0;
      _lifetimeQualifyingOrders = 0;
      _currentRoundOrders = const [];
      _rewardHistory = const [];
      _rawOrders = const [];
      _inProgressOrders = const [];
      _lastUnlockedReward = null;
      _useCreditInCheckout = false;
      notifyListeners();
      return;
    }

    _cardNumber = _cardNumberForUid(uid);
    _userSub = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .snapshots()
        .listen((snap) {
      final data = snap.data() ?? const {};
      final l = data['loyalty'];
      if (l is Map) {
        final m = Map<String, dynamic>.from(l);
        _cardNumber = (m['cardNumber'] ?? '').toString().isNotEmpty
            ? m['cardNumber'].toString()
            : _cardNumberForUid(uid);
        _activeRound = (m['activeRound'] as num?)?.toInt() ?? 1;
        _currentRoundOrders = ((m['currentRoundOrders'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => LoyaltyOrderEntry.fromMap(Map<String, dynamic>.from(e)))
            .toList();
        _currentCount = (m['currentCount'] as num?)?.toInt() ?? _currentRoundOrders.length;
        _currentTotalPaid = (m['currentTotalPaid'] as num?)?.toDouble() ??
            _currentRoundOrders.fold(0.0, (s, e) => s + e.paidAmount);
        _availableCredit = (m['availableCredit'] as num?)?.toDouble() ?? 0.0;
        _totalCreditEarned = (m['totalCreditEarned'] as num?)?.toDouble() ?? 0.0;
        _lifetimeQualifyingOrders = (m['lifetimeQualifyingOrders'] as num?)?.toInt() ?? _currentCount;
        _rewardHistory = ((m['rewardHistory'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => LoyaltyRewardRecord.fromMap(Map<String, dynamic>.from(e)))
            .toList();
        _lastUnlockedReward = (m['lastUnlockedReward'] is Map)
            ? LoyaltyRewardRecord.fromMap(Map<String, dynamic>.from(m['lastUnlockedReward']))
            : null;
        if (_availableCredit <= 0) _useCreditInCheckout = false;
      } else {
        _cardNumber = _cardNumberForUid(uid);
        _activeRound = 1;
        _currentCount = 0;
        _currentTotalPaid = 0.0;
        _availableCredit = 0.0;
        _totalCreditEarned = 0.0;
        _lifetimeQualifyingOrders = 0;
        _currentRoundOrders = const [];
        _rewardHistory = const [];
        _lastUnlockedReward = null;
      }
      _recomputeLiveOrders();
      _loaded = true;
      notifyListeners();
    }, onError: (_) {
      _loaded = true;
      notifyListeners();
    });

    _ordersSub = FirebaseFirestore.instance
        .collection('orders')
        .where('userId', isEqualTo: uid)
        .snapshots()
        .listen((snap) {
      _rawOrders = snap.docs;
      _recomputeLiveOrders();
      notifyListeners();
    }, onError: (_) {});
  }

  void _recomputeLiveOrders() {
    final syncedDocIds = <String>{
      for (final o in _currentRoundOrders)
        if (o.orderDocId.isNotEmpty) o.orderDocId,
      for (final r in _rewardHistory)
        for (final o in r.orders)
          if (o.orderDocId.isNotEmpty) o.orderDocId,
    };
    final syncedOrderIds = <String>{
      for (final o in _currentRoundOrders)
        if (o.orderId.isNotEmpty) o.orderId,
      for (final r in _rewardHistory)
        for (final o in r.orders)
          if (o.orderId.isNotEmpty) o.orderId,
    };

    double parseAmt(Object? v) {
      if (v is num) return v.toDouble();
      return double.tryParse('${v ?? ''}'.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0.0;
    }

    DateTime parseDate(Object? v) {
      if (v is Timestamp) return v.toDate();
      if (v is String) return DateTime.tryParse(v) ?? DateTime.now();
      return DateTime.now();
    }

    final live = <LoyaltyLiveOrder>[];
    for (final doc in _rawOrders) {
      if (doc.id == '--indexes--') continue;
      final data = doc.data();
      final oid = '${data['orderId'] ?? ''}'.trim();
      final status = '${data['status'] ?? 'pending'}'.trim();
      final norm = status.toLowerCase();
      if (norm.contains('cancel') || norm.contains('refund')) continue;
      if (syncedDocIds.contains(doc.id) || (oid.isNotEmpty && syncedOrderIds.contains(oid))) {
        continue;
      }

      final bd = data['bookingData'] is Map
          ? Map<String, dynamic>.from(data['bookingData'])
          : const <String, dynamic>{};
      final amt = parseAmt(
        data['transactionAmount'] ??
            data['totalAmount'] ??
            bd['transactionAmount'] ??
            bd['totalPrice'],
      );
      final isEstimate = bd['priceMode'] == 'estimate' &&
          bd['itemsApproved'] != true &&
          data['itemsApproved'] != true;

      live.add(LoyaltyLiveOrder(
        orderDocId: doc.id,
        orderId: oid.isNotEmpty ? oid : doc.id.substring(0, math.min(6, doc.id.length)).toUpperCase(),
        status: status,
        amount: amt,
        isEstimate: isEstimate,
        createdAt: parseDate(data['createdAt']),
      ));
    }

    live.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _inProgressOrders = live;
  }

  Future<void> markRewardCelebrated(int round) async {
    if (round > _celebratedRound) {
      _celebratedRound = round;
      notifyListeners();
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt('loyalty_celebrated_round', round);
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _userSub?.cancel();
    _ordersSub?.cancel();
    super.dispose();
  }
}
