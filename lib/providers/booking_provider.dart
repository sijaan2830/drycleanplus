import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import '../models/booking_models.dart' as models;
import '../services/firestore_service.dart';
import 'loyalty_provider.dart';

class BookingProvider extends ChangeNotifier {
  static const String _pushServiceBaseUrl = 'https://dc-push-service.onrender.com';
  static const String _pushServiceApiKey = 'dc_push_2026_drycleanplus';

  final FirestoreService _firestoreService = FirestoreService();
  bool _warmedUpPushService = false;
  
  models.BookingData _bookingData = models.BookingData();
  List<models.Order> _orders = [];
  bool _isLoading = false;
  String? _selectedService;
  models.Order? _lastPlacedOrder;
  /// The order created most recently on this phone (shown on the confirmation page).
  models.Order? get lastPlacedOrder => _lastPlacedOrder;
  
  // User profile data
  models.Address? _userDefaultAddress;
  List<models.Address> _userAddresses = [];
  String _userFirstName = '';
  String _userLastName = '';
  String _userEmail = '';
  String _userPhone = '';
  int _userOrderCount = 0;
  List<String> _userUsedCoupons = [];
  
  // Stream subscriptions
  StreamSubscription? _addressesSubscription;
  StreamSubscription? _ordersSubscription;
  StreamSubscription? _userDataSubscription;
  StreamSubscription? _settingsSubscription;
  StreamSubscription<User?>? _authSubscription;
  String? _listeningUserId;

  BookingProvider() {
    _listenToAppSettings();
  }

  void _listenToAppSettings() {
    try {
      _settingsSubscription = FirebaseFirestore.instance.collection('settings').doc('app').snapshots().listen((snap) {
        if (snap.exists && snap.data() != null) {
          final data = snap.data()!;
          if (data.containsKey('serviceFeeEnabled')) {
            models.BookingData.serviceFeeEnabled = data['serviceFeeEnabled'] == true || data['serviceFeeEnabled']?.toString() == 'true';
          }
          if (data.containsKey('serviceFee')) {
            final sv = data['serviceFee'];
            models.BookingData.serviceFee = sv is num ? sv.toDouble() : (double.tryParse('$sv'.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 2.99);
          }
          if (data.containsKey('deliveryFeeEnabled')) {
            models.BookingData.deliveryFeeEnabled = data['deliveryFeeEnabled'] == true || data['deliveryFeeEnabled']?.toString() == 'true';
          }
          if (data.containsKey('deliveryFee')) {
            final dv = data['deliveryFee'];
            models.BookingData.deliveryFee = dv is num ? dv.toDouble() : (double.tryParse('$dv'.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0.0);
          }
          notifyListeners();
        }
      }, onError: (_) {});
    } catch (_) {}
  }

  models.BookingData get bookingData => _bookingData;
  List<models.Order> get orders => _orders;
  bool get isLoading => _isLoading;
  String? get selectedService => _selectedService;
  models.Address? get userDefaultAddress => _userDefaultAddress;
  List<models.Address> get userAddresses => _userAddresses;
  String get userFirstName => _userFirstName;
  String get userLastName => _userLastName;
  String get userEmail => _userEmail;
  String get userPhone => _userPhone;
  int get userOrderCount => _userOrderCount;
  
  // Generate formatted order ID: DC202600001, DC202600002, etc.
  Future<String> _generateOrderId() async {
    try {
      final currentYear = DateTime.now().year;
      final yearPrefix = 'DC${currentYear.toString().substring(2)}'; // DC2026
      
      // Get and increment order counter from Firestore
      final counterDoc = FirebaseFirestore.instance.collection('counters').doc('orders');
      
      // Use transaction to ensure atomic increment
      String orderId = '';
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final snapshot = await transaction.get(counterDoc);
        
        if (!snapshot.exists) {
          // Initialize counter if it doesn't exist
          transaction.set(counterDoc, {'currentNumber': 1});
          orderId = '$yearPrefix${1.toString().padLeft(6, '0')}';
        } else {
          final currentNumber = snapshot.get('currentNumber') as int;
          final nextNumber = currentNumber + 1;
          transaction.update(counterDoc, {'currentNumber': nextNumber});
          orderId = '$yearPrefix${nextNumber.toString().padLeft(6, '0')}';
        }
      });
      
      print('Generated order ID: $orderId');
      return orderId;
    } catch (e) {
      print('Error generating order ID: $e');
      // Fallback to timestamp-based ID
      final timestamp = DateTime.now().millisecondsSinceEpoch.toString();
      return 'DC$timestamp';
    }
  }

