import 'dart:typed_data';

import '../models/json_helpers.dart';
import '../models/appointment.dart';
import '../models/enrollment.dart';
import '../models/enums.dart';
import '../models/news.dart';
import '../models/plan.dart';
import '../models/statistics.dart';
import '../models/student.dart';
import '../models/submission.dart';
import '../models/user.dart';
import '../utils/formatters.dart';
import 'api_client.dart';
import 'base_provider.dart';

class UserProvider extends BaseCrudProvider<User> {
  UserProvider(ApiClient api) : super(api, 'Users');

  @override
  User fromJson(Map<String, dynamic> json) => User.fromJson(json);

  Future<User> setBlocked(int id, bool value) async {
    final result = fromJson(await api.put('$endpoint/$id/blocked', query: {'value': value}));
    notifyListeners();
    return result;
  }

  /// Vraća deaktiviranog korisnika među aktivne.
  Future<User> activate(int id) async {
    final result = fromJson(await api.put('$endpoint/$id/activate'));
    notifyListeners();
    return result;
  }

  /// Briše korisnika ili ga deaktivira ako ima povezane zapise; vraća poruku API-ja.
  Future<String> remove(int id) async {
    final json = await api.delete('$endpoint/$id');
    notifyListeners();
    return json['message'];
  }

  Future<User> setImage(int id, UploadFile image) async {
    final result = fromJson(await api.sendForm('PUT', '$endpoint/$id/image', {}, image));
    notifyListeners();
    return result;
  }
}

class EnrollmentProvider extends BaseProvider<Enrollment> {
  EnrollmentProvider(ApiClient api) : super(api, 'Enrollments');

  @override
  Enrollment fromJson(Map<String, dynamic> json) => Enrollment.fromJson(json);

  Future<Enrollment> approve(int id, int teacherId) => _action(id, 'approve', {'teacherId': teacherId});

  Future<Enrollment> reject(int id, String reason) => _action(id, 'reject', {'reason': reason});

  /// Završetak članstva učenika.
  Future<Enrollment> complete(int id, String reason) => _action(id, 'complete', {'reason': reason});

  Future<Enrollment> _action(int id, String action, Map<String, dynamic> body) async {
    final result = fromJson(await api.put('$endpoint/$id/$action', body: body));
    notifyListeners();
    return result;
  }
}

class TeacherProvider extends BaseProvider<Teacher> {
  TeacherProvider(ApiClient api) : super(api, 'Teachers');

  @override
  Teacher fromJson(Map<String, dynamic> json) => Teacher.fromJson(json);
}

class StudentProvider extends BaseProvider<StudentOverview> {
  StudentProvider(ApiClient api) : super(api, 'Students');

  @override
  StudentOverview fromJson(Map<String, dynamic> json) => StudentOverview.fromJson(json);

  Future<Recommendations> getRecommendations(int studentId) async =>
      Recommendations.fromJson(await api.get('Recommendations', query: {'studentId': studentId}));

  Future<StudentProgress> getProgress(int studentId) async =>
      StudentProgress.fromJson(await api.get('Progress', query: {'studentId': studentId}));
}

/// Izmjena i brisanje vrijede samo za dio koji je učenik sam prijavio.
class MemorizedSegmentProvider extends BaseCrudProvider<MemorizedSegment> {
  MemorizedSegmentProvider(ApiClient api) : super(api, 'MemorizedSegments');

  @override
  MemorizedSegment fromJson(Map<String, dynamic> json) => MemorizedSegment.fromJson(json);
}

class PlanProvider extends BaseCrudProvider<Plan> {
  PlanProvider(ApiClient api) : super(api, 'Plans');

  @override
  Plan fromJson(Map<String, dynamic> json) => Plan.fromJson(json);

  /// Aktivan plan i raniji (arhivirani) planovi učenika, od najnovijeg.
  Future<List<Plan>> getForStudent(int studentId) => getAll(filter: {'studentId': studentId, 'includeArchived': true});
}

