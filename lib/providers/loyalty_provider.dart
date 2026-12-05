import 'dart:async';
import 'dart:convert';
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

  Map<String, dynamic> toCacheMap() => {
        'orderDocId': orderDocId,
        'orderId': orderId,
        'paidAmount': paidAmount,
        'dateIso': date.toIso8601String(),
      };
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

  Map<String, dynamic> toCacheMap() => {
        'round': round,
        'unlockedAtIso': unlockedAt.toIso8601String(),
        'totalSpent': totalSpent,
        'creditEarned': creditEarned,
        'status': status,
        'orders': orders.map((e) => e.toCacheMap()).toList(),
      };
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

  factory LoyaltyLiveOrder.fromCacheMap(Map<String, dynamic> m) {
    return LoyaltyLiveOrder(
      orderDocId: '${m['orderDocId'] ?? ''}',
      orderId: '${m['orderId'] ?? ''}',
      status: '${m['status'] ?? 'pending'}',
      amount: (m['amount'] as num?)?.toDouble() ?? 0.0,
      isEstimate: m['isEstimate'] == true,
      createdAt: DateTime.tryParse('${m['createdAtIso'] ?? ''}') ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toCacheMap() => {
        'orderDocId': orderDocId,
        'orderId': orderId,
        'status': status,
        'amount': amount,
        'isEstimate': isEstimate,
        'createdAtIso': createdAt.toIso8601String(),
      };
}

/// Real-time Loyalty Card provider with 0ms local cache hydration,
/// instant optimistic step-fill on order creation, and live Firestore streams.
class LoyaltyProvider extends ChangeNotifier {
  static SharedPreferences? _warmPrefs;
  static LoyaltyProvider? _activeInstance;

  /// Pre-warmed in `main()` so Home renders LoyaltyMiniCard on Frame 1 with zero delay.
  static void warmCache(SharedPreferences prefs) {
    _warmPrefs = prefs;
  }

  /// Called immediately by BookingProvider when a customer places an order so
  /// the Loyalty stamp fills at 0ms before any network round-trip.
  static void notifyOrderPlaced({
    required String orderDocId,
    required String orderId,
    required double selfPaidAmount,
    required bool isEstimate,
    double loyaltyCreditUsed = 0.0,
  }) {
    _activeInstance?._registerOptimisticOrder(
      orderDocId: orderDocId,
      orderId: orderId,
      selfPaidAmount: selfPaidAmount,
      isEstimate: isEstimate,
      loyaltyCreditUsed: loyaltyCreditUsed,
    );
  }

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
  List<LoyaltyLiveOrder> _stampLiveOrders = const [];
  final Map<String, LoyaltyLiveOrder> _optimisticOrders = {};
  final Set<String> _syncingOrderDocIds = {};
  LoyaltyRewardRecord? _lastUnlockedReward;
  int _celebratedRound = 0;
  bool _useCreditInCheckout = false;

  LoyaltyProvider() {
    _activeInstance = this;
    _celebratedRound = _warmPrefs?.getInt('loyalty_celebrated_round') ?? 0;
    final cur = FirebaseAuth.instance.currentUser;
    final initialUid = (cur != null && !cur.isAnonymous) ? cur.uid : null;
    if (initialUid != null && initialUid.isNotEmpty) {
      _uid = initialUid;
      _cardNumber = _cardNumberForUid(initialUid);
      _hydrateFromLocalCacheSync(initialUid);
      _loaded = true;
    } else {
      _loaded = true;
    }
  }

  bool get loaded => _loaded;
  bool get isSignedIn {
    final cur = FirebaseAuth.instance.currentUser;
    if (cur != null && !cur.isAnonymous) return true;
    return _uid != null && _uid!.isNotEmpty;
  }

  String get cardNumber => _cardNumber;
  int get activeRound => _activeRound;
  int get currentCount => _currentCount;
  double get currentTotalPaid => _currentTotalPaid;
  double get availableCredit => _availableCredit;
  double get totalCreditEarned => _totalCreditEarned;
  int get lifetimeQualifyingOrders => _lifetimeQualifyingOrders;
  List<LoyaltyOrderEntry> get currentRoundOrders => _currentRoundOrders;
  List<LoyaltyRewardRecord> get rewardHistory => _rewardHistory;

  /// Newest-first active orders (for Recent Orders list).
  List<LoyaltyLiveOrder> get inProgressOrders => _inProgressOrders;

  /// Oldest-first active orders (for chronological Stamp 1..5 slots).
  List<LoyaltyLiveOrder> get stampLiveOrders => _stampLiveOrders;

  int get inProgressCount => _inProgressOrders.length;

  /// Total steps visually filled in the current 5-order round (completed + live placed orders).
  int get filledStepCount => (_currentCount + _inProgressOrders.length).clamp(0, 5);

  /// Remaining orders needed to fill all 5 steps in the current round.
  int get stepsRemaining => math.max(0, 5 - filledStepCount);

  LoyaltyRewardRecord? get lastUnlockedReward => _lastUnlockedReward;

  /// Confirmed building credit from completed & paid orders (`currentTotalPaid / 5`).
  double get nextRewardBuilding => ((_currentTotalPaid / 5.0) * 100).roundToDouble() / 100.0;

  /// Self-paid value of active orders occupying open slots in this round.
  double get liveSelfPaidTotal {
    final openSlots = math.max(0, 5 - _currentCount);
    if (openSlots == 0 || _stampLiveOrders.isEmpty) return 0.0;
    double sum = 0.0;
    for (final o in _stampLiveOrders.take(openSlots)) {
      if (o.amount > 0) sum += o.amount;
    }
    return ((sum * 100).roundToDouble()) / 100.0;
  }

  /// Live reward building including newly placed active orders (`(paid + live) / 5`).
  double get projectedRewardBuilding =>
      (((_currentTotalPaid + liveSelfPaidTotal) / 5.0) * 100).roundToDouble() / 100.0;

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

  static String _cacheKey(String uid) => 'loyalty_cache_v2_$uid';

  void _hydrateFromLocalCacheSync(String uid) {
    final prefs = _warmPrefs;
    if (prefs == null || uid.isEmpty) return;
    final raw = prefs.getString(_cacheKey(uid));
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final m = Map<String, dynamic>.from(decoded);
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
      final cachedLive = ((m['inProgressOrders'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => LoyaltyLiveOrder.fromCacheMap(Map<String, dynamic>.from(e)))
          .toList();
      cachedLive.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _inProgressOrders = cachedLive;
      final chronological = List<LoyaltyLiveOrder>.from(cachedLive)
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      _stampLiveOrders = chronological;
    } catch (_) {}
  }

  Future<void> _persistLocalCache() async {
    final uid = _uid;
    if (uid == null || uid.isEmpty) return;
    try {
      final prefs = _warmPrefs ?? await SharedPreferences.getInstance();
      _warmPrefs = prefs;
      final payload = jsonEncode({
        'cardNumber': _cardNumber,
        'activeRound': _activeRound,
        'currentCount': _currentCount,
        'currentTotalPaid': _currentTotalPaid,
        'availableCredit': _availableCredit,
        'totalCreditEarned': _totalCreditEarned,
        'lifetimeQualifyingOrders': _lifetimeQualifyingOrders,
        'currentRoundOrders': _currentRoundOrders.map((e) => e.toCacheMap()).toList(),
        'rewardHistory': _rewardHistory.map((e) => e.toCacheMap()).toList(),
        if (_lastUnlockedReward != null) 'lastUnlockedReward': _lastUnlockedReward!.toCacheMap(),
        'inProgressOrders': _inProgressOrders.map((e) => e.toCacheMap()).toList(),
      });
      await prefs.setString(_cacheKey(uid), payload);
    } catch (_) {}
  }

  void _registerOptimisticOrder({
    required String orderDocId,
    required String orderId,
    required double selfPaidAmount,
    required bool isEstimate,
    double loyaltyCreditUsed = 0.0,
  }) {
    final cur = FirebaseAuth.instance.currentUser;
    final activeUid = (cur != null && !cur.isAnonymous) ? cur.uid : _uid;
    if (activeUid == null || activeUid.isEmpty) return;
    if (_uid != activeUid) {
      _bindUser(activeUid);
    }

    final key = orderDocId.isNotEmpty ? orderDocId : orderId;
    if (key.isEmpty) return;

    _optimisticOrders[key] = LoyaltyLiveOrder(
      orderDocId: orderDocId,
      orderId: orderId,
      status: 'pending',
      amount: math.max(0.0, selfPaidAmount),
      isEstimate: isEstimate,
      createdAt: DateTime.now(),
    );

    if (loyaltyCreditUsed > 0 && _availableCredit > 0) {
      _availableCredit = (((_availableCredit - loyaltyCreditUsed).clamp(0.0, double.infinity)) * 100)
              .roundToDouble() /
          100.0;
      if (_availableCredit <= 0) _useCreditInCheckout = false;
    }

    _recomputeLiveOrders();
    _loaded = true;
    notifyListeners();
    unawaited(_persistLocalCache());
  }

  Future<void> initialize() async {
    _activeInstance = this;
    // Bind current user synchronously BEFORE any await so Frame 1 never flickers!
    final cur = FirebaseAuth.instance.currentUser;
    _bindUser((cur != null && !cur.isAnonymous) ? cur.uid : null, force: true);

    _authSub?.cancel();
    _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
      final uid = (user != null && !user.isAnonymous) ? user.uid : null;
      _bindUser(uid);
    });

    try {
      final prefs = _warmPrefs ?? await SharedPreferences.getInstance();
      _warmPrefs = prefs;
      _celebratedRound = prefs.getInt('loyalty_celebrated_round') ?? _celebratedRound;
    } catch (_) {}
  }

  void _bindUser(String? uid, {bool force = false}) {
    if (!force && _uid == uid && (uid == null || _userSub != null)) return;
    final bool userChanged = _uid != uid;
    _userSub?.cancel();
    _ordersSub?.cancel();
    _userSub = null;
    _ordersSub = null;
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
      _stampLiveOrders = const [];
      _optimisticOrders.clear();
      _syncingOrderDocIds.clear();
      _lastUnlockedReward = null;
      _useCreditInCheckout = false;
      notifyListeners();
      return;
    }

    if (userChanged) {
      // Strictly isolate accounts: reset first, then hydrate only this UID's cache.
      _cardNumber = _cardNumberForUid(uid);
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
      _stampLiveOrders = const [];
      _optimisticOrders.clear();
      _syncingOrderDocIds.clear();
      _lastUnlockedReward = null;
      _useCreditInCheckout = false;
      _hydrateFromLocalCacheSync(uid);
      _loaded = true;
      notifyListeners();
    } else if (_cardNumber == '0000') {
      _cardNumber = _cardNumberForUid(uid);
    }

    _userSub = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .snapshots(includeMetadataChanges: true)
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
      unawaited(_persistLocalCache());
    }, onError: (_) {
      _loaded = true;
      notifyListeners();
    });

    _ordersSub = FirebaseFirestore.instance
        .collection('orders')
        .where('userId', isEqualTo: uid)
        .snapshots(includeMetadataChanges: true)
        .listen((snap) {
      _rawOrders = snap.docs;
      _recomputeLiveOrders();
      _loaded = true;
      notifyListeners();
      unawaited(_persistLocalCache());
    }, onError: (_) {});
  }

  static bool _isCompletedStatus(String status) {
    final s = status.trim().toLowerCase();
    return s == 'delivered' || s == 'completed';
  }

  static bool _isPaidStatus(String paymentStatus, String paymentMethod) {
    final p = paymentStatus.trim().toLowerCase();
    final m = paymentMethod.trim().toLowerCase();
    return p == 'paid' || p == 'paid_on_delivery' || m == 'paid';
  }

  static double _parseAmt(Object? v) {
    if (v is num) return v.toDouble();
    return double.tryParse('${v ?? ''}'.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0.0;
  }

  /// Resolves the customer's net self-paid amount.
  /// `transactionAmount`, `totalAmount`, and `finalAmount` are already net of
  /// `loyaltyCreditUsed`, so credit is subtracted only when falling back to gross totals.
  static double _extractSelfPaid(Map<String, dynamic> o, Map<String, dynamic> b) {
    final Object? netRaw =
        o['transactionAmount'] ?? o['totalAmount'] ?? o['finalAmount'] ?? b['transactionAmount'];
    if (netRaw != null) {
      return ((math.max(0.0, _parseAmt(netRaw))) * 100).roundToDouble() / 100.0;
    }
    final double gross = _parseAmt(b['totalPrice'] ?? o['subtotal']);
    final double disc = _parseAmt(o['discountAmount'] ?? b['discountAmount']);
    final double creditUsed = _parseAmt(o['loyaltyCreditUsed'] ?? b['loyaltyCreditUsed']);
    return ((math.max(0.0, gross - disc - creditUsed)) * 100).roundToDouble() / 100.0;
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

    DateTime parseDate(Object? v) {
      if (v is Timestamp) return v.toDate();
      if (v is String) return DateTime.tryParse(v) ?? DateTime.now();
      return DateTime.now();
    }

    final seenDocIds = <String>{};
    final seenOrderIds = <String>{};
    final live = <LoyaltyLiveOrder>[];

    for (final doc in _rawOrders) {
      if (doc.id == '--indexes--') continue;
      final data = doc.data();
      final oid = '${data['orderId'] ?? ''}'.trim();
      seenDocIds.add(doc.id);
      if (oid.isNotEmpty) seenOrderIds.add(oid);

      final status = '${data['status'] ?? 'pending'}'.trim();
      final norm = status.toLowerCase();
      if (norm.contains('cancel') || norm.contains('refund')) continue;
      if (syncedDocIds.contains(doc.id) || (oid.isNotEmpty && syncedOrderIds.contains(oid))) {
        continue;
      }

      final bd = data['bookingData'] is Map
          ? Map<String, dynamic>.from(data['bookingData'])
          : const <String, dynamic>{};
      final rawTotal = _parseAmt(
        data['transactionAmount'] ??
            data['totalAmount'] ??
            data['finalAmount'] ??
            bd['transactionAmount'] ??
            bd['totalPrice'],
      );
      final selfPaid = _extractSelfPaid(data, bd);

      final pStatus = '${data['paymentStatus'] ?? bd['paymentStatus'] ?? ''}'.trim();
      final pMethod = '${data['paymentMethod'] ?? bd['paymentMethod'] ?? ''}'.trim();
      final alreadyCounted = data['loyaltyCounted'] == true;
      final bool completed = _isCompletedStatus(status);
      final bool settled = completed && _isPaidStatus(pStatus, pMethod);

      // Completed & paid 100%-credit orders (£0 self-paid) or already-counted orders
      // must never linger in the active in-progress steps list.
      if ((settled && selfPaid <= 0) || (completed && alreadyCounted)) {
        continue;
      }

      // Auto-sync any delivered+paid order that hasn't been stamped into users/{uid}.loyalty yet!
      if (settled &&
          !alreadyCounted &&
          selfPaid > 0 &&
          !_syncingOrderDocIds.contains(doc.id)) {
        _syncingOrderDocIds.add(doc.id);
        unawaited(_syncQualifyingOrderInFirestore(doc.id));
      }

      final isEstimate = (bd['priceMode'] == 'estimate' ||
              (bd['selectedServices'] is List && (bd['selectedServices'] as List).isNotEmpty)) &&
          bd['itemsApproved'] != true &&
          data['itemsApproved'] != true &&
          rawTotal <= 0;

      live.add(LoyaltyLiveOrder(
        orderDocId: doc.id,
        orderId: oid.isNotEmpty ? oid : doc.id.substring(0, math.min(6, doc.id.length)).toUpperCase(),
        status: status,
        amount: selfPaid,
        isEstimate: isEstimate,
        createdAt: parseDate(data['createdAt']),
      ));
    }

    // Merge optimistic orders that haven't arrived in _rawOrders yet (0ms gap protection)
    final now = DateTime.now();
    final staleKeys = <String>[];
    for (final entry in _optimisticOrders.entries) {
      final opt = entry.value;
      final inFirestore = (opt.orderDocId.isNotEmpty && seenDocIds.contains(opt.orderDocId)) ||
          (opt.orderId.isNotEmpty && seenOrderIds.contains(opt.orderId)) ||
          (opt.orderDocId.isNotEmpty && syncedDocIds.contains(opt.orderDocId)) ||
          (opt.orderId.isNotEmpty && syncedOrderIds.contains(opt.orderId));
      if (inFirestore || now.difference(opt.createdAt).inMinutes > 5) {
        staleKeys.add(entry.key);
      } else {
        live.add(opt);
      }
    }
    for (final k in staleKeys) {
      _optimisticOrders.remove(k);
    }

    final newestFirst = List<LoyaltyLiveOrder>.from(live)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final oldestFirst = List<LoyaltyLiveOrder>.from(live)
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

    _inProgressOrders = newestFirst;
    _stampLiveOrders = oldestFirst;
  }

  /// Atomic client-side catch-up sync matching Admin/Driver LoyaltySyncService.
  Future<void> _syncQualifyingOrderInFirestore(String orderDocId) async {
    final db = FirebaseFirestore.instance;
    final orderRef = db.collection('orders').doc(orderDocId);
    try {
      await db.runTransaction((tx) async {
        final orderSnap = await tx.get(orderRef);
        if (!orderSnap.exists) return;
        final o = orderSnap.data() ?? {};
        if (o['loyaltyCounted'] == true) return;

        final userId = '${o['userId'] ?? ''}'.trim();
        if (userId.isEmpty || userId != _uid) return;

        final status = '${o['status'] ?? ''}';
        final b = (o['bookingData'] is Map)
            ? Map<String, dynamic>.from(o['bookingData'])
            : <String, dynamic>{};
        final pStatus = '${o['paymentStatus'] ?? b['paymentStatus'] ?? ''}';
        final pMethod = '${o['paymentMethod'] ?? b['paymentMethod'] ?? ''}';
        if (!_isCompletedStatus(status) || !_isPaidStatus(pStatus, pMethod)) return;

        final selfPaid = _extractSelfPaid(o, b);
        if (selfPaid <= 0) return;

        final userRef = db.collection('users').doc(userId);
        final userSnap = await tx.get(userRef);
        final uData = userSnap.data() ?? {};
        final loyalty = (uData['loyalty'] is Map)
            ? Map<String, dynamic>.from(uData['loyalty'])
            : <String, dynamic>{};

        final cardNo = '${loyalty['cardNumber'] ?? ''}'.isNotEmpty
            ? '${loyalty['cardNumber']}'
            : _cardNumberForUid(userId);
        final activeRound = (loyalty['activeRound'] as num?)?.toInt() ?? 1;
        double currentTotalPaid = (loyalty['currentTotalPaid'] as num?)?.toDouble() ?? 0.0;
        double availableCredit = (loyalty['availableCredit'] as num?)?.toDouble() ?? 0.0;
        double totalCreditEarned = (loyalty['totalCreditEarned'] as num?)?.toDouble() ?? 0.0;
        int lifetimeOrders = (loyalty['lifetimeQualifyingOrders'] as num?)?.toInt() ?? 0;

        final roundOrders = ((loyalty['currentRoundOrders'] as List?) ?? const [])
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();
        if (roundOrders.any((e) => e['orderDocId'] == orderDocId)) return;

        final rewardHistory = ((loyalty['rewardHistory'] as List?) ?? const [])
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();

        final nowIso = DateTime.now().toUtc().toIso8601String();
        final displayOrderId = '${o['orderId'] ?? orderDocId}';
        roundOrders.add({
          'orderDocId': orderDocId,
          'orderId': displayOrderId,
          'paidAmount': selfPaid,
          'dateIso': nowIso,
        });
        currentTotalPaid = ((currentTotalPaid + selfPaid) * 100).roundToDouble() / 100.0;
        lifetimeOrders += 1;

        if (roundOrders.length >= 5) {
          final rewardCredit = ((currentTotalPaid / 5.0) * 100).roundToDouble() / 100.0;
          final rewardRecord = {
            'round': activeRound,
            'unlockedAtIso': nowIso,
            'totalSpent': currentTotalPaid,
            'creditEarned': rewardCredit,
            'status': 'available',
            'orders': List<Map<String, dynamic>>.from(roundOrders),
          };
          rewardHistory.insert(0, rewardRecord);
          availableCredit = ((availableCredit + rewardCredit) * 100).roundToDouble() / 100.0;
          totalCreditEarned = ((totalCreditEarned + rewardCredit) * 100).roundToDouble() / 100.0;

          tx.set(
            userRef,
            {
              'loyalty': {
                'cardNumber': cardNo,
                'activeRound': activeRound + 1,
                'currentCount': 0,
                'currentTotalPaid': 0.0,
                'availableCredit': availableCredit,
                'totalCreditEarned': totalCreditEarned,
                'lifetimeQualifyingOrders': lifetimeOrders,
                'currentRoundOrders': <Map<String, dynamic>>[],
                'rewardHistory': rewardHistory,
                'lastUnlockedReward': rewardRecord,
                'updatedAt': FieldValue.serverTimestamp(),
              },
            },
            SetOptions(merge: true),
          );
        } else {
          tx.set(
            userRef,
            {
              'loyalty': {
                'cardNumber': cardNo,
                'activeRound': activeRound,
                'currentCount': roundOrders.length,
                'currentTotalPaid': currentTotalPaid,
                'availableCredit': availableCredit,
                'totalCreditEarned': totalCreditEarned,
                'lifetimeQualifyingOrders': lifetimeOrders,
                'currentRoundOrders': roundOrders,
                'rewardHistory': rewardHistory,
                if (loyalty['lastUnlockedReward'] != null)
                  'lastUnlockedReward': loyalty['lastUnlockedReward'],
                'updatedAt': FieldValue.serverTimestamp(),
              },
            },
            SetOptions(merge: true),
          );
        }

        tx.update(orderRef, {
          'loyaltyCounted': true,
          'loyaltyRound': activeRound,
          'loyaltyPaidAmount': selfPaid,
        });
      });
    } catch (e) {
      debugPrint('LoyaltyProvider auto-sync warning ($orderDocId): $e');
    } finally {
      _syncingOrderDocIds.remove(orderDocId);
    }
  }

  Future<void> markRewardCelebrated(int round) async {
    if (round > _celebratedRound) {
      _celebratedRound = round;
      notifyListeners();
      try {
        final prefs = _warmPrefs ?? await SharedPreferences.getInstance();
        _warmPrefs = prefs;
        await prefs.setInt('loyalty_celebrated_round', round);
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    if (identical(_activeInstance, this)) {
      _activeInstance = null;
    }
    _authSub?.cancel();
    _userSub?.cancel();
    _ordersSub?.cancel();
    super.dispose();
  }
}