  // Service items mapped from ServicesData
  static const Map<String, List<models.ServiceItem>> _serviceItems = {
    'Dry Clean': [
      const models.ServiceItem(category: 'Dry Clean', itemType: 'Suit', price: '£8.95'),
      const models.ServiceItem(category: 'Dry Clean', itemType: 'Coat', price: '£7.95'),
      const models.ServiceItem(category: 'Dry Clean', itemType: 'Dress', price: '£5.95'),
      const models.ServiceItem(category: 'Dry Clean', itemType: 'Blouse', price: '£3.95'),
      const models.ServiceItem(category: 'Dry Clean', itemType: 'Shirt', price: '£3.45'),
      const models.ServiceItem(category: 'Dry Clean', itemType: 'Trousers', price: '£4.45'),
      const models.ServiceItem(category: 'Dry Clean', itemType: 'Skirt', price: '£3.95'),
      const models.ServiceItem(category: 'Dry Clean', itemType: 'Jacket', price: '£5.95'),
    ],
    'Duvets & Bedding': [
      const models.ServiceItem(category: 'Duvets & Bedding', itemType: 'Single Duvet', price: '£11.95'),
      const models.ServiceItem(category: 'Duvets & Bedding', itemType: 'Double Duvet', price: '£15.95'),
      const models.ServiceItem(category: 'Duvets & Bedding', itemType: 'King Duvet', price: '£19.95'),
      const models.ServiceItem(category: 'Duvets & Bedding', itemType: 'Super King Duvet', price: '£24.95'),
      const models.ServiceItem(category: 'Duvets & Bedding', itemType: 'Pillows', price: '£6.95'),
      const models.ServiceItem(category: 'Duvets & Bedding', itemType: 'Bedspread', price: '£12.95'),
    ],
    'Household Items': [
      const models.ServiceItem(category: 'Household Items', itemType: 'Curtains', price: '£15.95'),
      const models.ServiceItem(category: 'Household Items', itemType: 'Tablecloth', price: '£8.95'),
      const models.ServiceItem(category: 'Household Items', itemType: 'Small Rug', price: '£15.95'),
      const models.ServiceItem(category: 'Household Items', itemType: 'Large Rug', price: '£25.95'),
      const models.ServiceItem(category: 'Household Items', itemType: 'Throw', price: '£9.95'),
    ],
    'Laundry & Ironing': [
      const models.ServiceItem(category: 'Laundry & Ironing', itemType: 'T-Shirt', price: '£1.95'),
      const models.ServiceItem(category: 'Laundry & Ironing', itemType: 'Shirt', price: '£2.45'),
      const models.ServiceItem(category: 'Laundry & Ironing', itemType: 'Trousers', price: '£3.45'),
      const models.ServiceItem(category: 'Laundry & Ironing', itemType: 'Jeans', price: '£3.95'),
      const models.ServiceItem(category: 'Laundry & Ironing', itemType: 'Dress', price: '£5.95'),
      const models.ServiceItem(category: 'Laundry & Ironing', itemType: 'Jacket', price: '£4.95'),
      const models.ServiceItem(category: 'Laundry & Ironing', itemType: 'Bed Sheets', price: '£4.95'),
    ],
  };

  static const List<String> _collectionTimeSlots = [
    '12:00 PM - 5:00 PM',
    '6:00 PM - 10:00 PM',
  ];

  static const List<String> _deliveryTimeSlots = [
    '12:00 PM - 5:00 PM',
    '6:00 PM - 10:00 PM',
  ];

  List<models.ServiceItem> getServiceItems(String serviceType) {
    return _serviceItems[serviceType] ?? [];
  }

  List<String> getCollectionTimeSlots() {
    return _collectionTimeSlots;
  }

  List<String> getDeliveryTimeSlots() {
    return _deliveryTimeSlots;
  }

  void setSelectedService(String service) {
    _selectedService = service;
    notifyListeners();
  }

  void updateBookingData(models.BookingData newData) {
    _bookingData = newData;
    notifyListeners();
  }

  // ==================== FIRESTORE REAL-TIME LISTENERS ====================

