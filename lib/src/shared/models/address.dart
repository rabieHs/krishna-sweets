import 'package:cloud_firestore/cloud_firestore.dart';

class DeliveryAddress {
  final String id;
  final String label;
  final String fullName;
  final String phone;
  final String street;
  final String city;
  final String postalCode;
  final String country;
  final bool isDefault;

  /// Geocoded coordinates of the address. Null when geocoding failed or
  /// hasn't been attempted. Used to compute Home Delivery distance from
  /// the store at checkout.
  final double? lat;
  final double? lng;

  DeliveryAddress({
    required this.id,
    required this.label,
    required this.fullName,
    required this.phone,
    required this.street,
    required this.city,
    required this.postalCode,
    this.country = 'France',
    this.isDefault = false,
    this.lat,
    this.lng,
  });

  String get oneLine => '$street, $postalCode $city, $country';
  bool get hasCoords => lat != null && lng != null;

  factory DeliveryAddress.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return DeliveryAddress(
      id: doc.id,
      label: d['label'] as String? ?? '',
      fullName: d['fullName'] as String? ?? '',
      phone: d['phone'] as String? ?? '',
      street: d['street'] as String? ?? '',
      city: d['city'] as String? ?? '',
      postalCode: d['postalCode'] as String? ?? '',
      country: d['country'] as String? ?? 'France',
      isDefault: d['isDefault'] as bool? ?? false,
      lat: (d['lat'] as num?)?.toDouble(),
      lng: (d['lng'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toMap() => {
        'label': label,
        'fullName': fullName,
        'phone': phone,
        'street': street,
        'city': city,
        'postalCode': postalCode,
        'country': country,
        'isDefault': isDefault,
        'lat': lat,
        'lng': lng,
      };
}
