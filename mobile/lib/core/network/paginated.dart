typedef JsonMap = Map<String, dynamic>;

class Paginated<T> {
  const Paginated({required this.count, required this.results, this.next});

  final int count;
  final String? next;
  final List<T> results;

  bool get hasMore => next != null;

  factory Paginated.fromJson(Object? json, T Function(JsonMap) parse) {
    // Some endpoints are not paginated and return a plain list.
    if (json is List) {
      final items = json.cast<JsonMap>().map(parse).toList();
      return Paginated(count: items.length, results: items);
    }
    final map = json as JsonMap;
    return Paginated(
      count: map['count'] as int? ?? 0,
      next: map['next'] as String?,
      results: (map['results'] as List? ?? const []).cast<JsonMap>().map(parse).toList(),
    );
  }
}
