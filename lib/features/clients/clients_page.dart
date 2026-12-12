import 'package:solar_icons/solar_icons.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/controllers/session_controller.dart';
import '../../core/models/domain_models.dart';
import '../../core/services/pdf_export_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/pdf_preview_page.dart';
import '../../core/widgets/desktop_detail_workspace.dart';
import '../../core/widgets/desktop_glass.dart';
import 'desktop_clients_table.dart';
import '../../core/widgets/ui_kit.dart';
import '../../data/app_repository.dart';

class ClientsPage extends StatelessWidget {
  const ClientsPage({super.key});

  @override
  Widget build(BuildContext context) => isDesktopDashboard
      ? const DesktopFeaturePage(
          title: 'دليل العملاء',
          section: 'الحسابات والصناديق',
          body: _DirectoryClientsContent())
      : const Scaffold(
          appBar: _ClientsAppBar(),
          body: _DirectoryClientsContent(),
        );
}

class _ClientsAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _ClientsAppBar();
  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) => AppBar(title: const Text('العملاء'));
}

class _DirectoryClientsContent extends StatelessWidget {
  const _DirectoryClientsContent();

  @override
  Widget build(BuildContext context) {
    final repository = Get.find<AppRepository>();
    final profile = Get.find<SessionController>().profile.value!;
    return StreamBuilder<List<ClientRecord>>(
      stream: repository.watchDirectoryClients(),
      builder: (context, snapshot) {
        final clients = snapshot.data ?? const <ClientRecord>[];
        final content = !snapshot.hasData
            ? const Center(child: CircularProgressIndicator())
            : clients.isEmpty
                ? const SingleChildScrollView(
                    child: EmptyState(
                    icon: SolarIconsOutline.userId,
                    title: 'دليل العملاء فارغ',
                    message:
                        'أضف عملاءك هنا، ثم اختر منهم عند ربط عميل بأي حساب مالي.',
                  ))
                : StreamBuilder<List<FinancialAccount>>(
                    stream: repository.watchAccounts(profile),
                    builder: (context, accountsSnapshot) {
                      final ownedAccounts = (accountsSnapshot.data ??
                              const <FinancialAccount>[])
                          .where((account) => account.ownerUid == profile.uid)
                          .toList();
                      if (!accountsSnapshot.hasData) {
                        return _ClientOverviewList(
                          clients: clients,
                          onDelete: (client) => _delete(repository, client),
                          loading: true,
                        );
                      }
                      return FutureBuilder<List<ClientOverview>>(
                        future: repository.loadClientOverviews(
                          directoryClients: clients,
                          ownedAccounts: ownedAccounts,
                        ),
                        builder: (context, overviewSnapshot) {
                          final overviews = overviewSnapshot.data ??
                              clients
                                  .map((client) => ClientOverview(
                                        client: client,
                                        accounts: const [],
                                      ))
                                  .toList();
                          return _ClientOverviewList(
                            clients: clients,
                            overviews: overviews,
                            onDelete: (client) => _delete(repository, client),
                            loading: overviewSnapshot.connectionState !=
                                ConnectionState.done,
                          );
                        },
                      );
                    },
                  );
        if (isDesktopDashboard) {
          final add = FilledButton.icon(
              onPressed: () => _add(context, repository),
              icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
              label: const Text('إضافة عميل إلى الدليل'));
          if (snapshot.hasError || (snapshot.hasData && clients.isEmpty)) {
            return ListView(children: [
              DesktopEmptyPanel(
                icon: snapshot.hasError
                    ? Icons.cloud_off_outlined
                    : Icons.groups_outlined,
                title: snapshot.hasError
                    ? 'تعذر تحميل الدليل'
                    : 'دليل العملاء فارغ',
                message: snapshot.hasError
                    ? 'تحقق من الاتصال ثم أعد فتح الدليل.'
                    : 'أضف عميلاً هنا لتتمكن من ربطه بالحسابات المالية.',
                action: snapshot.hasError ? null : add,
              )
            ]);
          }
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                add,
                const SizedBox(height: 12),
                Expanded(child: content),
              ]);
        }
        return _MobileClientsLayout(
          label: 'إضافة عميل إلى الدليل',
          onAdd: () => _add(context, repository),
          child: content,
        );
      },
    );
  }

  Future<void> _add(
    BuildContext context,
    AppRepository repository,
  ) async {
    final draft = await _showClientForm(context);
    if (draft == null) return;
    try {
      await repository.addDirectoryClient(
        name: draft.name,
        email: draft.email,
      );
      showSuccess('تمت إضافة العميل إلى دليلك الشخصي');
    } catch (error) {
      showFailure(error);
    }
  }

  Future<void> _delete(
    AppRepository repository,
    ClientRecord client,
  ) async {
    final confirmed = await confirmAction(
      title: 'حذف العميل من الدليل؟',
      message:
          'سيُحذف «${client.name}» من دليلك فقط، ولن تتأثر الحسابات أو السجلات المالية المرتبطة به.',
      confirmLabel: 'حذف',
      danger: true,
    );
    if (!confirmed) return;
    try {
      await repository.deleteDirectoryClient(client.id);
      showSuccess('تم حذف العميل من الدليل');
    } catch (error) {
      showFailure(error);
    }
  }
}

