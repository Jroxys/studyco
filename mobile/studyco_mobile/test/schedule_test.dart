import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyco_mobile/app/debug/home_preview_data.dart';
import 'package:studyco_mobile/app/theme/app_theme.dart';
import 'package:studyco_mobile/core/data/remote_catalog.dart';
import 'package:studyco_mobile/features/profile/screens/my_posts_screen.dart';
import 'package:studyco_mobile/features/applications/models/application.dart';
import 'package:studyco_mobile/features/applications/screens/lesson_requests_screen.dart';
import 'package:studyco_mobile/features/posts/data/in_memory_posts_repository.dart';
import 'package:studyco_mobile/features/posts/data/remote_posts_repository.dart';
import 'package:studyco_mobile/features/posts/models/post.dart';
import 'package:studyco_mobile/features/posts/screens/post_details_screen.dart';
import 'package:studyco_mobile/features/schedule/schedule_week.dart';
import 'package:studyco_mobile/features/schedule/screens/schedule_screen.dart';
import 'package:studyco_mobile/features/schedule/screens/teacher_schedule_screen.dart';
import 'package:studyco_mobile/features/schedule/widgets/time_wheel_sheet.dart';

import 'support/fake_backend.dart';

// Wednesday, far enough in the future that every slot is still upcoming.
final wednesday = DateTime(2030, 1, 2, 10);

Post slot(
  String id, {
  required DateTime start,
  String? author,
  PostStatus status = PostStatus.published,
  int? applications,
}) => Post(
  id: id,
  status: status,
  authorId: author ?? sampleHomeUser.postsOwnerId,
  applicationCount: applications,
  title: 'Python Programlama',
  department: 'Bilgisayar Mühendisliği',
  authorName: 'Ayşe',
  createdAt: start,
  startsAt: start,
  endsAt: start.add(const Duration(hours: 1)),
  location: 'Espressolab',
  type: PostType.tutoring,
  subject: PostSubject.coding,
  offer: PostOffer.coffee,
  coffeeCount: 1,
);