class PlanTaskProvider extends BaseCrudProvider<PlanTask> {
  PlanTaskProvider(ApiClient api) : super(api, 'PlanTasks');

  @override
  PlanTask fromJson(Map<String, dynamic> json) => PlanTask.fromJson(json);

  Future<PlanTask> cancel(int id, String reason) async {
    final result = fromJson(await api.put('$endpoint/$id/cancel', body: {'reason': reason}));
    notifyListeners();
    return result;
  }

  Future<NextMaterial?> suggestNext(int studentId) async {
    final json = await api.get('$endpoint/next-material', query: {'studentId': studentId});
    return json == null ? null : NextMaterial.fromJson(json);
  }
}

class SubmissionProvider extends BaseProvider<Submission> {
  SubmissionProvider(ApiClient api) : super(api, 'Submissions');

  @override
  Submission fromJson(Map<String, dynamic> json) => Submission.fromJson(json);

  Future<Uint8List> getAudio(int id) => api.getBytes('$endpoint/$id/audio');

  Future<Submission> review(int id, {required int grade, required ReviewOutcome outcome, String? comment, required List<Mistake> mistakes}) async {
    final result = fromJson(await api.post('$endpoint/$id/review', {
      'grade': grade,
      'outcome': outcome.apiName,
      'comment': comment,
      'mistakes': [for (final m in mistakes) m.toRequest()],
    }));
    notifyListeners();
    return result;
  }
}

class AppointmentProvider extends BaseProvider<Appointment> {
  AppointmentProvider(ApiClient api) : super(api, 'Appointments');

  @override
  Appointment fromJson(Map<String, dynamic> json) => Appointment.fromJson(json);

  Future<Appointment> confirm(int id) => _action(id, 'confirm');

  Future<Appointment> reject(int id, String reason) => _action(id, 'reject', {'reason': reason});

  Future<Appointment> cancel(int id, String reason) => _action(id, 'cancel', {'reason': reason});

  Future<Appointment> complete(int id, String? note) => _action(id, 'complete', {'teacherNote': note});

  Future<Appointment> _action(int id, String action, [Map<String, dynamic>? body]) async {
    final result = fromJson(await api.put('$endpoint/$id/$action', body: body));
    notifyListeners();
    return result;
  }
}

class NewsProvider extends BaseProvider<News> {
  NewsProvider(ApiClient api) : super(api, 'News');

  /// Raste nakon svake izmjene, da se nova slika ne uzme iz keša.
  int imageVersion = 0;

  @override
  News fromJson(Map<String, dynamic> json) => News.fromJson(json);

  Future<News> save(int? id, Map<String, String> fields, UploadFile? image) async {
    final json = id == null
        ? await api.sendForm('POST', endpoint, fields, image)
        : await api.sendForm('PUT', '$endpoint/$id', fields, image);
    imageVersion++;
    if (id == null) insertCount++;
    notifyListeners();
    return fromJson(json);
  }

  Future<void> delete(int id) async {
    await api.delete('$endpoint/$id');
    notifyListeners();
  }
}

/// Podaci za početne ekrane.
class DashboardProvider {
  DashboardProvider(this.api);

  final ApiClient api;

  Future<TeacherDashboard> teacher() async => TeacherDashboard.fromJson(await api.get('Dashboard/teacher'));

  Future<AdminDashboard> admin() async => AdminDashboard.fromJson(await api.get('Dashboard/admin'));
}

/// PDF izvještaji koje generiše API.
class ReportProvider {
  ReportProvider(this.api);

  final ApiClient api;

  Future<Uint8List> studentProgress(int studentId, DateTime from, DateTime to) => api.getBytes(
        'Reports/student-progress',
        query: {'studentId': studentId, 'from': Fmt.apiDate(from), 'to': Fmt.apiDate(to)},
      );

  Future<Uint8List> teacherWork(int? teacherId, DateTime from, DateTime to) => api.getBytes(
        'Reports/teacher-work',
        query: {'teacherId': teacherId, 'from': Fmt.apiDate(from), 'to': Fmt.apiDate(to)},
      );
}