class _MobileClientsLayout extends StatelessWidget {
  const _MobileClientsLayout({
    required this.label,
    required this.onAdd,
    required this.child,
  });

  final String label;
  final VoidCallback onAdd;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Expanded(child: child),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: AppBottomActionButton(
              onPressed: onAdd,
              icon: SolarIconsOutline.userPlusRounded,
              label: label,
            ),
          ),
        ],
      );
}

class _ClientOverviewList extends StatelessWidget {
  const _ClientOverviewList({
    required this.clients,
    required this.onDelete,
    this.overviews = const [],
    this.loading = false,
  });

  final List<ClientRecord> clients;
  final List<ClientOverview> overviews;
  final ValueChanged<ClientRecord> onDelete;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final byId = {
      for (final overview in overviews) overview.client.id: overview
    };
    if (isDesktopDashboard) {
      ClientOverview overview(ClientRecord client) =>
          byId[client.id] ?? ClientOverview(client: client, accounts: const []);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('${clients.length} عميل في الدليل'),
                OutlinedButton.icon(
                    onPressed:
                        loading ? null : () => _previewAllClients(overviews),
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                    label: const Text('كشف العملاء')),
              ],
            )),
        Expanded(
            child: DesktopClientsTable(
          rows: [
            for (final client in clients)
              (
                client: client,
                photo: overview(client).photoUrl,
                advance: loading ? null : overview(client).advancesTotal,
                expenses: loading ? null : overview(client).expensesTotal,
                balance: loading ? null : overview(client).remainingBalance
              )
          ],
          onOpen: (client) => Get.to(
              () => DirectoryClientDetailPage(overview: overview(client))),
          onRemove: onDelete,
        )),
      ]);
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      itemCount: clients.length + 1,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        if (index == 0) {
          return _ClientsDirectoryHeader(
            clientsCount: clients.length,
            linkedAccountsCount: overviews.fold<int>(
              0,
              (total, overview) => total + overview.accounts.length,
            ),
            loading: loading,
            onExport: () => _previewAllClients(overviews),
          );
        }
        final client = clients[index - 1];
        final overview = byId[client.id] ??
            ClientOverview(client: client, accounts: const []);
        return _DirectoryClientCard(
          overview: overview,
          onDelete: () => onDelete(client),
        );
      },
    );
  }

  Future<void> _previewAllClients(List<ClientOverview> items) async {
    try {
      final bytes = await PdfExportService.buildClientsReport(
        clients: items,
        generatedAt: DateTime.now(),
      );
      await Get.to(
        () => AppPdfPreviewPage(
          title: 'كشف العملاء',
          bytes: bytes,
          filename: 'clients-report.pdf',
        ),
      );
    } catch (error) {
      showFailure(error);
    }
  }
}