Future<void> pumpSchedule(
  WidgetTester tester,
  InMemoryPostsRepository repo,
) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: ScheduleScreen(
        repository: repo,
        user: sampleHomeUser,
        clock: () => wednesday,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('ScheduleWeek', () {
    test('starts on Monday and groups slots by weekday', () {
      final week = ScheduleWeek.containing(wednesday);
      expect(week.start, DateTime(2029, 12, 31));
      expect(week.end, DateTime(2030, 1, 7));
      expect(week.days.map((d) => d.weekday), [1, 2, 3, 4, 5, 6, 7]);
      final grouped = week.group([
        slot('late', start: DateTime(2030, 1, 3, 16)),
        slot('early', start: DateTime(2030, 1, 3, 9)),
        slot('next-week', start: DateTime(2030, 1, 7, 9)),
      ]);
      expect(grouped[3].map((p) => p.id), ['early', 'late']);
      expect(grouped.expand((d) => d), hasLength(2));
      expect(week.next.start, DateTime(2030, 1, 7));
      expect(week.next.end, DateTime(2030, 1, 14));
      // Sunday still belongs to the week that started on Monday.
      expect(
        ScheduleWeek.containing(DateTime(2030, 1, 6, 23)).start,
        DateTime(2029, 12, 31),
      );
    });
  });

  testWidgets('My schedule lists this week, blocks past days and adds a slot', (
    tester,
  ) async {
    final repo = InMemoryPostsRepository(
      initialPosts: [
        slot('open', start: DateTime(2030, 1, 3, 14)),
        slot(
          'booked',
          start: DateTime(2030, 1, 4, 9),
          status: PostStatus.booked,
        ),
        slot('asked', start: DateTime(2030, 1, 4, 12), applications: 2),
        slot(
          'other-teacher',
          start: DateTime(2030, 1, 3, 9),
          author: 'someone-else',
        ),
      ],
    );
    addTearDown(repo.dispose);
    await pumpSchedule(tester, repo);

    expect(find.text('Haftalık Programım'), findsOneWidget);
    expect(find.byKey(const ValueKey('schedule-slot-open')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('schedule-slot-other-teacher')),
      findsNothing,
    );
    expect(find.text('Başvuruya açık'), findsOneWidget);
    expect(find.text('Rezerve edildi'), findsOneWidget);
    expect(find.text('2 başvuru bekliyor'), findsOneWidget);
    // Only the open slot without applications can be removed.
    expect(find.byKey(const ValueKey('schedule-remove-open')), findsOneWidget);
    expect(find.byKey(const ValueKey('schedule-remove-booked')), findsNothing);
    expect(find.byKey(const ValueKey('schedule-remove-asked')), findsNothing);
    // Monday and Tuesday are over; Wednesday onward can take new slots.
    expect(find.byKey(const ValueKey('schedule-add-1')), findsNothing);
    expect(find.byKey(const ValueKey('schedule-add-2')), findsNothing);
    expect(find.byKey(const ValueKey('schedule-add-5')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('schedule-add-5')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('slot-save')));
    await tester.pump();
    expect(find.text('Bir ders seç.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('slot-course')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Python Programlama').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('slot-location')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Espressolab').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('slot-start')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Seç'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('slot-price-0')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('slot-save')));
    await tester.pumpAndSettle();

    final added = repo.posts.singleWhere((p) => p.id == 'new-slot');
    expect(added.startsAt, DateTime(2030, 1, 4, 14));
    expect(added.endsAt, DateTime(2030, 1, 4, 15));
    expect(added.offer, PostOffer.free);
    expect(added.location, 'Espressolab');
    expect(find.text('Ders saati programına eklendi.'), findsOneWidget);
  });

  testWidgets('Removing an open slot asks first and deletes it', (
    tester,
  ) async {
    final repo = InMemoryPostsRepository(
      initialPosts: [slot('open', start: DateTime(2030, 1, 3, 14))],
    );
    addTearDown(repo.dispose);
    await pumpSchedule(tester, repo);

    await tester.tap(find.byKey(const ValueKey('schedule-remove-open')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(repo.posts, hasLength(1));

    await tester.tap(find.byKey(const ValueKey('schedule-remove-open')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kaldır'));
    await tester.pumpAndSettle();
    expect(repo.posts, isEmpty);
    expect(find.byKey(const ValueKey('schedule-slot-open')), findsNothing);
  });

  testWidgets('Details link to the teacher schedule, which opens a slot', (
    tester,
  ) async {
    final teacherSlot = slot(
      'teacher-slot',
      start: DateTime(2030, 1, 3, 14),
      author: 'teacher-1',
    );
    final repo = InMemoryPostsRepository(initialPosts: [teacherSlot]);
    addTearDown(repo.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: PostDetailsScreen(
          post: teacherSlot,
          repository: repo,
          user: sampleHomeUser,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('detail-teacher-schedule')),
    );
    await tester.tap(find.byKey(const ValueKey('detail-teacher-schedule')));
    await tester.pumpAndSettle();
    expect(find.byType(TeacherScheduleScreen), findsOneWidget);
  });

  testWidgets('Teacher schedule shows only upcoming days and opens details', (
    tester,
  ) async {
    final repo = InMemoryPostsRepository(
      initialPosts: [
        slot('mon', start: DateTime(2029, 12, 31, 14), author: 'teacher-1'),
        slot('thu', start: DateTime(2030, 1, 3, 14), author: 'teacher-1'),
      ],
    );
    addTearDown(repo.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: TeacherScheduleScreen(
          teacherId: 'teacher-1',
          teacherName: 'Ayşe',
          repository: repo,
          user: sampleHomeUser,
          clock: () => wednesday,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('schedule-slot-mon')), findsNothing);
    expect(find.byKey(const ValueKey('schedule-day-1')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('schedule-slot-thu')));
    await tester.pumpAndSettle();
    expect(find.byType(PostDetailsScreen), findsOneWidget);
  });

  group('Remote schedule', () {
    late FakeBackend backend;
    late RemotePostsRepository posts;

    setUp(() async {
      backend = FakeBackend();
      backend.listings.add(backend.listing());
      await backend.session.login('student@example.com', 'secret123');
      final catalog = RemoteCatalog(backend.session.api);
      final academic = await catalog.academic();
      final locations = await catalog.locations();
      posts = RemotePostsRepository(
        api: backend.session.api,
        userId: userId,
        academicCatalog: () => academic,
        locationCatalog: () => locations,
      );
    });
    tearDown(() => posts.dispose());

    test('asks the server for one teacher in the week range', () async {
      final week = ScheduleWeek.containing(DateTime.now());
      final slots = await posts.fetchTeacherSchedule(
        teacherId,
        from: week.start,
        to: week.end.add(const Duration(days: 7)),
      );
      final request = backend.requests.last.url;
      expect(request.path, '/api/v1/listings');
      expect(request.queryParameters['teacherId'], teacherId);
      expect(request.queryParameters['from'], isNotNull);
      expect(slots.single.id, listingId);
      // The slot joins the shared snapshot so details can apply to it.
      expect(posts.posts.map((p) => p.id), contains(listingId));
    });

    test('deletes own slots and explains blocked removals', () async {
      backend.listings.add(backend.listing(id: 'own-slot', teacher: userId));
      await posts.refresh();
      await posts.deletePost('own-slot', ownerId: userId);
      expect(backend.requests.last.method, 'DELETE');
      expect(posts.posts.map((p) => p.id), isNot(contains('own-slot')));

      backend.studentRequests.add({
        'listing': {'id': listingId},
      });
      await expectLater(
        posts.deletePost(listingId, ownerId: userId),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('silinemez'),
          ),
        ),
      );
    });
  });

  testWidgets('Next week is plannable on every day and keeps its own slots', (
    tester,
  ) async {
    final repo = InMemoryPostsRepository(
      initialPosts: [
        slot('this-week', start: DateTime(2030, 1, 3, 14)),
        slot('next-week', start: DateTime(2030, 1, 8, 10)),
      ],
    );
    addTearDown(repo.dispose);
    await pumpSchedule(tester, repo);

    expect(find.byKey(const ValueKey('schedule-today')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('schedule-slot-this-week')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('schedule-slot-next-week')), findsNothing);

    await tester.tap(find.text('Gelecek hafta'));
    await tester.pumpAndSettle();
    expect(find.text('7 Ocak – 13 Ocak'), findsOneWidget);
    expect(find.byKey(const ValueKey('schedule-slot-this-week')), findsNothing);
    expect(
      find.byKey(const ValueKey('schedule-slot-next-week')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('schedule-today')), findsNothing);
    // Every day of next week is still ahead, so each can take new slots.
    for (var weekday = 1; weekday <= 7; weekday++) {
      expect(find.byKey(ValueKey('schedule-add-$weekday')), findsOneWidget);
    }

    // The form offers only the user's own department.
    await tester.tap(find.byKey(const ValueKey('schedule-add-1')));
    await tester.pumpAndSettle();
    expect(find.text('Bilgisayar Mühendisliği dersleri'), findsOneWidget);
    expect(find.text('Bölüm'), findsNothing);
  });

  testWidgets('Time wheel picks 24-hour times in 5-minute steps', (
    tester,
  ) async {
    TimeOfDay? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                picked = await TimeWheelSheet.show(
                  context,
                  title: 'Başlangıç saati',
                  initial: const TimeOfDay(hour: 14, minute: 7),
                );
              },
              child: const Text('aç'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('aç'));
    await tester.pumpAndSettle();
    // No AM/PM anywhere; hours run 00-23.
    expect(find.textContaining('AM'), findsNothing);
    expect(find.textContaining('PM'), findsNothing);
    expect(find.text('14'), findsOneWidget);

    // Two rows down on each wheel: 16 o'clock and 15 minutes.
    await tester.drag(
      find.byKey(const ValueKey('time-hour')),
      const Offset(0, -88),
    );
    await tester.drag(
      find.byKey(const ValueKey('time-minute')),
      const Offset(0, -88),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('time-confirm')));
    await tester.pumpAndSettle();
    expect(picked, const TimeOfDay(hour: 16, minute: 15));
    expect(hhmm(picked!), '16:15');
  });

  testWidgets('Accepted listings keep their total and show every request', (
    tester,
  ) async {
    final booked = slot(
      'booked-slot',
      start: DateTime(2030, 1, 3, 14),
      status: PostStatus.booked,
      applications: 3,
    );
    final other = slot('other-slot', start: DateTime(2030, 1, 4, 9));
    Application request(String id, String postId, ApplicationStatus status) =>
        Application(
          id: id,
          postId: postId,
          applicantId: 'student-$id',
          teacherId: sampleHomeUser.postsOwnerId,
          status: status,
          applicant: ApplicationPerson(
            id: 'student-$id',
            firstName: 'Öğrenci $id',
          ),
          listing: ApplicationListing(
            id: postId,
            topic: 'Konu $postId',
            startAt: DateTime(2030, 1, 3, 14),
            endAt: DateTime(2030, 1, 3, 15),
          ),
        );
    final repo = InMemoryPostsRepository(
      initialPosts: [booked, other],
      initialApplications: [
        request('a', 'booked-slot', ApplicationStatus.accepted),
        request('b', 'booked-slot', ApplicationStatus.autoCancelled),
        request('c', 'booked-slot', ApplicationStatus.autoCancelled),
        request('d', 'other-slot', ApplicationStatus.pending),
      ],
    );
    addTearDown(repo.dispose);
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MyPostsScreen(repository: repo, user: sampleHomeUser),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Gelen talep: 3'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('my-post-applications-booked-slot')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Talep Edenler'), findsOneWidget);
    expect(find.text('3 öğrenci talep gönderdi'), findsOneWidget);
    // Students, not repeated lesson cards; the lesson is named once.
    expect(find.text('Python Programlama'), findsOneWidget);
    // All three requests of this listing, none of the other listing.
    expect(find.text('Öğrenci a'), findsOneWidget);
    expect(find.text('Öğrenci b'), findsOneWidget);
    expect(find.text('Öğrenci c'), findsOneWidget);
    expect(find.text('Öğrenci d'), findsNothing);
    expect(find.text('Kabul edildi'), findsOneWidget);
    expect(find.text('Otomatik iptal'), findsNWidgets(2));
    // Nothing is waiting, so no decision buttons.
    expect(find.text('Kabul et'), findsNothing);
  });

  test('Remote listings map total and pending request counts', () async {
    final backend = FakeBackend();
    backend.listings.add({
      ...backend.listing(id: 'mine', teacher: userId),
      'status': 'BOOKED',
      'requestCount': 4,
      'pendingRequestCount': 0,
    });
    await backend.session.login('student@example.com', 'secret123');
    final catalog = RemoteCatalog(backend.session.api);
    final academic = await catalog.academic();
    final locations = await catalog.locations();
    final posts = RemotePostsRepository(
      api: backend.session.api,
      userId: userId,
      academicCatalog: () => academic,
      locationCatalog: () => locations,
    );
    addTearDown(posts.dispose);
    await posts.refresh();
    final mine = posts.posts.singleWhere((p) => p.id == 'mine');
    expect(mine.applicationCount, 4);
    expect(mine.pendingApplicationCount, 0);
  });

  testWidgets('Talep edenler lists students and accepts a waiting one', (
    tester,
  ) async {
    final open = slot('open-slot', start: DateTime(2030, 1, 3, 14));
    Application waiting(String id) => Application(
      id: id,
      postId: 'open-slot',
      applicantId: 'student-$id',
      teacherId: sampleHomeUser.postsOwnerId,
      status: ApplicationStatus.pending,
      applicant: ApplicationPerson(id: 'student-$id', firstName: 'Öğrenci $id'),
      listing: ApplicationListing(
        id: 'open-slot',
        startAt: DateTime(2030, 1, 3, 14),
        endAt: DateTime(2030, 1, 3, 15),
      ),
    );
    final repo = InMemoryPostsRepository(
      initialPosts: [open],
      initialApplications: [waiting('x'), waiting('y')],
    );
    addTearDown(repo.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: LessonRequestsScreen(
          post: open,
          repository: repo.applicationsRepository,
          user: sampleHomeUser,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2 öğrenci talep gönderdi'), findsOneWidget);
    expect(find.text('Beklemede'), findsNWidgets(2));

    await tester.tap(find.byKey(const ValueKey('lesson-request-accept-x')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Öğrenci x ile ders yapmayı'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Kabul et').last);
    await tester.pumpAndSettle();

    expect(find.text('Talep kabul edildi.'), findsOneWidget);
    expect(find.text('Kabul edildi'), findsOneWidget);
    // Both students stay on the list after the decision.
    expect(find.text('Öğrenci x'), findsOneWidget);
    expect(find.text('Öğrenci y'), findsOneWidget);
  });

  testWidgets('teacher can confirm a completed lesson from Talep Edenler', (
    tester,
  ) async {
    final now = DateTime.now();
    final ended = now.subtract(const Duration(hours: 1));
    final ownPost = slot(
      'confirmed-slot',
      start: ended.subtract(const Duration(hours: 1)),
      applications: 1,
    );
    final accepted = Application(
      id: 'teacher-list-confirmation',
      postId: ownPost.id,
      applicantId: 'confirmation-student',
      teacherId: sampleHomeUser.postsOwnerId,
      status: ApplicationStatus.accepted,
      completionStatus: 'AWAITING_CONFIRMATION',
      confirmationDeadlineAt: now.add(const Duration(hours: 23)),
      listing: ApplicationListing(
        id: ownPost.id,
        startAt: ended.subtract(const Duration(hours: 1)),
        endAt: ended,
      ),
    );
    final repo = InMemoryPostsRepository(
      initialPosts: [ownPost],
      initialApplications: [accepted],
    );
    addTearDown(repo.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: LessonRequestsScreen(
          post: ownPost,
          repository: repo.applicationsRepository,
          user: sampleHomeUser,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('confirm-lesson'));
    expect(button, findsOneWidget);
    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Onayla'));
    await tester.pumpAndSettle();
    expect(
      find.text('Ders Durumu: Karşı Tarafın Onayı Bekleniyor'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('confirm-lesson')), findsNothing);
  });
}
