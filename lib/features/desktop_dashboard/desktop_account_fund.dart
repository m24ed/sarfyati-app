import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/controllers/session_controller.dart';
import '../accounts/account_fund_selection.dart';
import '../accounts/accounts_page.dart';
import '../treasury/treasury_page.dart';
import 'dashboard_activity.dart';

class DesktopAccountFund extends StatelessWidget {
  const DesktopAccountFund(this.data, {super.key, required this.session});

  final DashboardSnapshot data;
  final SessionController session;

  @override
  Widget build(BuildContext context) => Obx(() {
        final active = selectAccountForFund(
            data.accounts.map((group) => group.account),
            session.activeAccountId);
        return AccountsFinanceOverview(
          desktop: true,
          account: active,
          currentUserUid: data.uid,
          fund: session.fund,
          onOpenFund: active == null
              ? null
              : () {
                  session.chooseAccount(active);
                  Get.to(() => TreasuryPage(account: active));
                },
        );
      });
}