class _ClientsDirectoryHeader extends StatelessWidget {
  const _ClientsDirectoryHeader({
    required this.clientsCount,
    required this.linkedAccountsCount,
    required this.loading,
    required this.onExport,
  });

  final int clientsCount;
  final int linkedAccountsCount;
  final bool loading;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.navy,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: .20),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .14),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(SolarIconsOutline.usersGroupRounded,
                  color: Colors.white),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'دليل العملاء',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$clientsCount عميل • $linkedAccountsCount ارتباط مالي',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'استخراج بيانات العملاء PDF',
              onPressed: loading ? null : onExport,
              style: IconButton.styleFrom(
                foregroundColor: Colors.white,
                disabledForegroundColor: Colors.white38,
                backgroundColor: Colors.white.withValues(alpha: .14),
              ),
              icon: loading
                  ? const Icon(SolarIconsOutline.fileDownload)
                  : const Icon(SolarIconsOutline.fileDownload),
            ),
          ],
        ),
      );
}

class _DirectoryClientCard extends StatelessWidget {
  const _DirectoryClientCard({
    required this.overview,
    required this.onDelete,
  });

  final ClientOverview overview;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final client = overview.client;
    return SoftCard(
      onTap: () => Get.to(
        () => DirectoryClientDetailPage(overview: overview),
      ),
      child: Row(
        children: [
          UserAvatar(
            name: client.name,
            photoUrl: overview.photoUrl,
            radius: 25,
            borderColor: AppColors.border,
            borderWidth: 1.5,
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  client.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 3),
                Text(
                  client.email.isEmpty ? 'عميل في الدليل الشخصي' : client.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.outline,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(SolarIconsOutline.menuDots),
            tooltip: 'خيارات العميل',
            onSelected: (value) {
              if (value == 'delete') onDelete();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(SolarIconsOutline.trashBinMinimalistic),
                    SizedBox(width: 8),
                    Text('حذف من الدليل'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ClientStatTile extends StatelessWidget {
  const _ClientStatTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .075),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: color.withValues(alpha: .12)),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: color.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon,
                  color: AppColors.foreground(context, color), size: 24),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.outline,
                      fontSize: 9.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.foreground(context, color),
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _ClientMetric extends StatelessWidget {
  const _ClientMetric({
    required this.label,
    required this.value,
    this.color,
  });

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.outline,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color:
                  color == null ? null : AppColors.foreground(context, color!),
              fontWeight: FontWeight.w800,
              fontSize: 14,
            ),
          ),
        ],
      );
}

class DirectoryClientDetailPage extends StatelessWidget {
  const DirectoryClientDetailPage({super.key, required this.overview});

  final ClientOverview overview;

