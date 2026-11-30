import '../core/json_helpers.dart';

class PaginationMeta {
  const PaginationMeta({
    required this.page,
    required this.perPage,
    required this.total,
    required this.totalPages,
  });

  final int page;
  final int perPage;
  final int total;
  final int totalPages;

  bool get hasPrev => page > 1;
  bool get hasNext => page < totalPages;

  factory PaginationMeta.fromJson(Map<String, dynamic>? json) {
    if (json == null || json.isEmpty) {
      return const PaginationMeta(
        page: 1,
        perPage: 10,
        total: 0,
        totalPages: 0,
      );
    }
    return PaginationMeta(
      page: parseInt(json['page'], fallback: 1),
      perPage: parseInt(json['per_page'], fallback: 10),
      total: parseInt(json['total']),
      totalPages: parseInt(json['total_pages']),
    );
  }
}

class PaginatedResult<T> {
  const PaginatedResult({
    required this.items,
    required this.meta,
  });

  final List<T> items;
  final PaginationMeta meta;
}
