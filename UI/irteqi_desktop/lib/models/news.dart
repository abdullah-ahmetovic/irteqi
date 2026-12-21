import 'enums.dart';
import 'json_helpers.dart';

/// Obavijest akademije (vijest sa slikom) koju vide učenici u mobilnoj aplikaciji.
class News {
  News({
    required this.id,
    required this.title,
    required this.content,
    required this.publishedAt,
    required this.isPublished,
    required this.authorName,
  });

  final int id;
  final String title, content, authorName;
  final DateTime publishedAt;
  final bool isPublished;

  factory News.fromJson(Map<String, dynamic> json) => News(
        id: json['id'],
        title: json['title'],
        content: json['content'],
        publishedAt: parseUtc(json['publishedAt']),
        isPublished: json['isPublished'],
        authorName: json['authorName'],
      );
}

/// Notifikacija prijavljenog korisnika (zvonce).
class AppNotification {
  AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.isRead,
    required this.createdAt,
    this.linkType,
    this.linkId,
  });

  final int id;
  final String title, body;
  final NotificationType type;
  final bool isRead;
  final DateTime createdAt;
  final LinkEntityType? linkType;
  final int? linkId;

  factory AppNotification.fromJson(Map<String, dynamic> json) => AppNotification(
        id: json['id'],
        title: json['title'],
        body: json['body'],
        type: enumByName(NotificationType.values, json['type']),
        isRead: json['isRead'],
        createdAt: parseUtc(json['createdAt']),
        linkType: json['linkEntityType'] == null ? null : enumByName(LinkEntityType.values, json['linkEntityType']),
        linkId: json['linkEntityId'],
      );
}