  /// Initialize real-time listeners for user data
  void initializeListeners() {
    if (!_warmedUpPushService) {
      _warmedUpPushService = true;
      unawaited(_warmUpPushService());
    }
    _authSubscription ??= FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user?.uid != _listeningUserId) {
        _bindUserStreams();
      }
    });
    _bindUserStreams();
  }

  Future<void> _warmUpPushService() async {
    try {
      await http
          .get(Uri.parse('$_pushServiceBaseUrl/health'))
          .timeout(const Duration(seconds: 12));
    } catch (_) {}
  }

  void _bindUserStreams() {
    final prevUid = _listeningUserId;
    _listeningUserId = _firestoreService.userId;

    // Cancel existing subscriptions to prevent duplicates
    _addressesSubscription?.cancel();
    _ordersSubscription?.cancel();
    _userDataSubscription?.cancel();

    // Reset profile & order caches whenever switching/clearing user session.
    // Clear in-progress booking draft whenever leaving a previous signed-in account
    // so one account's name/address/orders never bleed into another.
    if (prevUid != null && prevUid != _listeningUserId) {
      _bookingData = models.BookingData();
      _selectedService = null;
    }
    _lastPlacedOrder = null;
    _userAddresses = [];
    _userDefaultAddress = null;
    _orders = [];
    _userFirstName = '';
    _userLastName = '';
    _userEmail = '';
    _userPhone = '';
    _userOrderCount = 0;
    _userUsedCoupons = [];
    notifyListeners();

    if (_listeningUserId == null || _listeningUserId!.isEmpty) {
      return;
    }
    
    // Listen to user addresses
    _addressesSubscription = _firestoreService.getAddressesStream().listen(
      (snapshot) {
        _userAddresses = snapshot.docs.map((doc) {
          final data = doc.data() as Map<String, dynamic>;
          return models.Address.fromJson({...data, 'id': doc.id});
        }).toList();
        
        // Sort addresses: default first, then by id (as fallback)
        _userAddresses.sort((a, b) {
          if (a.isDefault && !b.isDefault) return -1;
          if (!a.isDefault && b.isDefault) return 1;
          return b.id.compareTo(a.id);
        });
        
        // Set default address
        _userDefaultAddress = _userAddresses.firstWhere(
          (a) => a.isDefault,
          orElse: () => _userAddresses.isNotEmpty ? _userAddresses.first : models.Address(
            id: '',
            line1: '',
            city: '',
            postalCode: '',
          ),
        );
        
        // Update booking data with user addresses without overwriting an active selection
        if (_userAddresses.isNotEmpty) {
          _bookingData = _bookingData.copyWith(
            addresses: _userAddresses,
            selectedAddress: _bookingData.selectedAddress ?? _userDefaultAddress,
          );
        }
        
        notifyListeners();
      },
      onError: (error) {
        print('Error listening to addresses: $error');
      },
    );

    // Listen to user orders
    _ordersSubscription = _firestoreService.getOrdersStream().listen(
      (snapshot) {
        final parsed = <models.Order>[];
        for (final doc in snapshot.docs) {
          try {
            final data = doc.data() as Map<String, dynamic>;
            parsed.add(models.Order.fromJson({...data, 'id': doc.id}));
          } catch (e) {
            print('Skipping order ${doc.id} that could not be read: $e');
          }
        }
        _orders = parsed;
        
        // Remove duplicates by ID
        final uniqueOrders = <String, models.Order>{};
        for (final order in _orders) {
          uniqueOrders[order.id] = order;
        }
        _orders = uniqueOrders.values.toList();
        
        // Sort orders by createdAt descending (now done in Dart since we removed orderBy from Firestore)
        _orders.sort((a, b) {
          final aDate = a.createdAt;
          final bDate = b.createdAt;
          return bDate.compareTo(aDate);
        });
        
        notifyListeners();
      },
      onError: (error) {
        print('Error listening to orders: $error');
      },
    );

    // Listen to user data (contact info, order count)
    _userDataSubscription = _firestoreService.getUserDataStream().listen(
      (snapshot) {
        if (snapshot.exists) {
          final data = snapshot.data() as Map<String, dynamic>?;
          if (data != null) {
            _userFirstName = data['firstName'] ?? '';
            _userLastName = data['lastName'] ?? '';
            _userEmail = data['email'] ?? '';
            _userPhone = data['phone'] ?? '';
            _userOrderCount = (data['orderCount'] as int?) ?? 0;
            _userUsedCoupons = data['usedCoupons'] != null 
                ? List<String>.from(data['usedCoupons'])
                : [];
            
            // Update booking data only for missing contact fields so checkout edits are preserved
            if (_userFirstName.isNotEmpty || _userEmail.isNotEmpty) {
              final keepEntered = _bookingData.firstName.trim().isNotEmpty &&
                  _bookingData.phone.trim().isNotEmpty;
              _bookingData = _bookingData.copyWith(
                firstName: keepEntered ? _bookingData.firstName : _userFirstName,
                lastName: keepEntered ? _bookingData.lastName : _userLastName,
                email: _bookingData.email.trim().isNotEmpty ? _bookingData.email : _userEmail,
                phone: keepEntered ? _bookingData.phone : _userPhone,
              );
            }
            
            notifyListeners();
          }
        }
      },
      onError: (error) {
        print('Error listening to user data: $error');
      },
    );
  }

  /// Dispose all stream subscriptions
  @override
  void dispose() {
    _authSubscription?.cancel();
    _addressesSubscription?.cancel();
    _ordersSubscription?.cancel();
    _userDataSubscription?.cancel();
    _settingsSubscription?.cancel();
    super.dispose();
  }

  // ==================== ADDRESS OPERATIONS ====================

  /// Add address to Firestore
  Future<void> addAddress(models.Address address) async {
    try {
      // Convert Address to map to avoid type issues
      final addressMap = address.toJson();
      final addressId = await _firestoreService.addAddress(addressMap);
      if (addressId != null) {
        // The stream will automatically update _userAddresses
        print('Address added successfully: $addressId');
      }
    } catch (e) {
      print('Error adding address: $e');
    }
  }

  /// Update address in Firestore
  Future<void> updateAddress(models.Address address) async {
    try {
      // Convert Address to map to avoid type issues
      final addressMap = address.toJson();
      await _firestoreService.updateAddress(addressMap);
      print('Address updated successfully');
    } catch (e) {
      print('Error updating address: $e');
    }
  }

  /// Delete address from Firestore
  Future<void> removeAddress(String addressId) async {
    try {
      await _firestoreService.deleteAddress(addressId);
      
      // If the removed address was selected, clear the selection
      if (_bookingData.selectedAddress?.id == addressId) {
        _bookingData = _bookingData.copyWith(selectedAddress: null);
      }
      
      print('Address deleted successfully');
    } catch (e) {
      print('Error deleting address: $e');
    }
  }

  void selectAddress(models.Address address) {
    _bookingData = _bookingData.copyWith(selectedAddress: address);
    notifyListeners();
  }

  void selectDeliveryAddress(models.Address address) {
    _bookingData = _bookingData.copyWith(deliveryAddress: address);
    notifyListeners();
  }

  // User profile methods
  void setUserDefaultAddress(models.Address address) {
    _userDefaultAddress = address;
    selectAddress(address);
    notifyListeners();
  }

  void clearUserDefaultAddress() {
    _userDefaultAddress = null;
    notifyListeners();
  }

  bool get hasUserDefaultAddress => _userDefaultAddress != null;
  
  /// Check if user has complete contact info
  bool get hasUserContactInfo => _userFirstName.isNotEmpty && _userLastName.isNotEmpty && _userPhone.isNotEmpty;

  // ==================== CONTACT INFO OPERATIONS ====================

  /// Update contact info in Firestore
  Future<void> updateContactInfoInFirestore({
    String? firstName,
    String? lastName,
    String? email,
    String? phone,
  }) async {
    try {
      await _firestoreService.updateUserContactInfo(
        firstName: firstName ?? _userFirstName,
        lastName: lastName ?? _userLastName,
        email: email ?? _userEmail,
        phone: phone ?? _userPhone,
      );
      
      // Update local state
      _userFirstName = firstName ?? _userFirstName;
      _userLastName = lastName ?? _userLastName;
      _userEmail = email ?? _userEmail;
      _userPhone = phone ?? _userPhone;
      
      notifyListeners();
      print('Contact info updated successfully');
    } catch (e) {
      print('Error updating contact info: $e');
    }
  }

  void updateContactInfo({
    String? firstName,
    String? lastName,
    String? email,
    String? phone,
    String? specialInstructions,
    String? customerType,
    String? companyName,
  }) {
    _bookingData = _bookingData.copyWith(
      firstName: firstName ?? _bookingData.firstName,
      lastName: lastName ?? _bookingData.lastName,
      email: email ?? _bookingData.email,
      phone: phone ?? _bookingData.phone,
      specialInstructions: specialInstructions ?? _bookingData.specialInstructions,
      customerType: customerType ?? _bookingData.customerType,
      companyName: companyName ?? _bookingData.companyName,
    );
    notifyListeners();
  }

  // ==================== SERVICE ITEMS ====================

  void addServiceItem(models.ServiceItem item) {
    final updatedItems = Map<String, models.ServiceItem>.from(_bookingData.selectedItems);
    updatedItems[item.uniqueKey] = item;
    
    _bookingData = _bookingData.copyWith(
      selectedItems: updatedItems,
      totalPrice: _bookingData.subtotal,
    );
    notifyListeners();
  }

  void setServiceItemQuantity(models.ServiceItem item, int quantity) {
    final updatedItems = Map<String, models.ServiceItem>.from(_bookingData.selectedItems);
    updatedItems.removeWhere((k, v) => v.category == item.category && v.itemType == item.itemType);
    if (quantity > 0) {
      for (int i = 0; i < quantity; i++) {
        updatedItems['${item.uniqueKey}_$i'] = item;
      }
    }
    _bookingData = _bookingData.copyWith(
      selectedItems: updatedItems,
      totalPrice: _bookingData.subtotal,
    );
    notifyListeners();
  }

  void removeServiceItem(String itemKey) {
    final updatedItems = Map<String, models.ServiceItem>.from(_bookingData.selectedItems);
    updatedItems.remove(itemKey);
    
    _bookingData = _bookingData.copyWith(
      selectedItems: updatedItems,
      totalPrice: _bookingData.subtotal,
    );
    notifyListeners();
  }

  void updateServiceItemQuantity(String itemKey, int quantity) {
    if (quantity <= 0) {
      removeServiceItem(itemKey);
      return;
    }
    
    final item = _bookingData.selectedItems[itemKey];
    if (item != null) {
      final updatedItems = Map<String, models.ServiceItem>.from(_bookingData.selectedItems);
      notifyListeners();
    }
  }

  // ==================== DATE/TIME ====================

  void setCollectionDateTime(String date, String time) {
    _bookingData = _bookingData.copyWith(
      collectionDate: date,
      collectionTime: time,
    );
    notifyListeners();
    
    // Save to Firestore
    _firestoreService.saveTimeSlotSelection(
      collectionDate: date,
      collectionTime: time,
      deliveryDate: _bookingData.deliveryDate ?? '',
      deliveryTime: _bookingData.deliveryTime ?? '',
      collectionMethod: _bookingData.collectionMethod ?? '',
      deliveryMethod: _bookingData.deliveryMethod ?? '',
      instructions: _bookingData.instructions ?? '',
    );
  }

  void setDeliveryDateTime(String date, String time) {
    _bookingData = _bookingData.copyWith(
      deliveryDate: date,
      deliveryTime: time,
    );
    notifyListeners();
    
    // Save to Firestore
    _firestoreService.saveTimeSlotSelection(
      collectionDate: _bookingData.collectionDate ?? '',
      collectionTime: _bookingData.collectionTime ?? '',
      deliveryDate: date,
      deliveryTime: time,
      collectionMethod: _bookingData.collectionMethod ?? '',
      deliveryMethod: _bookingData.deliveryMethod ?? '',
      instructions: _bookingData.instructions ?? '',
    );
  }

  void acceptTerms(bool accepted) {
    _bookingData = _bookingData.copyWith(acceptedTerms: accepted);
    notifyListeners();
  }

  void setCollectionMethod(String method) {
    _bookingData = _bookingData.copyWith(collectionMethod: method);
    notifyListeners();
    
    // Save to Firestore
    _firestoreService.saveTimeSlotSelection(
      collectionDate: _bookingData.collectionDate ?? '',
      collectionTime: _bookingData.collectionTime ?? '',
      deliveryDate: _bookingData.deliveryDate ?? '',
      deliveryTime: _bookingData.deliveryTime ?? '',
      collectionMethod: method,
      deliveryMethod: _bookingData.deliveryMethod ?? '',
      instructions: _bookingData.instructions ?? '',
    );
  }

  void setDeliveryMethod(String method) {
    _bookingData = _bookingData.copyWith(deliveryMethod: method);
    notifyListeners();
    
    // Save to Firestore
    _firestoreService.saveTimeSlotSelection(
      collectionDate: _bookingData.collectionDate ?? '',
      collectionTime: _bookingData.collectionTime ?? '',
      deliveryDate: _bookingData.deliveryDate ?? '',
      deliveryTime: _bookingData.deliveryTime ?? '',
      collectionMethod: _bookingData.collectionMethod ?? '',
      deliveryMethod: method,
      instructions: _bookingData.instructions ?? '',
    );
  }

  // ---- Laundryheap-style booking: pick services, the facility counts the bag ----
  void toggleBagService(String service) {
    final list = List<String>.from(_bookingData.selectedServices);
    list.contains(service) ? list.remove(service) : list.add(service);
    final req = Map<String, String>.from(_bookingData.serviceRequests);
    if (!list.contains(service)) req.remove(service);
    _bookingData = _bookingData.copyWith(selectedServices: list, serviceRequests: req);
    notifyListeners();
  }

  void setServiceRequest(String service, String text) {
    final req = Map<String, String>.from(_bookingData.serviceRequests);
    text.trim().isEmpty ? req.remove(service) : req[service] = text.trim();
    _bookingData = _bookingData.copyWith(serviceRequests: req);
    notifyListeners();
  }

  void setTip(double amount) {
    _bookingData = _bookingData.copyWith(tipAmount: amount);
    notifyListeners();
  }

  void setRepeatOrder(bool value) {
    _bookingData = _bookingData.copyWith(repeatOrder: value);
    notifyListeners();
  }

  void setInstructions(String instructions) {
    _bookingData = _bookingData.copyWith(instructions: instructions);
    notifyListeners();
    
    // Save to Firestore
    _firestoreService.saveTimeSlotSelection(
      collectionDate: _bookingData.collectionDate ?? '',
      collectionTime: _bookingData.collectionTime ?? '',
      deliveryDate: _bookingData.deliveryDate ?? '',
      deliveryTime: _bookingData.deliveryTime ?? '',
      collectionMethod: _bookingData.collectionMethod ?? '',
      deliveryMethod: _bookingData.deliveryMethod ?? '',
      instructions: instructions,
    );
  }

  void setPrepaidPackName(String prepaidPackName) {
    _bookingData = _bookingData.copyWith(prepaidPackName: prepaidPackName);
    notifyListeners();
  }

  void setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  /// Load last time slot selection from Firestore
  Future<void> loadLastTimeSlotSelection() async {
    try {
      final lastSelection = await _firestoreService.getLastTimeSlotSelection();
      if (lastSelection != null) {
        _bookingData = _bookingData.copyWith(
          collectionDate: lastSelection['collectionDate'] ?? '',
          collectionTime: lastSelection['collectionTime'] ?? '',
          deliveryDate: lastSelection['deliveryDate'] ?? '',
          deliveryTime: lastSelection['deliveryTime'] ?? '',
          collectionMethod: lastSelection['collectionMethod'] ?? '',
          deliveryMethod: lastSelection['deliveryMethod'] ?? '',
          instructions: lastSelection['instructions'] ?? '',
        );
        notifyListeners();
      }
    } catch (e) {
      print('Error loading last time slot selection: $e');
    }
  }

  // ==================== ORDER OPERATIONS ====================

  bool _creatingOrder = false;

  /// Create order and save to Firestore.
  ///
  /// [paymentMethod]: 'sumup' (paid online via SumUp link) or 'cod'
  /// (pay on delivery). [paymentStatus]: 'paid_unverified' | 'pay_on_delivery'.
  Future<models.Order> createOrder({
    String paymentMethod = 'cod',
    String paymentStatus = 'pay_on_delivery',
    double loyaltyCreditToUse = 0.0,
    bool loyaltyCreditRequested = false,
  }) async {
    // Guard against double taps / duplicate success callbacks.
    if (_creatingOrder) {
      throw Exception('Order is already being created');
    }
    _creatingOrder = true;
    setLoading(true);

    try {
      if (_listeningUserId != _firestoreService.userId) {
        _bindUserStreams();
      }
      final orderId = await _generateOrderId();
      final isPrepaidPack = _selectedService == 'Prepaid Pack';
      final prepaidPackName = _bookingData.prepaidPackName ?? '';
      
      // Ensure selectedServices is populated from _selectedService if items were not individually added
      List<String> servicesList = List<String>.from(_bookingData.selectedServices);
      if (servicesList.isEmpty && _selectedService != null && _selectedService!.isNotEmpty && _selectedService != 'All Services') {
        servicesList.add(_selectedService!);
      }

      // Resolve best non-empty email so Apple Sign-In / Google Sign-In receipts & PDF invoices always deliver.
      final authUser = FirebaseAuth.instance.currentUser;
      final providerEmail = authUser?.providerData
              .map((p) => (p.email ?? '').trim())
              .firstWhere((e) => e.contains('@'), orElse: () => '') ??
          '';
      final resolvedEmail = [
        _bookingData.email.trim(),
        _userEmail.trim(),
        (authUser?.email ?? '').trim(),
        providerEmail,
      ].firstWhere((e) => e.contains('@'), orElse: () => '');

      // Total = items - discount + service fee + delivery fee - loyalty credit (no tax).
      final orderData = _bookingData.copyWith(
        paymentMethod: paymentMethod,
        paymentStatus: paymentStatus,
        selectedServices: servicesList,
        email: resolvedEmail,
        loyaltyCreditUsed: loyaltyCreditToUse,
        loyaltyCreditRequested: loyaltyCreditRequested,
      );
      final totalAmount = orderData.totalAmount;

      // Create order with temporary ID - will be updated with Firestore ID
      final order = models.Order(
        id: '', // Will be set by Firestore
        orderId: orderId,
        bookingData: orderData,
        type: isPrepaidPack ? 'prepaid_pack' : (orderData.selectedItems.isEmpty ? 'quick_bag' : 'regular'),
        status: 'pending',
        createdAt: DateTime.now(),
        transactionAmount: totalAmount,
        paymentMethod: paymentMethod,
      );
      
      final usedDiscountCode = _bookingData.discountCode;
      
      print('=== BookingProvider: Creating order with ID: $orderId ===');
      print('=== BookingProvider: Order data: ${order.toJson()} ===');
      
      // Save to Firestore - convert order to JSON
      final firestoreOrderId = await _firestoreService.createOrder(order.toJson());
      
      if (firestoreOrderId != null) {
        print('=== BookingProvider: Order created in Firestore with ID: $firestoreOrderId ===');

        // Instant 0ms loyalty card step fill before any secondary async calls
        LoyaltyProvider.notifyOrderPlaced(
          orderDocId: firestoreOrderId,
          orderId: orderId,
          selfPaidAmount: totalAmount < 0 ? 0.0 : totalAmount,
          isEstimate: !isPrepaidPack && orderData.selectedItems.isEmpty && totalAmount <= 0,
          loyaltyCreditUsed: loyaltyCreditToUse,
        );
        
        // Update time slot booking counts
        await _updateTimeSlotBookings();
        
        // Atomically deduct loyalty credit used for this order (if any)
        if (loyaltyCreditToUse > 0) {
          final userId = _firestoreService.userId;
          if (userId != null) {
            try {
              final userRef = FirebaseFirestore.instance.collection('users').doc(userId);
              await FirebaseFirestore.instance.runTransaction((tx) async {
                final snap = await tx.get(userRef);
                final l = snap.data()?['loyalty'];
                if (l is Map) {
                  final avail = (l['availableCredit'] as num?)?.toDouble() ?? 0.0;
                  final next = (((avail - loyaltyCreditToUse).clamp(0.0, double.infinity)) * 100).roundToDouble() / 100.0;
                  tx.set(userRef, {
                    'loyalty': {
                      ...Map<String, dynamic>.from(l),
                      'availableCredit': next,
                      'updatedAt': FieldValue.serverTimestamp(),
                    }
                  }, SetOptions(merge: true));
                }
              });
            } catch (e) {
              debugPrint('Non-fatal loyalty credit deduction error: $e');
            }
          }
        }

        // Mark coupon as used if one was applied
        if (usedDiscountCode != null && usedDiscountCode.isNotEmpty) {
          final userId = _firestoreService.userId;
          if (userId != null) {
            try {
              await FirebaseFirestore.instance.collection('users').doc(userId).set({
                'usedCoupons': FieldValue.arrayUnion([usedDiscountCode]),
                'updatedAt': FieldValue.serverTimestamp(),
              }, SetOptions(merge: true));
              if (!_userUsedCoupons.contains(usedDiscountCode)) {
                _userUsedCoupons.add(usedDiscountCode);
              }
            } catch (e) {
              debugPrint('Non-fatal coupon mark error: $e');
            }
          }
        }
        
        // Update order count
        _userOrderCount++;
        
        // The stream listener will automatically add the new order to _orders
        // No need to add manually - this ensures real-time sync works properly
        notifyListeners();
        
        // Reset booking data for next order
        _bookingData = models.BookingData();
        _selectedService = null;
        
        // Return order with Firestore ID (and remember it for the confirmation page)
        _lastPlacedOrder = order.copyWith(id: firestoreOrderId);
        notifyListeners();

        // Dispatch confirmation email + in-app notification non-blockingly in background
        unawaited(_dispatchOrderCreatedAlerts(
          firestoreOrderId: firestoreOrderId,
          createdOrder: _lastPlacedOrder!,
          resolvedEmail: resolvedEmail,
          userId: _firestoreService.userId,
        ));

        return _lastPlacedOrder!;
      } else {
        throw Exception('Failed to create order in Firestore');
      }
    } finally {
      _creatingOrder = false;
      setLoading(false);
    }
  }

  Future<void> _dispatchOrderCreatedAlerts({
    required String firestoreOrderId,
    required models.Order createdOrder,
    required String resolvedEmail,
    required String? userId,
  }) async {
    final uid = (userId ?? '').trim();
    final hasValidUid = uid.isNotEmpty && uid != 'website_guest' && uid != 'dummy';

    if (hasValidUid) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('notifications')
            .add({
          'title': 'Order received',
          'body': 'Booking #${createdOrder.orderId} received. We will confirm your collection shortly.',
          'type': 'order_received',
          'orderId': createdOrder.orderId,
          'orderDocId': firestoreOrderId,
          'read': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        debugPrint('Non-fatal order inbox notification error: $e');
      }
    }

    final cleanEmail = resolvedEmail.trim();
    if (!cleanEmail.contains('@') && !hasValidUid) return;

    try {
      final orderPayload = <String, dynamic>{
        ...createdOrder.toJson(),
        'id': firestoreOrderId,
        if (hasValidUid) 'userId': uid,
        if (cleanEmail.contains('@')) 'email': cleanEmail,
      };
      final res = await http
          .post(
            Uri.parse('$_pushServiceBaseUrl/api/send-email'),
            headers: {
              'Content-Type': 'application/json',
              'x-api-key': _pushServiceApiKey,
            },
            body: jsonEncode({
              'type': 'order_confirmed',
              if (cleanEmail.contains('@')) 'recipientEmail': cleanEmail,
              'order': orderPayload,
            }),
          )
          .timeout(const Duration(seconds: 60));
      debugPrint('Order confirmation email status: ${res.statusCode}');
    } catch (e) {
      debugPrint('Non-fatal order confirmation email error: $e');
    }
  }

  /// Update time slot bookings when order is created
  Future<void> _updateTimeSlotBookings() async {
    try {
      // Update collection time slot
      if (_bookingData.hasCollectionDateTime) {
        final collectionDay = _getDayId(_bookingData.collectionDate ?? '');
        final collectionTime = _bookingData.collectionTime ?? '';
        final collectionSlotId = _findSlotId(collectionDay, collectionTime);
        
        if (collectionSlotId != null) {
          await _firestoreService.updateCollectionTimeSlotBookingCount(
            collectionDay,
            collectionSlotId,
            1, // Increment by 1 for new booking
          );
        }
      }
      
      // Update delivery time slot
      if (_bookingData.hasDeliveryDateTime) {
        final deliveryDay = _getDayId(_bookingData.deliveryDate ?? '');
        final deliveryTime = _bookingData.deliveryTime ?? '';
        final deliverySlotId = _findSlotId(deliveryDay, deliveryTime);
        
        if (deliverySlotId != null) {
          await _firestoreService.updateDeliveryTimeSlotBookingCount(
            deliveryDay,
            deliverySlotId,
            1, // Increment by 1 for new booking
          );
        }
      }
    } catch (e) {
      print('Error updating time slot bookings: $e');
    }
  }

  /// Helper method to get day ID from day name
  String _getDayId(String dayName) {
    final dayMap = {
      'Monday': 'monday',
      'Tuesday': 'tuesday',
      'Wednesday': 'wednesday',
      'Thursday': 'thursday',
      'Friday': 'friday',
      'Saturday': 'saturday',
      'Sunday': 'sunday',
    };
    return dayMap[dayName] ?? dayName.toLowerCase();
  }

  /// Helper method to find slot ID from time range
  String? _findSlotId(String dayId, String timeRange) {
    // Extract start time from time range (e.g., "08:00 - 09:00" -> "08:00")
    final startTime = timeRange.split(' - ')[0].trim();
    return 'slot_${_getSlotNumber(startTime)}';
  }

  /// Helper method to get slot number from start time
  int _getSlotNumber(String startTime) {
    final timeMap = {
      '12:00': 1,
      '12:00 PM': 1,
      '18:00': 2,
      '6:00 PM': 2,
      '06:00 PM': 2,
      '08:00': 1,
      '09:00': 2,
      '10:00': 3,
      '11:00': 4,
      '14:00': 5,
      '15:00': 6,
      '16:00': 7,
    };
    return timeMap[startTime] ?? 1;
  }

  /// Update order status in Firestore
  Future<void> updateOrderStatus(String orderId, String newStatus) async {
    try {
      await _firestoreService.updateOrderStatus(orderId, newStatus);
      
      // Update local state
      final index = _orders.indexWhere((order) => order.id == orderId);
      if (index != -1) {
        final now = DateTime.now();
        final normalizedStatus = newStatus.toLowerCase();
        final isCompleted = normalizedStatus == 'delivered' || normalizedStatus == 'completed';
        
        _orders[index] = _orders[index].copyWith(
          status: newStatus,
          updatedAt: now,
          deliveredAt: isCompleted ? now : _orders[index].deliveredAt,
        );
        notifyListeners();
      }
      
      print('Order status updated: $orderId -> $newStatus');
    } catch (e) {
      print('Error updating order status: $e');
    }
  }

  void clearBookingData() {
    _bookingData = models.BookingData();
    _selectedService = null;
    _lastPlacedOrder = null;
    notifyListeners();
  }

  // ==================== COUPON OPERATIONS ====================

  Future<Map<String, dynamic>> applyCoupon(String code) async {
    if (code.trim().isEmpty) {
      return {'success': false, 'message': 'Please enter a coupon code'};
    }

    try {
      setLoading(true);
      final upperCode = code.trim().toUpperCase();
      
      final querySnapshot = await FirebaseFirestore.instance
          .collection('offers')
          .where('discountCode', isEqualTo: upperCode)
          .where('isActive', isEqualTo: true)
          .get();

      // Check if user has already used this coupon (Layer 1: Profile State)
      if (_userUsedCoupons.contains(upperCode)) {
        setLoading(false);
        return {'success': false, 'message': 'You have already used this coupon code.'};
      }

      // Check if user has already used this coupon (Layer 2: Order History Query)
      final userId = _firestoreService.userId;
      if (userId != null) {
        final previousOrders = await FirebaseFirestore.instance
            .collection('orders')
            .where('userId', isEqualTo: userId)
            .where('discountCode', isEqualTo: upperCode)
            .limit(1)
            .get();
            
        if (previousOrders.docs.isNotEmpty) {
          setLoading(false);
          // Sync the local state if it was missing
          if (!_userUsedCoupons.contains(upperCode)) {
            _userUsedCoupons.add(upperCode);
          }
          return {'success': false, 'message': 'You have already used this coupon code.'};
        }
      }

      if (querySnapshot.docs.isEmpty) {
        setLoading(false);
        return {'success': false, 'message': 'Invalid or inactive coupon code'};
      }

      final offerData = querySnapshot.docs.first.data();
      final expiryDate = offerData['expiryDate'] as Timestamp?;
      
      if (expiryDate != null && expiryDate.toDate().isBefore(DateTime.now())) {
        setLoading(false);
        return {'success': false, 'message': 'This coupon code has expired'};
      }

      final double discountValue = (offerData['discountValue'] as num?)?.toDouble() ?? 0.0;
      final String discountType = offerData['discountType'] as String? ?? 'percentage';
      
      double calculatedDiscount = 0.0;
      final currentSubtotal = _bookingData.subtotal;

      if (discountType == 'percentage') {
        calculatedDiscount = currentSubtotal * (discountValue / 100);
      } else {
        calculatedDiscount = discountValue;
      }

      _bookingData = _bookingData.copyWith(
        discountCode: upperCode,
        discountAmount: calculatedDiscount,
      );
      
      setLoading(false);
      notifyListeners();
      return {
        'success': true, 
        'message': 'Coupon applied successfully!',
        'discount': calculatedDiscount
      };
    } catch (e) {
      setLoading(false);
      print('Error applying coupon: $e');
      return {'success': false, 'message': 'An error occurred. Please try again.'};
    }
  }

  void removeCoupon() {
    _bookingData = _bookingData.copyWith(
      discountCode: null,
      discountAmount: 0.0,
    );
    notifyListeners();
  }

  // ==================== VALIDATION ====================

  String? validateAddress() {
    if (!_bookingData.hasSelectedAddress) {
      return 'Please select a collection address';
    }
    return null;
  }

  String? validateDateTime() {
    if (!_bookingData.hasCollectionDateTime) {
      return 'Please select collection date and time';
    }
    if (!_bookingData.hasDeliveryDateTime) {
      return 'Please select delivery date and time';
    }
    return null;
  }

  String? validateContactInfo() {
    if (_bookingData.firstName.isEmpty) {
      return 'Please enter your first name';
    }
    if (_bookingData.email.isEmpty) {
      return 'Please enter your email';
    }
    if (_bookingData.phone.isEmpty) {
      return 'Please enter your phone number';
    }
    if (!_bookingData.acceptedTerms) {
      return 'Please accept the terms and conditions';
    }
    return null;
  }

  bool get canProceedToPayment {
    return _bookingData.isReadyForPayment;
  }

  // Firestore service getter
  FirestoreService get firestoreService => _firestoreService;
}
