import 'json_helpers.dart';

class User {
  User({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.username,
    required this.email,
    this.phone,
    this.imagePath,
    this.cityId,
    this.cityName,
    required this.isActive,
    required this.isBlocked,
    required this.createdAt,
    required this.roles,
    this.teacherProfile,
  });

  final int id;
  final String firstName, lastName, username, email;
  final String? phone, imagePath, cityName;
  final int? cityId;
  final bool isActive, isBlocked;
  final DateTime createdAt;
  final List<String> roles;
  final TeacherProfile? teacherProfile;

  String get fullName => '$firstName $lastName';

  factory User.fromJson(Map<String, dynamic> json) => User(
        id: json['id'],
        firstName: json['firstName'],
        lastName: json['lastName'],
        username: json['username'],
        email: json['email'],
        phone: json['phone'],
        imagePath: json['imagePath'],
        cityId: json['cityId'],
        cityName: json['cityName'],
        isActive: json['isActive'],
        isBlocked: json['isBlocked'],
        createdAt: parseUtc(json['createdAt']),
        roles: List<String>.from(json['roles']),
        teacherProfile: json['teacherProfile'] == null ? null : TeacherProfile.fromJson(json['teacherProfile']),
      );
}

class TeacherProfile {
  TeacherProfile({this.bio, this.qualification, required this.maxStudents, required this.activeStudents});

  final String? bio, qualification;
  final int maxStudents, activeStudents;

  factory TeacherProfile.fromJson(Map<String, dynamic> json) => TeacherProfile(
        bio: json['bio'],
        qualification: json['qualification'],
        maxStudents: json['maxStudents'],
        activeStudents: json['activeStudents'],
      );
}

/// Učitelj sa popunjenošću (dodjela učitelja, opterećenje, izvještaj).
class Teacher {
  Teacher({
    required this.id,
    required this.fullName,
    this.imagePath,
    this.qualification,
    required this.maxStudents,
    required this.activeStudents,
    required this.isFull,
  });

  final int id, maxStudents, activeStudents;
  final String fullName;
  final String? imagePath, qualification;
  final bool isFull;

  factory Teacher.fromJson(Map<String, dynamic> json) => Teacher(
        id: json['id'],
        fullName: json['fullName'],
        imagePath: json['imagePath'],
        qualification: json['qualification'],
        maxStudents: json['maxStudents'],
        activeStudents: json['activeStudents'],
        isFull: json['isFull'],
      );
}
