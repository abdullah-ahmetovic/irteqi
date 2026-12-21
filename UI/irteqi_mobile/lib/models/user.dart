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
  });

  final int id;
  final String firstName, lastName, username, email;
  final String? phone, imagePath, cityName;
  final int? cityId;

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
      );
}

/// Učitelj akademije (ekran „O akademiji“).
class Teacher {
  Teacher({required this.id, required this.fullName, this.imagePath, this.qualification, this.bio});

  final int id;
  final String fullName;
  final String? imagePath, qualification, bio;

  factory Teacher.fromJson(Map<String, dynamic> json) => Teacher(
        id: json['id'],
        fullName: json['fullName'],
        imagePath: json['imagePath'],
        qualification: json['qualification'],
        bio: json['bio'],
      );
}
