import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sarfiyat_app/core/controllers/session_controller.dart';
import 'package:sarfiyat_app/data/app_repository.dart';
import 'package:sarfiyat_app/data/local_database_service.dart';
import 'package:sarfiyat_app/core/widgets/ui_kit.dart';
import 'session_cache_test.dart' show MemoryCache;
import 'package:sarfiyat_app/core/models/domain_models.dart';
import 'package:sarfiyat_app/core/utils/financial_calculations.dart';
import 'package:sarfiyat_app/features/clients/clients_page.dart';

void main() {
  Future<FakeFirebaseFirestore> setupDirectory() async {
    final db = FakeFirebaseFirestore();
    SharedPreferences.setMockInitialValues({});
    Get.put<LocalDatabaseService>(MemoryCache());
    Get.put(AppRepository(
        firestore: db,
        auth: MockFirebaseAuth(
            mockUser: MockUser(uid: 'owner'), signedIn: true)));
    Get.put(SessionController(await SharedPreferences.getInstance()))
            .profile
            .value =
        const AppUserProfile(
            uid: 'owner',
            name: 'Owner',
            email: '',
            role: 'owner',
            accountIds: []);
    addTearDown(Get.reset);
    return db;
  }

  final client = ClientRecord(
    id: 'directory-client',
    name: 'محمد العزيز',
    email: 'client@example.com',
    uid: 'client-uid',
    isVirtual: false,
  );
  final accountClient = ClientRecord(
    id: 'account-client',
    name: client.name,
    email: client.email,
    uid: client.uid,
    isVirtual: false,
    directoryClientId: client.id,
  );
  final account = FinancialAccount(
    id: 'account',
    name: 'حساب الزيارة',
    description: '',
    ownerUid: 'owner',
    ownerName: 'المالك',
    archived: false,
    totalExpenses: 250000,
    createdAt: DateTime(2026, 7, 19),
  );
  final overview = ClientOverview(
    client: client,
    accounts: [
      ClientAccountSummary(
        account: account,
        client: accountClient,
        advancesCount: 2,
        advancesTotal: 500000,
        expensesTotal: 250000,
        remainingBalance: 250000,
        listsCount: 3,
      ),
    ],
  );

  test('client overview totals aggregate financial account details', () {
    expect(overview.accounts.length, 1);
    expect(overview.advancesCount, 2);
    expect(overview.advancesTotal, 500000);
    expect(overview.expensesTotal, 250000);
    expect(overview.remainingBalance, 250000);
    expect(overview.listsCount, 3);
  });

  test('expense list recognizes a client shared by email', () {
    final sharedList = ExpenseListRecordMapper.fromMap('list', {
      'name': 'صرفيات قبل الزيارة',
      'kind': 'regular',
      'createdByUid': 'owner',
      'total': 0,
      'createdAt': DateTime(2026, 7, 20),
      'participantEmails': ['CLIENT@EXAMPLE.COM'],
    });
    final profile = AppUserProfile(
      uid: 'client-uid',
      name: client.name,
      email: 'client@example.com',
      role: 'client',
      accountIds: const ['account'],
    );

    expect(sharedList.isSharedWith(profile), isTrue);
  });

  test('expense list keeps locally added clients by their ids', () {
    final sharedList = ExpenseListRecordMapper.fromMap('list', {
      'name': 'صرفيات قبل الزيارة',
      'kind': 'regular',
      'createdByUid': 'owner',
      'total': 0,
      'createdAt': DateTime(2026, 7, 23),
      'participantClientIds': ['local-client'],
    });

    expect(sharedList.participantClientIds, contains('local-client'));
    expect(sharedList.participantEmails, isEmpty);
  });

  test('client balance status distinguishes remaining money from amount due',
      () {
    final remaining = ClientAccountSummary(
      account: account,
      client: accountClient,
      advancesCount: 1,
      advancesTotal: 500000,
      expensesTotal: 350000,
      remainingBalance: 150000,
      listsCount: 1,
    );
    final due = ClientAccountSummary(
      account: account,
      client: accountClient,
      advancesCount: 1,
      advancesTotal: 500000,
      expensesTotal: 650000,
      remainingBalance: -150000,
      listsCount: 2,
    );

    expect(remaining.hasAmountDue, isFalse);
    expect(remaining.amountDue, 150000);
    expect(due.hasAmountDue, isTrue);
    expect(due.amountDue, 150000);
  });

  test('assigned list belongs to virtual clients by stable client id', () {
    final virtualClient = ClientRecord(
      id: 'virtual-client',
      name: 'علي',
      email: '',
      uid: null,
      isVirtual: true,
    );
    final assigned = ExpenseListRecordMapper.fromMap('assigned-list', {
      'name': 'قائمة مشتريات علي',
      'kind': 'private',
      'createdByUid': 'owner',
      'total': 650000,
      'createdAt': DateTime(2026, 7, 30),
      'participantClientIds': ['virtual-client'],
    });

    expect(expenseListIncludesClient(assigned, virtualClient), isTrue);
  });

  test(
      'virtual client expenses come from assigned sublists, not the parent list',
      () {
    final virtualClient = ClientRecord(
      id: 'virtual-client',
      name: 'علي',
      email: '',
      uid: null,
      isVirtual: true,
    );
    final parentList = ExpenseListRecordMapper.fromMap('parent-list', {
      'name': 'مصاريف يوم الاثنين',
      'kind': 'regular',
      'createdByUid': 'owner',
      'total': 300000,
      'createdAt': DateTime(2026, 7, 30),
      'participantClientIds': ['virtual-client'],
    });
    final assignedSublist = SublistRecord.fromMap('assigned-sublist', {
      'name': 'قائمة مشتريات علي',
      'listId': 'parent-list',
      'createdByUid': 'owner',
      'participantClientIds': ['virtual-client'],
      'total': 177000,
      'createdAt': DateTime(2026, 7, 30),
    });
    final otherSublist = SublistRecord.fromMap('other-sublist', {
      'name': 'قائمة عميل آخر',
      'listId': 'parent-list',
      'createdByUid': 'owner',
      'total': 123000,
      'createdAt': DateTime(2026, 7, 30),
    });
    final assignedExpense = ExpenseRecordMapper.fromMap('assigned-expense', {
      'itemName': 'مشتريات علي',
      'unitPrice': 177000,
      'quantity': 1,
      'total': 177000,
      'date': DateTime(2026, 7, 30),
      'createdByUid': 'owner',
      'listId': 'parent-list',
      'sublistId': 'assigned-sublist',
    });
    final otherExpense = ExpenseRecordMapper.fromMap('other-expense', {
      'itemName': 'مشتريات عميل آخر',
      'unitPrice': 123000,
      'quantity': 1,
      'total': 123000,
      'date': DateTime(2026, 7, 30),
      'createdByUid': 'owner',
      'listId': 'parent-list',
      'sublistId': 'other-sublist',
    });
    final directExpense = ExpenseRecordMapper.fromMap('direct-expense', {
      'itemName': 'مصروف مباشر للمالك',
      'unitPrice': 50000,
      'quantity': 1,
      'total': 50000,
      'date': DateTime(2026, 7, 30),
      'createdByUid': 'owner',
      'listId': 'parent-list',
      'sublistId': '',
    });

    expect(expenseListIncludesClient(parentList, virtualClient), isTrue);
    expect(sublistIncludesClient(assignedSublist, virtualClient), isTrue);
    expect(sublistIncludesClient(otherSublist, virtualClient), isFalse);
    expect(
      expenseIsAttributedToClient(
        expense: assignedExpense,
        client: virtualClient,
        attributedSublists: [assignedSublist],
      ),
      isTrue,
    );
    expect(
      expenseIsAttributedToClient(
        expense: otherExpense,
        client: virtualClient,
        attributedSublists: [assignedSublist],
      ),
      isFalse,
    );
    expect(
      expenseIsAttributedToClient(
        expense: directExpense,
        client: virtualClient,
        attributedSublists: [assignedSublist],
      ),
      isFalse,
    );
  });

  test('email client gets created sublists and only their own direct expenses',
      () {
    final emailClient = ClientRecord(
      id: 'email-client',
      name: 'ماجد',
      email: 'majed@example.com',
      uid: 'majed-uid',
      isVirtual: false,
    );
    final createdSublist = SublistRecord.fromMap('majed-sublist', {
      'name': 'قائمة ماجد',
      'listId': 'parent-list',
      'createdByUid': 'majed-uid',
      'total': 177000,
      'createdAt': DateTime(2026, 7, 30),
    });
    final sublistExpense = ExpenseRecordMapper.fromMap('sublist-expense', {
      'itemName': 'مشتريات القائمة',
      'unitPrice': 177000,
      'quantity': 1,
      'total': 177000,
      'date': DateTime(2026, 7, 30),
      'createdByUid': 'majed-uid',
      'listId': 'parent-list',
      'sublistId': 'majed-sublist',
    });
    final ownerSublistExpense =
        ExpenseRecordMapper.fromMap('owner-sublist-expense', {
      'itemName': 'مصروف أضافه المالك',
      'unitPrice': 50000,
      'quantity': 1,
      'total': 50000,
      'date': DateTime(2026, 7, 30),
      'createdByUid': 'owner',
      'listId': 'parent-list',
      'sublistId': 'majed-sublist',
    });
    final ownDirectExpense = ExpenseRecordMapper.fromMap('own-direct', {
      'itemName': 'مصروف مباشر لماجد',
      'unitPrice': 25000,
      'quantity': 1,
      'total': 25000,
      'date': DateTime(2026, 7, 30),
      'createdByUid': 'majed-uid',
      'listId': 'parent-list',
      'sublistId': '',
    });
    final ownerDirectExpense = ExpenseRecordMapper.fromMap('owner-direct', {
      'itemName': 'مصروف مباشر للمالك',
      'unitPrice': 90000,
      'quantity': 1,
      'total': 90000,
      'date': DateTime(2026, 7, 30),
      'createdByUid': 'owner',
      'listId': 'parent-list',
      'sublistId': '',
    });

    expect(sublistIncludesClient(createdSublist, emailClient), isTrue);
    expect(
      expenseIsAttributedToClient(
        expense: sublistExpense,
        client: emailClient,
        attributedSublists: [createdSublist],
      ),
      isTrue,
    );
    expect(
      expenseIsAttributedToClient(
        expense: ownerSublistExpense,
        client: emailClient,
        attributedSublists: [createdSublist],
      ),
      isFalse,
    );
    expect(
      expenseIsAttributedToClient(
        expense: ownDirectExpense,
        client: emailClient,
        attributedSublists: [createdSublist],
      ),
      isTrue,
    );
    expect(
      expenseIsAttributedToClient(
        expense: ownerDirectExpense,
        client: emailClient,
        attributedSublists: [createdSublist],
      ),
      isFalse,
    );
  });

  test('assigned private expenses reduce the virtual client advance', () {
    final virtualClient = ClientRecord(
      id: 'private-client',
      name: 'علي',
      email: '',
      uid: null,
      isVirtual: true,
    );
    final privateList = ExpenseListRecordMapper.fromMap('private-list', {
      'name': 'المصروف الخاص',
      'kind': 'private',
      'createdByUid': 'owner',
      'total': 177000,
      'createdAt': DateTime(2026, 7, 30),
    });
    final assignedSublist = SublistRecord.fromMap('private-sublist', {
      'name': 'مشتريات علي الخاصة',
      'listId': privateList.id,
      'createdByUid': 'owner',
      'participantClientIds': [virtualClient.id],
      'total': 177000,
      'createdAt': DateTime(2026, 7, 30),
    });
    final expense = ExpenseRecordMapper.fromMap('private-expense', {
      'itemName': 'مشتريات خاصة',
      'unitPrice': 177000,
      'quantity': 1,
      'total': 177000,
      'date': DateTime(2026, 7, 30),
      'createdByUid': 'owner',
      'listId': privateList.id,
      'sublistId': assignedSublist.id,
      'kind': 'private',
    });

    final isAttributed = expenseIsAttributedToClient(
      expense: expense,
      client: virtualClient,
      attributedSublists: [assignedSublist],
    );
    final remaining = calculateClientRemainingBalance(
      advancesTotal: 500000,
      attributedExpensesTotal: isAttributed ? expense.total : 0,
    );

    expect(privateList.kind, ListKind.private);
    expect(isAttributed, isTrue);
    expect(remaining, 323000);
  });

  testWidgets('add client stays at the bottom after removing the last client',
      (tester) async {
    final db = await setupDirectory();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final owner = db.doc('users/owner');
    await owner.set({
      'customerDirectory': [
        {'id': 'client', 'name': 'علي', 'isVirtual': true}
      ]
    });
    await tester.pumpWidget(const GetMaterialApp(home: ClientsPage()));
    await tester.pumpAndSettle();
    expect(find.text('علي'), findsOneWidget);
    final button = find.byType(AppBottomActionButton);
    final initial = tester.getRect(button);
    await owner.update({'customerDirectory': []});
    await tester.pumpAndSettle();
    expect(tester.getRect(button), initial);
    expect(initial.bottom, 844 - 20);
    expect(tester.getBottomLeft(find.byType(EmptyState)).dy,
        lessThan(initial.top));
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('اسم العميل'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('purchases above the advance are owed to the client',
      (tester) async {
    final db = await setupDirectory();
    await db.doc('accounts/account/clients/c').set({
      'name': 'علي',
      'uid': 'client',
      'email': 'client@example.com',
      'isVirtual': false,
    });
    await db.doc('accounts/account/advances/a').set({
      'direction': 'granted',
      'clientId': 'c',
      'amount': 500000,
    });
    await db.doc('accounts/account/lists/l').set({
      'kind': 'regular',
      'name': 'مشتريات',
      'participantClientIds': ['c'],
    });
    final purchase = db.doc('accounts/account/expenses/e');
    await purchase.set({
      'createdByUid': 'client',
      'clientId': 'c',
      'listId': 'l',
      'total': 650000,
      'date': DateTime(2026)
    });
    await tester.pumpWidget(
        GetMaterialApp(home: Scaffold(body: ClientsContent(account: account))));
    await tester.pumpAndSettle();
    expect(find.text('يطلب 150,000 د.ع'), findsOneWidget);
    await purchase.update({'total': 500000});
    await tester.pumpAndSettle();
    expect(find.text('الحساب متوازن'), findsOneWidget);
    await purchase.update({'total': 350000});
    await tester.pumpAndSettle();
    expect(find.text('المتبقي لديه: 150,000 د.ع'), findsOneWidget);
    await db.doc('accounts/account/clients/c').delete();
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(find.byType(EmptyState)).dy,
        lessThan(tester.getTopLeft(find.byType(AppBottomActionButton)).dy));
  });

  testWidgets('client detail shows account, advances, lists and remaining',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: DirectoryClientDetailPage(overview: overview)),
    );

    expect(find.text('محمد العزيز'), findsWidgets);
    expect(find.text('حساب الزيارة'), findsOneWidget);
    expect(find.text('إجمالي السلف (2)'), findsOneWidget);
    expect(find.text('المتبقي لديه'), findsOneWidget);
    expect(find.text('القوائم المحتسبة'), findsNWidgets(2));
    expect(find.text('3'), findsWidgets);
    expect(find.textContaining('500,000'), findsWidgets);
    expect(find.textContaining('250,000'), findsWidgets);
  });
}
