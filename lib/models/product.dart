// lib/models/product.dart
import 'package:equatable/equatable.dart';

class Product extends Equatable {
  final String id;
  final String title;
  final double price;
  final String image;
  final String vendorName;
  final double rating;
  final String availability;
  final bool isActive;
  final int stock;
  final int sales;
  final double vendorLatitude;
  final double vendorLongitude;

  // Additional fields from database
  final String? brand;
  final String? description;
  final String? sizeSpecification;
  final String? outletName;
  final int? outletId;

  const Product({
    required this.id,
    required this.title,
    required this.price,
    required this.image,
    required this.vendorName,
    required this.rating,
    required this.availability,
    required this.isActive,
    required this.stock,
    required this.sales,
    required this.vendorLatitude,
    required this.vendorLongitude,
    this.brand,
    this.description,
    this.sizeSpecification,
    this.outletName,
    this.outletId,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id']?.toString() ?? json['product_id']?.toString() ?? '',
      title: json['title'] as String? ?? json['product_name'] as String? ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      image: json['image'] as String? ?? '',
      vendorName: json['vendor_name'] as String? ?? '',
      rating: (json['rating'] as num?)?.toDouble() ?? 0.0,
      availability: json['availability'] as String? ?? 'Available',
      isActive: json['isActive'] as bool? ?? (json['is_active'] == 1) ?? true,
      stock: json['stock'] as int? ?? 0,
      sales: json['sales'] as int? ?? 0,
      vendorLatitude: (json['vendor_latitude'] as num?)?.toDouble() ?? 0.0,
      vendorLongitude: (json['vendor_longitude'] as num?)?.toDouble() ?? 0.0,
      brand: json['brand'] as String?,
      description: json['description'] as String?,
      sizeSpecification: json['size_specification'] as String?,
      outletName: json['outlet_name'] as String?,
      outletId: json['outlet_id'] as int?,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'price': price,
        'image': image,
        'vendor_name': vendorName,
        'rating': rating,
        'availability': availability,
        'is_active': isActive,
        'stock': stock,
        'sales': sales,
        'vendor_latitude': vendorLatitude,
        'vendor_longitude': vendorLongitude,
        'brand': brand,
        'description': description,
        'size_specification': sizeSpecification,
        'outlet_name': outletName,
        'outlet_id': outletId,
      };

  @override
  List<Object?> get props => [
        id,
        title,
        price,
        vendorName,
        rating,
        availability,
        stock,
      ];
}
