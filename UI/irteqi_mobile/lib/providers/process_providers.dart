import 'dart:typed_data';

import '../models/appointment.dart';
import '../models/enrollment.dart';
import '../models/enums.dart';
import '../models/news.dart';
import '../models/plan.dart';
import '../models/progress.dart';
import '../models/recommendation.dart';
import '../models/submission.dart';
import '../models/user.dart';
import '../utils/formatters.dart';
import 'api_client.dart';
import 'base_provider.dart';

/// Upis učenika. Dok administrator ne odobri zahtjev, plan i termini nisu dostupni.
class EnrollmentProvider extends BaseProvider<Enrollment> {
  EnrollmentProvider(ApiClient api) : super(api, 'Enrollments');

  /// Zadnji zahtjev prijavljenog učenika; null dok ga ne podnese.
  Enrollment? mine;

  bool get isEnrolled => mine?.status == EnrollmentStatus.confirmed;

  @override
  Enrollment fromJson(Map<String, dynamic> json) => Enrollment.fromJson(json);

  Future<Enrollment?> loadMine() async {
    try {
      _setMine(fromJson(await api.get('$endpoint/my')));
    } on ApiException catch (e) {
      // 404 znači da učenik još nije podnio zahtjev.
      if (e.statusCode != 404) rethrow;
      _setMine(null);
    }
    return mine;
  }

  Future<void> submit(Map<String, dynamic> request) async => _setMine(fromJson(await api.post(endpoint, request)));

  Future<void> withdraw(int id) async => _setMine(fromJson(await api.put('$endpoint/$id/cancel')));

  void _setMine(Enrollment? value) {
    final changed = mine?.id != value?.id || mine?.status != value?.status;
    mine = value;
    if (changed) notifyListeners();
  }
}

class TeacherProvider extends BaseProvider<Teacher> {
  TeacherProvider(ApiClient api) : super(api, 'Teachers');

  @override
  Teacher fromJson(Map<String, dynamic> json) => Teacher.fromJson(json);
}

class PlanProvider extends BaseProvider<Plan> {
  PlanProvider(ApiClient api) : super(api, 'Plans');

  @override
  Plan fromJson(Map<String, dynamic> json) => Plan.fromJson(json);

  /// Aktivan plan prijavljenog učenika; null dok ga učitelj ne napravi.
  Future<Plan?> getMine() async {
    try {
      return fromJson(await api.get('$endpoint/my'));
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }
}

class PlanTaskProvider extends BaseProvider<PlanTask> {
  PlanTaskProvider(ApiClient api) : super(api, 'PlanTasks');

  @override
  PlanTask fromJson(Map<String, dynamic> json) => PlanTask.fromJson(json);
}

class SubmissionProvider extends BaseProvider<Submission> {
  SubmissionProvider(ApiClient api) : super(api, 'Submissions');

  @override
  Submission fromJson(Map<String, dynamic> json) => Submission.fromJson(json);

  Future<Uint8List> getAudio(int id) => api.getBytes('$endpoint/$id/audio');

  /// Zadnja predaja za svaki zadatak (API ih vraća od najnovije).
  Future<Map<int, Submission>> getLatestByTask() async {
    final latest = <int, Submission>{};
    for (final s in await getAll()) {
      latest.putIfAbsent(s.planTaskId, () => s);
    }
    return latest;
  }

  Future<Submission> submit({
    required int planTaskId,
    required int durationSeconds,
    required String note,
    required Uint8List audio,
    void Function(double sent)? onProgress,
  }) async {
    final json = await api.sendForm(
      'POST',
      endpoint,
      {'planTaskId': '$planTaskId', 'durationSeconds': '$durationSeconds', if (note.isNotEmpty) 'studentNote': note},
      UploadFile(field: 'audio', name: 'snimak.m4a', bytes: audio, mimeType: 'audio/mp4'),
      onProgress: onProgress,
    );
    notifyListeners();
    return fromJson(json);
  }
}

class AppointmentProvider extends BaseProvider<Appointment> {
  AppointmentProvider(ApiClient api) : super(api, 'Appointments');

  @override
  Appointment fromJson(Map<String, dynamic> json) => Appointment.fromJson(json);

  Future<List<FreeSlot>> getFreeSlots(DateTime date) async =>
      [for (final json in await api.get('$endpoint/free-slots', query: {'date': Fmt.apiDate(date)})) FreeSlot.fromJson(json)];

  Future<Appointment> book({required int typeId, required DateTime startAt, required String note}) async {
    final result = fromJson(await api.post(endpoint, {
      'appointmentTypeId': typeId,
      'startAt': startAt.toUtc().toIso8601String(),
      'studentNote': note.isEmpty ? null : note,
    }));
    notifyListeners();
    return result;
  }

  Future<void> cancel(int id, String reason) async {
    await api.put('$endpoint/$id/cancel', body: {'reason': reason});
    notifyListeners();
  }
}

class NewsProvider extends BaseProvider<News> {
  NewsProvider(ApiClient api) : super(api, 'News');

  @override
  News fromJson(Map<String, dynamic> json) => News.fromJson(json);
}

/// Napredak i preporuke za ponavljanje (samo čitanje).
class ProgressProvider {
  ProgressProvider(this.api);

  final ApiClient api;

  Future<StudentProgress> getMine() async => StudentProgress.fromJson(await api.get('Progress/my'));

  Future<Recommendations> getRecommendations() async => Recommendations.fromJson(await api.get('Recommendations/my'));
}
