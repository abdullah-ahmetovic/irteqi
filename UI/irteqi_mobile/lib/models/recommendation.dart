import 'json_helpers.dart';

/// Prijedlog sistema za ponavljanje, sa objašnjenjem zašto.
class Recommendation {
  Recommendation({
    required this.memorizedSegmentId,
    required this.surahId,
    required this.surahName,
    required this.ayahFrom,
    required this.ayahTo,
    required this.explanations,
  });

  final int memorizedSegmentId, surahId, ayahFrom, ayahTo;
  final String surahName;
  final List<String> explanations;

  factory Recommendation.fromJson(Map<String, dynamic> json) => Recommendation(
        memorizedSegmentId: json['memorizedSegmentId'],
        surahId: json['surahId'],
        surahName: json['surahName'],
        ayahFrom: json['ayahFrom'],
        ayahTo: json['ayahTo'],
        explanations: List<String>.from(json['explanations']),
      );
}

class Recommendations {
  Recommendations({this.message, required this.items});

  /// Poruka kad nema prijedloga (npr. učenik još nema naučenog gradiva).
  final String? message;
  final List<Recommendation> items;

  factory Recommendations.fromJson(Map<String, dynamic> json) =>
      Recommendations(message: json['message'], items: mapList(json['items'], Recommendation.fromJson));
}
