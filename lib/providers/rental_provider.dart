import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/vehicle.dart';

class RentalProvider extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final List<Vehicle> _cart = [];
  bool _isLoading = false;

  DateTime? _homeStartDate;
  DateTime? _homeEndDate;

  List<Vehicle> get cart => List.unmodifiable(_cart);
  bool get isLoading => _isLoading;

  DateTime? get homeStartDate => _homeStartDate;
  DateTime? get homeEndDate => _homeEndDate;

  void setHomeRentalDates({
    required DateTime? startDate,
    required DateTime? endDate,
  }) {
    _homeStartDate = startDate;
    _homeEndDate = endDate;
    notifyListeners();
  }

  void addToCart(Vehicle car) {
    _cart.add(car);
    notifyListeners();
  }

  void removeFromCart(Vehicle car) {
    _cart.remove(car);
    notifyListeners();
  }

  void clearCart() {
    _cart.clear();
    notifyListeners();
  }

  Future<void> kirimNotifikasi({
    required String userId,
    required String title,
    required String message,
    String type = 'order', // pilihan: 'order', 'payment_verified', 'schedule'
    String? orderId,
  }) async {
    await _firestore.collection('notifications').add({
      'userId': userId,
      'title': title,
      'message': message,
      'type': type,
      'isRead': false,
      'orderId': orderId,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> checkout() async {
    if (_isLoading || _cart.isEmpty) return;

    _isLoading = true;
    notifyListeners();

    try {
      // Simulasi proses checkout sementara.
      await Future.delayed(const Duration(seconds: 2));

      _cart.clear();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}