  @override
  Widget build(BuildContext context) {
    final client = overview.client;
    final actions = <Widget>[
      IconButton(
        tooltip: 'استخراج بيانات العميل PDF',
        onPressed: () => _previewClientPdf(overview),
        icon: const Icon(SolarIconsOutline.fileDownload),
      ),
    ];
    final body = ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        SoftCard(
          child: Row(
            children: [
              UserAvatar(
                name: client.name,
                photoUrl: overview.photoUrl,
                radius: 34,
                borderColor: AppColors.border,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      client.name,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 5),
                    Text(
                      client.email.isEmpty ? 'عميل افتراضي' : client.email,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('مرتبط بـ ${overview.accounts.length} حساب مالي'),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SoftCard(
          color: AppColors.primary.withValues(alpha: .08),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _ClientStatTile(
                      icon: SolarIconsOutline.banknote,
                      label: 'إجمالي السلف (${overview.advancesCount})',
                      value: formatAmount(overview.advancesTotal),
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: _ClientStatTile(
                      icon: SolarIconsOutline.wallet,
                      label: overview.remainingBalance < 0
                          ? 'يطلب'
                          : 'المتبقي لديه',
                      value: formatAmount(overview.remainingBalance.abs()),
                      color: AppColors.secondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _ClientStatTile(
                      icon: SolarIconsOutline.billList,
                      label: 'القوائم المحتسبة',
                      value: '${overview.listsCount}',
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: _ClientStatTile(
                      icon: SolarIconsOutline.billList,
                      label: 'مجموع صرفياته',
                      value: formatAmount(overview.expensesTotal),
                      color: AppColors.danger,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 26),
        const SectionTitle('الحسابات المالية المرتبطة'),
        const SizedBox(height: 10),
        if (overview.accounts.isEmpty)
          const EmptyState(
            icon: SolarIconsOutline.wallet,
            title: 'غير مرتبط بحساب مالي',
            message: 'أضف العميل إلى أحد الحسابات لتظهر تفاصيله المالية.',
          )
        else
          ...overview.accounts.map(
            (summary) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SoftCard(
                onTap: () => Get.to(
                  () => ClientDetailPage(
                    account: summary.account,
                    client: summary.client,
                    summary: summary,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const IconBadge(SolarIconsOutline.wallet),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            summary.account.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        const Icon(SolarIconsOutline.altArrowLeft),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _ClientStatTile(
                            icon: SolarIconsOutline.banknote,
                            label: 'السلف المستلمة (${summary.advancesCount})',
                            value: formatAmount(summary.advancesTotal),
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: _ClientStatTile(
                            icon: SolarIconsOutline.wallet,
                            label: summary.hasAmountDue ? 'يطلب' : 'المتبقي',
                            value: formatAmount(summary.remainingBalance.abs()),
                            color: AppColors.secondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _ClientStatTile(
                            icon: SolarIconsOutline.billList,
                            label: 'القوائم المحتسبة',
                            value: '${summary.listsCount}',
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: _ClientStatTile(
                            icon: SolarIconsOutline.billList,
                            label: 'مصاريف العميل',
                            value: formatAmount(summary.expensesTotal),
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
    if (isDesktopDashboard) {
      return DesktopFeaturePage(
        title: client.name,
        section: 'دليل العملاء',
        actions: actions,
        body: DesktopGlass(
            child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1050), child: body),
        )),
      );
    }
    return Scaffold(
        appBar: AppBar(title: Text(client.name), actions: actions), body: body);
  }

  Future<void> _previewClientPdf(ClientOverview item) async {
    try {
      final bytes = await PdfExportService.buildClientReport(
        overview: item,
        generatedAt: DateTime.now(),
      );
      await Get.to(
        () => AppPdfPreviewPage(
          title: 'بيانات ${item.client.name}',
          bytes: bytes,
          filename: 'client-${item.client.id}.pdf',
        ),
      );
    } catch (error) {
      showFailure(error);
    }
  }
}

class ClientsContent extends StatelessWidget {
  const ClientsContent({
    super.key,
    required this.account,
    this.embedded = false,
  });
  final FinancialAccount account;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final repository = Get.find<AppRepository>();
    final profile = Get.find<SessionController>().profile.value!;
    final isAccountOwner = account.ownerUid == profile.uid;
    return StreamBuilder<List<ClientRecord>>(
      stream: repository.watchClients(
        account.id,
        addedByUid: isAccountOwner ? null : profile.uid,
      ),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final clients = snapshot.data!;
        return StreamBuilder<List<ClientAccountSummary>>(
          stream: isAccountOwner
              ? repository.watchAccountClientSummaries(account)
              : Stream.value(const <ClientAccountSummary>[]),
          builder: (context, summariesSnapshot) {
            final summaries = {
              for (final summary
                  in summariesSnapshot.data ?? const <ClientAccountSummary>[])
                summary.client.id: summary,
            };
            if (isDesktopDashboard) {
              final link = FilledButton.icon(
                onPressed: () => _addFromDirectory(repository, clients),
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                label: const Text('اختيار عميل من الدليل'),
              );
              if (clients.isEmpty) {
                return ListView(padding: const EdgeInsets.all(18), children: [
                  DesktopEmptyPanel(
                      icon: Icons.group_add_outlined,
                      title: 'لا يوجد عملاء مرتبطون',
                      message:
                          'اربط عميلاً من دليلك لمراجعة سلفه ومصاريفه داخل هذا الحساب.',
                      action: link),
                ]);
              }
              return Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text('عملاء الحساب',
                                style: Theme.of(context).textTheme.titleLarge),
                            link,
                          ]),
                      const SizedBox(height: 12),
                      Expanded(
                          child: DesktopClientsTable(
                        rows: [
                          for (final client in clients)
                            (
                              client: client,
                              photo: client.photoUrl,
                              advance: summaries[client.id]?.advancesTotal,
                              expenses: summaries[client.id]?.expensesTotal,
                              balance: summaries[client.id]?.remainingBalance,
                            )
                        ],
                        onOpen: (client) => Get.to(() => ClientDetailPage(
                            account: account,
                            client: client,
                            summary: summaries[client.id])),
                        onRemove: (client) => _delete(repository, client),
                      )),
                    ]),
              );
            }
            return _MobileClientsLayout(
              label: 'اختيار عميل من الدليل',
              onAdd: () => _addFromDirectory(repository, clients),
              child: clients.isEmpty
                  ? const SingleChildScrollView(
                      child: EmptyState(
                      icon: SolarIconsOutline.userPlusRounded,
                      title: 'لا يوجد عملاء مرتبطون',
                      message:
                          'اختر عميلًا من دليلك الشخصي لإضافته إلى هذا الحساب المالي.',
                    ))
                  : ListView.separated(
                      padding:
                          EdgeInsets.fromLTRB(20, embedded ? 20 : 8, 20, 8),
                      itemCount: clients.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final client = clients[index];
                        final summary = summaries[client.id];
                        return SoftCard(
                          onTap: () => Get.to(() => ClientDetailPage(
                                account: account,
                                client: client,
                                summary: summary,
                              )),
                          child: Row(
                            children: [
                              UserAvatar(
                                name: client.name,
                                photoUrl: client.photoUrl,
                                radius: 24,
                                borderColor: client.isVirtual
                                    ? AppColors.secondaryText
                                    : AppColors.border,
                                borderWidth: 1.5,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(client.name,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium),
                                    const SizedBox(height: 4),
                                    Text(
                                      client.isVirtual
                                          ? 'عميل افتراضي'
                                          : client.email,
                                      style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .outline,
                                      ),
                                    ),
                                    if (summary != null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        summary.hasAmountDue
                                            ? formatClientBalance(
                                                summary.remainingBalance)
                                            : summary.isSettled
                                                ? 'الحساب متوازن'
                                                : 'المتبقي لديه: ${formatAmount(summary.remainingBalance)}',
                                        style: TextStyle(
                                          color: summary.hasAmountDue
                                              ? AppColors.danger
                                              : AppColors.secondary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'حذف العميل',
                                onPressed: () => _delete(repository, client),
                                icon: const Icon(
                                    SolarIconsOutline.trashBinMinimalistic),
                              ),
                              const Icon(SolarIconsOutline.altArrowLeft),
                            ],
                          ),
                        );
                      },
                    ),
            );
          },
        );
      },
    );
  }

  Future<void> _addFromDirectory(
    AppRepository repository,
    List<ClientRecord> linkedClients,
  ) async {
    final directory = await repository.watchDirectoryClients().first;
    final linkedIds = linkedClients
        .map((client) => client.directoryClientId)
        .whereType<String>()
        .toSet();
    final linkedVirtualNames = linkedClients
        .where((client) => client.email.isEmpty)
        .map((client) => client.name.trim().toLowerCase())
        .toSet();
    final linkedEmails = linkedClients
        .where((client) => client.email.isNotEmpty)
        .map((client) => client.email.toLowerCase())
        .toSet();
    final available = directory.where((client) {
      if (linkedIds.contains(client.id)) return false;
      if (client.email.isNotEmpty &&
          linkedEmails.contains(client.email.toLowerCase())) {
        return false;
      }
      if (client.email.isEmpty &&
          linkedVirtualNames.contains(client.name.trim().toLowerCase())) {
        return false;
      }
      return true;
    }).toList();
    if (available.isEmpty) {
      showFailure(
        directory.isEmpty
            ? 'أضف عميلًا إلى دليلك من الصفحة الرئيسية أولًا'
            : 'كل عملاء الدليل مرتبطون بهذا الحساب بالفعل',
      );
      return;
    }
    final selected = await showAppBottomSheet<ClientRecord>(
      context: Get.context!,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('اختيار عميل للحساب',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(
              'سيتم ربط العميل بحساب «${account.name}».',
              style: TextStyle(color: Theme.of(context).colorScheme.outline),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: available.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final client = available[index];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const IconBadge(SolarIconsOutline.userRounded),
                    title: Text(client.name),
                    subtitle: client.email.isEmpty ? null : Text(client.email),
                    trailing: const Icon(SolarIconsOutline.addCircle),
                    onTap: () => Navigator.of(context).pop(client),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (selected == null) return;
    try {
      await repository.addDirectoryClientToAccount(
        accountId: account.id,
        client: selected,
      );
      showSuccess('تم ربط ${selected.name} بالحساب');
    } catch (error) {
      showFailure(error);
    }
  }

  Future<void> _delete(AppRepository repository, ClientRecord client) async {
    final confirmed = await confirmAction(
      title: 'حذف العميل؟',
      message:
          'سيتم حذف «${client.name}» من هذا الحساب. لن تُحذف المصاريف التاريخية.',
      confirmLabel: 'حذف',
      danger: true,
    );
    if (!confirmed) return;
    try {
      await repository.deleteClient(account.id, client.id);
      showSuccess('تم حذف العميل');
    } catch (error) {
      showFailure(error);
    }
  }
}

class _ClientDraft {
  const _ClientDraft(this.name, this.email);
  final String name;
  final String email;
}

Future<_ClientDraft?> _showClientForm(BuildContext context) async {
  final name = TextEditingController();
  final email = TextEditingController();
  var useEmail = false;
  String? errorText;
  final result = await showAppBottomSheet<_ClientDraft>(
    context: context,
    builder: (sheetContext) => StatefulBuilder(
      builder: (context, setState) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('إضافة عميل إلى الدليل',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('بالاسم')),
                ButtonSegment(value: true, label: Text('مع البريد')),
              ],
              selected: {useEmail},
              onSelectionChanged: (value) => setState(() {
                useEmail = value.first;
                errorText = null;
              }),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: name,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'اسم العميل'),
              onChanged: (_) {
                if (errorText != null) setState(() => errorText = null);
              },
            ),
            if (useEmail) ...[
              const SizedBox(height: 12),
              TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration:
                    const InputDecoration(labelText: 'البريد الإلكتروني'),
                onChanged: (_) {
                  if (errorText != null) setState(() => errorText = null);
                },
              ),
            ],
            if (errorText != null) ...[
              const SizedBox(height: 10),
              Text(
                errorText!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: const Icon(SolarIconsOutline.userPlusRounded),
                label: const Text('إضافة إلى الدليل'),
                onPressed: () {
                  final normalizedName = name.text.trim();
                  final normalizedEmail = email.text.trim().toLowerCase();
                  if (normalizedName.isEmpty) {
                    setState(() => errorText = 'أدخل اسم العميل');
                    return;
                  }
                  if (useEmail && !GetUtils.isEmail(normalizedEmail)) {
                    setState(() => errorText = 'أدخل بريدًا إلكترونيًا صحيحًا');
                    return;
                  }
                  Navigator.of(context).pop(
                    _ClientDraft(
                      normalizedName,
                      useEmail ? normalizedEmail : '',
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
  name.dispose();
  email.dispose();
  return result;
}

class ClientDetailPage extends StatelessWidget {
  const ClientDetailPage({
    super.key,
    required this.account,
    required this.client,
    this.summary,
  });
  final FinancialAccount account;
  final ClientRecord client;
  final ClientAccountSummary? summary;

  @override
  Widget build(BuildContext context) {
    final repository = Get.find<AppRepository>();
    final actions = <Widget>[
      if (summary != null)
        IconButton(
          tooltip: 'استخراج بيانات العميل PDF',
          onPressed: () => _previewPdf(),
          icon: const Icon(SolarIconsOutline.fileDownload),
        ),
    ];
    final body = ListView(
      padding: const EdgeInsets.all(20),
      children: [
        SoftCard(
          child: Row(
            children: [
              UserAvatar(
                name: client.name,
                photoUrl: client.photoUrl,
                radius: 30,
                borderColor: AppColors.border,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(client.name,
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 5),
                    Text(client.email.isEmpty ? 'عميل افتراضي' : client.email),
                    const SizedBox(height: 4),
                    Text(
                      'ضمن حساب: ${account.name}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (summary != null) ...[
          const SizedBox(height: 14),
          SoftCard(
            color: AppColors.primary.withValues(alpha: .08),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _ClientMetric(
                        label: 'السلف المستلمة (${summary!.advancesCount})',
                        value: formatAmount(summary!.advancesTotal),
                        color: AppColors.primary,
                      ),
                    ),
                    Expanded(
                      child: _ClientMetric(
                        label: summary!.hasAmountDue
                            ? 'يطلب'
                            : summary!.isSettled
                                ? 'الحساب متوازن'
                                : 'المتبقي لديه',
                        value: formatAmount(
                          summary!.hasAmountDue
                              ? summary!.amountDue
                              : summary!.remainingBalance,
                        ),
                        color: summary!.hasAmountDue
                            ? AppColors.danger
                            : AppColors.secondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _ClientMetric(
                        label: 'القوائم المحتسبة',
                        value: '${summary!.listsCount}',
                      ),
                    ),
                    Expanded(
                      child: _ClientMetric(
                        label: 'مصاريف العميل',
                        value: formatAmount(summary!.expensesTotal),
                        color: AppColors.danger,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 28),
        const SectionTitle('السلف المستلمة'),
        const SizedBox(height: 12),
        StreamBuilder<List<MoneyOperation>>(
          stream: repository.watchAdvances(account.id, clientId: client.id),
          builder: (context, snapshot) {
            final items = snapshot.data ?? const <MoneyOperation>[];
            if (items.isEmpty) {
              return const EmptyState(
                icon: SolarIconsOutline.banknote,
                title: 'لا توجد سلف',
                message: 'لم يتم تسجيل سلفة لهذا العميل في الحساب.',
              );
            }
            final total =
                items.fold<double>(0, (sum, item) => sum + item.amount);
            return Column(
              children: [
                SoftCard(
                  color: AppColors.secondary.withValues(alpha: .12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('إجمالي السلف'),
                      Text(formatAmount(total),
                          style: Theme.of(context).textTheme.titleLarge),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ...items.map((item) => ListTile(
                      title: Text(formatAmount(item.amount)),
                      subtitle: Text(item.source),
                      trailing: Text(formatDate(item.date)),
                    )),
              ],
            );
          },
        ),
      ],
    );
    if (isDesktopDashboard) {
      return DesktopFeaturePage(
        title: client.name,
        section: account.name,
        actions: actions,
        body: DesktopGlass(
            child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1050), child: body),
        )),
      );
    }
    return Scaffold(
        appBar: AppBar(title: Text(client.name), actions: actions), body: body);
  }

  Future<void> _previewPdf() async {
    final currentSummary = summary;
    if (currentSummary == null) return;
    try {
      final overview = ClientOverview(
        client: client,
        accounts: [currentSummary],
      );
      final bytes = await PdfExportService.buildClientReport(
        overview: overview,
        generatedAt: DateTime.now(),
      );
      await Get.to(
        () => AppPdfPreviewPage(
          title: 'بيانات ${client.name}',
          bytes: bytes,
          filename: 'client-${client.id}.pdf',
        ),
      );
    } catch (error) {
      showFailure(error);
    }
  }
}
