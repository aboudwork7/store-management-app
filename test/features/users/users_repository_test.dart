import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:store/core/database/app_database.dart';
import 'package:store/core/errors/exceptions.dart';

import 'package:store/features/users/data/dao/user_override_dao.dart';
import 'package:store/features/users/data/datasources/users_remote_datasource.dart';
import 'package:store/features/users/data/models/address_model.dart';
import 'package:store/features/users/data/models/user_model.dart';
import 'package:store/features/users/data/repositories/users_repository.dart';

class MockUsersRemoteDataSource extends Mock
    implements UsersRemoteDataSource {}

void main() {
  late AppDatabase database;
  late UserOverrideDao dao;
  late MockUsersRemoteDataSource remote;
  late UsersRepository repository;

  const accountId = 1;

  const alice = UserModel(
    recordKey: 'remote:1',
    remoteId: 1,
    firstName: 'Alice',
    lastName: 'Smith',
    username: 'alice',
    email: 'alice@example.com',
    gender: 'female',
    role: 'admin',
    age: 40,
  );

  const bob = UserModel(
    recordKey: 'remote:2',
    remoteId: 2,
    firstName: 'Bob',
    lastName: 'Brown',
    username: 'bob',
    email: 'bob@example.com',
    gender: 'male',
    role: 'user',
    age: 20,
  );

  const zara = UserModel(
    recordKey: 'local:zara',
    firstName: 'Zara',
    lastName: 'Ali',
    username: 'zara',
    email: 'zara@example.com',
    phone: '123456789',
    gender: 'female',
    role: 'user',
  );

  UsersPage page(
    List<UserModel> users, {
    int skip = 0,
    int limit = 50,
    int? total,
  }) {
    return UsersPage(
      users: users,
      total: total ?? users.length,
      skip: skip,
      limit: limit,
    );
  }

  void stubMergedPage(
    List<UserModel> users,
  ) {
    when(
      () => remote.fetchUsers(
        limit: 50,
        skip: 0,
        query: '',
        gender: '',
        role: '',
      ),
    ).thenAnswer(
      (_) async => page(users),
    );
  }

  final validationError = isA<ApiException>().having(
    (error) => error.type,
    'type',
    ApiErrorType.validation,
  );

  final notFoundError = isA<ApiException>().having(
    (error) => error.type,
    'type',
    ApiErrorType.notFound,
  );

  setUpAll(() {
    sqfliteFfiInit();

    registerFallbackValue(alice);
  });

  setUp(() async {
    database = AppDatabase(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );

    await database.initialize();

    dao = UserOverrideDao(database);

    remote = MockUsersRemoteDataSource();

    repository = UsersRepository(
      remote,
      dao,
      accountId: accountId,
    );
  });

  tearDown(() async {
    await database.close();
  });

  group('UsersRepository - Fetch users', () {
    // 1. Direct API search and pagination.

    test('fetches users with search and pagination', () async {
      when(
        () => remote.fetchUsers(
          limit: 10,
          skip: 10,
          query: 'Alice',
          gender: '',
          role: '',
          sort: UserSort.nameAsc,
        ),
      ).thenAnswer(
        (_) async => page(
          [alice],
          skip: 10,
          limit: 10,
          total: 30,
        ),
      );

      final result = await repository.fetchUsers(
        limit: 10,
        skip: 10,
        query: ' Alice ',
        sort: UserSort.nameAsc,
      );

      expect(result.users, [alice]);
      expect(result.total, 30);
      expect(result.nextSkip, 11);
      expect(result.hasMore, isTrue);
    });

    // 2. Filter by gender.

    test('filters users by gender', () async {
      when(
        () => remote.fetchUsers(
          gender: 'female',
          role: '',
        ),
      ).thenAnswer(
        (_) async => page([alice]),
      );

      final result = await repository.fetchUsers(
        gender: ' Female ',
      );

      expect(result.users, [alice]);
    });

    // 3. Filter by role.

    test('filters users by role', () async {
      when(
        () => remote.fetchUsers(
          gender: '',
          role: 'admin',
        ),
      ).thenAnswer(
        (_) async => page([alice]),
      );

      final result = await repository.fetchUsers(
        role: ' ADMIN ',
      );

      expect(result.users, [alice]);
      expect(result.total, 1);
    });

    // 4. Merge local users and remote overrides.

    test('merges users and excludes deleted records', () async {
      final updatedAlice = alice.copyWith(
        firstName: 'Updated Alice',
      );

      await dao.saveUser(
        accountId: accountId,
        user: updatedAlice,
      );

      await dao.saveUser(
        accountId: accountId,
        user: zara,
      );

      await dao.markDeleted(
        accountId: accountId,
        recordKey: bob.recordKey,
        remoteId: bob.remoteId,
      );

      stubMergedPage([alice, bob]);

      final result = await repository.fetchUsers(
        limit: 0,
      );

      expect(
        result.users,
        [updatedAlice, zara],
      );

      expect(result.total, 2);
    });

    // 5. Combine multiple filters.

    test('combines search gender and role filters', () async {
      when(
        () => remote.fetchUsers(
          limit: 50,
          skip: 0,
          query: 'example',
          gender: null,
          role: null,
        ),
      ).thenAnswer(
        (_) async => page([alice, bob]),
      );

      final result = await repository.fetchUsers(
        query: 'example',
        gender: 'female',
        role: 'admin',
      );

      expect(result.users, [alice]);
      expect(result.total, 1);
    });

    // 6. Collect multiple remote pages.

    test('collects remote pages before merging', () async {
      await dao.saveUser(
        accountId: accountId,
        user: zara,
      );

      when(
        () => remote.fetchUsers(
          limit: 50,
          skip: 0,
          query: '',
          gender: '',
          role: '',
        ),
      ).thenAnswer(
        (_) async => page(
          [alice],
          total: 2,
        ),
      );

      when(
        () => remote.fetchUsers(
          limit: 50,
          skip: 1,
          query: '',
          gender: '',
          role: '',
        ),
      ).thenAnswer(
        (_) async => page(
          [bob],
          skip: 1,
          total: 2,
        ),
      );

      final result = await repository.fetchUsers(
        limit: 0,
      );

      expect(
        result.users,
        [alice, bob, zara],
      );

      expect(result.total, 3);
    });

    // 7-10. Sorting cases.

    final sortingCases = {
      UserSort.nameAsc: [
        alice,
        bob,
        zara,
      ],
      UserSort.nameDesc: [
        zara,
        bob,
        alice,
      ],
      UserSort.ageAsc: [
        bob,
        alice,
        zara,
      ],
      UserSort.ageDesc: [
        alice,
        bob,
        zara,
      ],
    };

    for (final entry in sortingCases.entries) {
      test('sorts users using ${entry.key.name}', () async {
        await dao.saveUser(
          accountId: accountId,
          user: zara,
        );

        stubMergedPage([alice, bob]);

        final result = await repository.fetchUsers(
          limit: 0,
          sort: entry.key,
        );

        expect(result.users, entry.value);
      });
    }

    // 11. Search local user fields.

    test('searches local users by name email and phone', () async {
      await dao.saveUser(
        accountId: accountId,
        user: zara,
      );

      for (final query in [
        'ZARA ALI',
        'zara@example.com',
        '123456789',
      ]) {
        when(
          () => remote.fetchUsers(
            limit: 50,
            skip: 0,
            query: query,
            gender: null,
            role: null,
          ),
        ).thenAnswer(
          (_) async => page([]),
        );

        final result = await repository.fetchUsers(
          query: query,
        );

        expect(result.users, [zara]);
      }
    });

    // 12. Cached pagination.

    test('reuses snapshot for subsequent pages', () async {
      await dao.saveUser(
        accountId: accountId,
        user: zara,
      );

      stubMergedPage([alice, bob]);

      final firstPage = await repository.fetchUsers(
        limit: 1,
      );

      final secondPage = await repository.fetchUsers(
        limit: 1,
        skip: 1,
      );

      expect(firstPage.users, [alice]);
      expect(secondPage.users, [bob]);
      expect(firstPage.total, 3);
      expect(secondPage.total, 3);

      verify(
        () => remote.fetchUsers(
          limit: 50,
          skip: 0,
          query: '',
          gender: '',
          role: '',
        ),
      ).called(1);
    });

    // 13. Invalidate snapshot after update.

    test('invalidates cached users after update', () async {
      await dao.saveUser(
        accountId: accountId,
        user: zara,
      );

      stubMergedPage([alice]);

      await repository.fetchUsers(
        limit: 1,
      );

      final updatedZara = zara.copyWith(
        firstName: 'Updated Zara',
      );

      await repository.updateUser(updatedZara);

      final result = await repository.fetchUsers(
        limit: 1,
        skip: 1,
      );

      expect(result.users, [updatedZara]);

      verify(
        () => remote.fetchUsers(
          limit: 50,
          skip: 0,
          query: '',
          gender: '',
          role: '',
        ),
      ).called(2);
    });

    // 14. Account isolation.

    test('isolates local users between accounts', () async {
      await dao.saveUser(
        accountId: 2,
        user: zara,
      );

      when(
        () => remote.fetchUsers(
          gender: '',
          role: '',
        ),
      ).thenAnswer(
        (_) async => page([alice]),
      );

      final result = await repository.fetchUsers();

      expect(result.users, [alice]);

      await expectLater(
        repository.getUserByKey(zara.recordKey),
        throwsA(notFoundError),
      );

      expect(
        await dao.getAll(accountId: accountId),
        isEmpty,
      );

      expect(
        await dao.getAll(accountId: 2),
        hasLength(1),
      );
    });
  });

  group('UsersRepository - User details', () {
    // 15. Retrieve local user.

    test('returns locally saved user', () async {
      await dao.saveUser(
        accountId: accountId,
        user: zara,
      );

      final result = await repository.getUserByKey(
        zara.recordKey,
      );

      expect(result, zara);

      verifyZeroInteractions(remote);
    });

    // 16. Deleted user.

    test('rejects deleted remote user without API request', () async {
      await dao.markDeleted(
        accountId: accountId,
        recordKey: alice.recordKey,
        remoteId: alice.remoteId,
      );

      await expectLater(
        repository.getUserByKey(alice.recordKey),
        throwsA(notFoundError),
      );

      verifyZeroInteractions(remote);
    });

    // 17. Retrieve remote user.

    test('fetches remote user when no override exists', () async {
      when(
        () => remote.fetchUserById(1),
      ).thenAnswer((_) async => alice);

      final result = await repository.getUserByKey(
        'remote:1',
      );

      expect(result, alice);

      verify(
        () => remote.fetchUserById(1),
      ).called(1);
    });

    // 18. Invalid user keys.

    test('rejects invalid user keys', () async {
      for (final key in [
        '',
        'invalid',
        'remote:0',
        'remote:abc',
        'local:missing',
      ]) {
        await expectLater(
          repository.getUserByKey(key),
          throwsA(notFoundError),
        );
      }

      verifyZeroInteractions(remote);
    });
  });

  group('UsersRepository - Mutations', () {
    // 19. Add new user.

    test('adds user and saves normalized local record', () async {
      when(
        () => remote.addUser(any()),
      ).thenAnswer((_) async {});

      final result = await repository.addUser(
        firstName: '  Ahmed  ',
        lastName: '  Ali  ',
        email: ' ahmed@example.com ',
        gender: ' MALE ',
        role: ' USER ',
        age: 25,
        address: const AddressModel(
          city: 'Test City',
          country: 'Test Country',
        ),
      );

      expect(result.firstName, 'Ahmed');
      expect(result.lastName, 'Ali');
      expect(result.fullName, 'Ahmed Ali');
      expect(result.email, 'ahmed@example.com');
      expect(result.gender, 'male');
      expect(result.role, 'user');
      expect(result.age, 25);
      expect(result.address.city, 'Test City');
      expect(result.isLocal, isTrue);
      expect(result.remoteId, isNull);

      expect(
        result.recordKey,
        startsWith('local:'),
      );

      final stored = await dao.getOverride(
        accountId: accountId,
        recordKey: result.recordKey,
      );

      expect(stored?.user, result);

      verify(
        () => remote.addUser(result),
      ).called(1);
    });

    // 20. Add failure.

    test('does not save user when remote add fails', () async {
      when(
        () => remote.addUser(any()),
      ).thenThrow(
        const ApiException(
          type: ApiErrorType.connection,
        ),
      );

      await expectLater(
        repository.addUser(
          firstName: 'Ahmed',
          lastName: 'Ali',
          email: 'ahmed@example.com',
        ),
        throwsA(isA<ApiException>()),
      );

      expect(
        await dao.getAll(accountId: accountId),
        isEmpty,
      );
    });

    // 21. Update local user.

    test('updates local user without remote request', () async {
      await dao.saveUser(
        accountId: accountId,
        user: zara,
      );

      final updated = zara.copyWith(
        firstName: 'Updated Zara',
        age: 30,
      );

      final result = await repository.updateUser(
        updated,
      );

      expect(result, updated);

      final stored = await dao.getOverride(
        accountId: accountId,
        recordKey: zara.recordKey,
      );

      expect(stored?.user, updated);

      verifyZeroInteractions(remote);
    });

    // 22. Update remote user.

    test('updates remote user and saves local override', () async {
      final updated = alice.copyWith(
        firstName: 'Updated Alice',
        clearAge: true,
      );

      when(
        () => remote.updateUser(updated),
      ).thenAnswer((_) async {});

      final result = await repository.updateUser(
        updated,
      );

      expect(result, updated);
      expect(result.age, isNull);

      final stored = await dao.getOverride(
        accountId: accountId,
        recordKey: alice.recordKey,
      );

      expect(stored?.user, updated);
      expect(stored?.user?.age, isNull);
      expect(stored?.remoteId, 1);

      verify(
        () => remote.updateUser(updated),
      ).called(1);
    });

    // 23. Delete local user.

    test('deletes local user without remote request', () async {
      await dao.saveUser(
        accountId: accountId,
        user: zara,
      );

      await repository.deleteUser(zara);

      final stored = await dao.getOverride(
        accountId: accountId,
        recordKey: zara.recordKey,
      );

      expect(stored?.isDeleted, isTrue);

      await expectLater(
        repository.getUserByKey(zara.recordKey),
        throwsA(notFoundError),
      );

      verifyZeroInteractions(remote);
    });

    // 24. Delete remote user.

    test('deletes remote user and saves deletion marker', () async {
      when(
        () => remote.deleteUser(1),
      ).thenAnswer((_) async {});

      await repository.deleteUser(alice);

      final stored = await dao.getOverride(
        accountId: accountId,
        recordKey: alice.recordKey,
      );

      expect(stored?.isDeleted, isTrue);
      expect(stored?.remoteId, 1);

      verify(
        () => remote.deleteUser(1),
      ).called(1);
    });
  });

  group('UsersRepository - Validation and errors', () {
    // 25. Validate user information.

    test('rejects invalid user data', () async {
      final invalidUsers = [
        alice.copyWith(firstName: ''),
        alice.copyWith(lastName: ' '),
        alice.copyWith(email: ''),
        alice.copyWith(email: 'invalid-email'),
        alice.copyWith(age: -1),
        alice.copyWith(role: 'invalid-role'),
        alice.copyWith(gender: 'invalid-gender'),
      ];

      for (final user in invalidUsers) {
        await expectLater(
          repository.updateUser(user),
          throwsA(validationError),
        );
      }

      expect(
        await dao.getAll(accountId: accountId),
        isEmpty,
      );

      verifyZeroInteractions(remote);
    });

    // 26. Invalid pagination.

    test('rejects negative pagination values', () async {
      await expectLater(
        repository.fetchUsers(limit: -1),
        throwsA(isA<ArgumentError>()),
      );

      await expectLater(
        repository.fetchUsers(skip: -1),
        throwsA(isA<ArgumentError>()),
      );

      verifyZeroInteractions(remote);
    });

    // 27. Cancelled requests.

    test('rejects cancelled requests', () async {
      final cancelToken = CancelToken();

      cancelToken.cancel('Test cancellation');

      await expectLater(
        repository.fetchUsers(
          cancelToken: cancelToken,
        ),
        throwsA(
          isA<ApiException>().having(
            (error) => error.type,
            'type',
            ApiErrorType.cancelled,
          ),
        ),
      );

      verifyZeroInteractions(remote);
    });

    // 28. Connection errors.

    test('propagates connection errors', () async {
      when(
        () => remote.fetchUsers(
          gender: '',
          role: '',
        ),
      ).thenThrow(
        const ApiException(
          type: ApiErrorType.connection,
        ),
      );

      await expectLater(
        repository.fetchUsers(),
        throwsA(
          isA<ApiException>().having(
            (error) => error.type,
            'type',
            ApiErrorType.connection,
          ),
        ),
      );
    });
  });
}