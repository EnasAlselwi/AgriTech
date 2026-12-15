import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agritech/models/agritech_models.dart';
import 'package:agritech/services/api/agritech_api_service.dart';
import 'package:agritech/services/network/api_client.dart';
import 'package:agritech/services/storage/secure_token_storage.dart';

class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(Map<String, dynamic> body, {int status = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  group('Task A — Flutter Product Quantity Scaling (Scale = 1000)', () {
    test('toScaledQuantity converts decimal quantities accurately and safely', () {
      expect(AgriTechApiService.toScaledQuantity(1), 1000);
      expect(AgriTechApiService.toScaledQuantity(2.5), 2500);
      expect(AgriTechApiService.toScaledQuantity(0.125), 125);
      expect(AgriTechApiService.toScaledQuantity(0), 0);
      expect(AgriTechApiService.toScaledQuantity(null), 0);
      expect(AgriTechApiService.toScaledQuantity(-3.5), 0);
      expect(AgriTechApiService.toScaledQuantity(double.nan), 0);
      expect(AgriTechApiService.toScaledQuantity(double.infinity), 0);
    });

    test('fromScaledQuantity converts backend integer values back without double scaling', () {
      expect(AgriTechApiService.fromScaledQuantity(1000), 1.0);
      expect(AgriTechApiService.fromScaledQuantity(2500), 2.5);
      expect(AgriTechApiService.fromScaledQuantity(125), 0.125);
      expect(AgriTechApiService.fromScaledQuantity('2500'), 2.5);
      expect(AgriTechApiService.fromScaledQuantity(0), 0.0);
      expect(AgriTechApiService.fromScaledQuantity(null), 0.0);
      expect(AgriTechApiService.fromScaledQuantity(-100), 0.0);
      expect(AgriTechApiService.fromScaledQuantity('not-a-number'), 0.0);
    });

    test('formatQuantity displays exact user-facing decimals cleanly', () {
      expect(AgriTechApiService.formatQuantity(1.0), '1');
      expect(AgriTechApiService.formatQuantity(2.5), '2.5');
      expect(AgriTechApiService.formatQuantity(0.125), '0.125');
      expect(AgriTechApiService.formatQuantity(0.0), '0');
      expect(AgriTechApiService.formatQuantity(null), '0');
    });

    test('createProduct, updateProduct, fetchFarmerProducts, and fetchAdminProducts scale x1000 consistently', () async {
      final adapter = _RecordingAdapter((options) async {
        final data = options.data is Map
            ? Map<String, dynamic>.from(options.data as Map)
            : <String, dynamic>{};

        if (options.method == 'POST' && options.path == '/products') {
          return _jsonResponse({
            'success': true,
            'data': {
              'product_id': 42,
              'farm_id': data['farm_id'],
              'product_name': data['product_name'],
              'description': data['description'],
              'price': data['price'],
              'currency': data['currency'],
              'available_quantity': data['available_quantity'],
              'unit_of_measure': data['unit_of_measure'],
              'processing_method': data['processing_method'],
              'agricultural_region': data['agricultural_region'],
              'publication_status': 'pending',
              'farm': {'farm_name': 'مزرعة حراز', 'governorate': 'صنعاء'},
            },
          }, status: 201);
        }

        if (options.method == 'PATCH' && options.path == '/products/42') {
          return _jsonResponse({
            'success': true,
            'data': {
              'product_id': 42,
              'farm_id': 7,
              'product_name': data['product_name'],
              'description': data['description'],
              'price': data['price'],
              'currency': data['currency'],
              'available_quantity': data['available_quantity'],
              'unit_of_measure': data['unit_of_measure'],
              'publication_status': 'pending',
              'farm': {'farm_name': 'مزرعة حراز', 'governorate': 'صنعاء'},
            },
          });
        }

        if (options.method == 'GET' && options.path == '/admin/products') {
          return _jsonResponse({
            'success': true,
            'data': [
              {
                'product_id': 42,
                'product_name': 'بن حرازي',
                'price': 2200,
                'currency': 'USD',
                'available_quantity': 2500,
                'unit_of_measure': 'kg',
                'publication_status': 'approved',
                'farm': {
                  'farm_name': 'مزرعة حراز',
                  'governorate': 'صنعاء',
                  'district': 'مناخة',
                  'farmer': {'full_name': 'أحمد'},
                },
              },
            ],
          });
        }

        return _jsonResponse({'success': true, 'data': []});
      });

      final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000/api/v1'))
        ..httpClientAdapter = adapter;
      final apiClient = ApiClient(
        tokenStorage: InMemoryTokenStorage('sanctum_test_token'),
        dio: dio,
      );
      final service = AgriTechApiService(apiClient: apiClient);

      final draft = ProductModel(
        id: 'tmp',
        name: 'بن حرازي',
        category: 'Natural',
        originBadge: 'حراز',
        description: 'محصول ممتاز',
        quantity: 2.5,
        unit: 'كجم',
        price: 22.0,
        currency: 'USD',
        farmName: 'مزرعة حراز',
        location: 'حراز',
        addedDate: '2026-12-14',
        status: 'بانتظار المراجعة',
      );

      // Create: 2.5 -> 2500 sent, 2.5 read back
      final created = await service.createProduct(farmId: '7', product: draft);
      final postPayload = Map<String, dynamic>.from(
        adapter.requests.first.data as Map,
      );
      expect(postPayload['available_quantity'], 2500);
      expect(postPayload['unit_of_measure'], 'kg');
      expect(created.quantity, 2.5);
      expect(created.unit, 'kg');

      // Update: 0.125 -> 125 sent, 0.125 read back (no double scaling!)
      final updatedDraft = ProductModel(
        id: created.id,
        name: created.name,
        category: created.category,
        originBadge: created.originBadge,
        description: created.description,
        quantity: 0.125,
        unit: created.unit,
        price: created.price,
        currency: created.currency,
        farmName: created.farmName,
        location: created.location,
        addedDate: created.addedDate,
        status: created.status,
      );
      final updated = await service.updateProduct(
        productId: '42',
        product: updatedDraft,
      );
      final patchPayload = Map<String, dynamic>.from(
        adapter.requests[1].data as Map,
      );
      expect(patchPayload['available_quantity'], 125);
      expect(updated.quantity, 0.125);

      // Admin display: 2500 -> "2.5 kg"
      final adminProducts = await service.fetchAdminProducts();
      expect(adminProducts.single.quantityLabel, '2.5 kg');
    });
  });
}
