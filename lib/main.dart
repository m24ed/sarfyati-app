import 'features/wallet/domain/wallet_repository.dart';
import 'core/services/task_reminders.dart';
import 'features/notifications/notifications_controller.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app/sarfiyat_app.dart';
import 'core/controllers/session_controller.dart';

import 'data/app_repository.dart';
import 'features/savings/data/app_savings_repository.dart';
import 'features/savings/domain/savings_repository.dart';
import 'data/local_database_service.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ar');
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );

  final preferences = await SharedPreferences.getInstance();
  final localDatabase = LocalDatabaseService();
  await localDatabase.init();
  Get.put<LocalDatabaseService>(localDatabase, permanent: true);
  final app = Get.put<AppRepository>(AppRepository(), permanent: true);
  Get.put<WalletRepository>(app, permanent: true);
  Get.put<SavingsRepository>(
      AppSavingsRepository(app, recordContribution: app.addSavingsContribution),
      permanent: true);

  Get.put<SessionController>(SessionController(preferences), permanent: true);

  Get.put(NotificationsController(Get.find<AppRepository>(), preferences),
      permanent: true);

  final reminders = TaskReminders();
  Get.put<TaskReminders>(reminders, permanent: true);
  reminders.start(Get.find<AppRepository>());
  runApp(const SarfiyatApp());
}
