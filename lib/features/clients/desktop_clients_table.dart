import 'package:flutter/material.dart';

import '../../core/models/domain_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/desktop_glass.dart';
import '../../core/widgets/ui_kit.dart';

typedef DesktopClientRow = ({
  ClientRecord client,
  String? photo,
  double? advance,
  double? expenses,
  double? balance,
});

class DesktopClientsTable extends StatefulWidget {
  const DesktopClientsTable({
    super.key,
    required this.rows,
    required this.onOpen,
    required this.onRemove,
  });

  final List<DesktopClientRow> rows;
  final ValueChanged<ClientRecord> onOpen, onRemove;

  @override
  State<DesktopClientsTable> createState() => _DesktopClientsTableState();
}

class _DesktopClientsTableState extends State<DesktopClientsTable> {
  String query = '';

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows
        .where((row) => '${row.client.name} ${row.client.email}'
            .toLowerCase()
            .contains(query))
        .toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: SizedBox(
              width: 280,
              child: TextField(
                onChanged: (value) =>
                    setState(() => query = value.trim().toLowerCase()),
                decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'بحث بالاسم أو البريد',
                    isDense: true),
              )),
        ),
      ),
      Expanded(
        child: DesktopGlass(
          radius: 14,
          child: LayoutBuilder(builder: (context, box) {
            final wide = box.maxWidth >= 665;
            final showBalance = box.maxWidth >= 480;
            Widget columns(Widget name, Widget advance, Widget expenses,
                    Widget balance, Widget menu) =>
                Row(children: [
                  Expanded(flex: 4, child: name),
                  if (wide) ...[
                    Expanded(flex: 2, child: advance),
                    Expanded(flex: 2, child: expenses)
                  ],
                  if (showBalance) Expanded(flex: 2, child: balance),
                  SizedBox(width: 44, child: menu),
                ]);
            return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 12),
                    child: DefaultTextStyle(
                      style: Theme.of(context)
                          .textTheme
                          .labelMedium!
                          .copyWith(color: AppColors.darkMuted, fontSize: 12),
                      child: columns(
                          const Text('العميل'),
                          const Text('السلف'),
                          const Text('الصرفيات'),
                          const Text('رصيد العميل'),
                          const SizedBox.shrink()),
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: rows.isEmpty
                        ? const Center(child: Text('لا يوجد عميل يطابق البحث'))
                        : ListView.separated(
                            padding: EdgeInsets.zero,
                            itemCount: rows.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final row = rows[index];
                              final client = row.client;
                              Widget amount(double? value,
                                      {Color? color,
                                      String Function(num) format =
                                          formatAmount}) =>
                                  Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                            value == null ? '—' : format(value),
                                            style: TextStyle(color: color))),
                                  );
                              return InkWell(
                                onTap: () => widget.onOpen(client),
                                child: Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(12, 7, 12, 7),
                                  child: columns(
                                    Row(children: [
                                      UserAvatar(
                                          name: client.name,
                                          photoUrl: row.photo,
                                          radius: 15),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(client.name,
                                                  style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w600)),
                                              Text(
                                                  client.email.isEmpty
                                                      ? 'عميل افتراضي'
                                                      : client.email,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                      color:
                                                          AppColors.darkMuted,
                                                      fontSize: 11)),
                                              if (!showBalance &&
                                                  row.balance != null)
                                                amount(row.balance,
                                                    format:
                                                        formatClientBalance),
                                            ]),
                                      ),
                                    ]),
                                    amount(row.advance),
                                    amount(row.expenses),
                                    amount(row.balance,
                                        format: formatClientBalance,
                                        color: (row.balance ?? 0) < 0
                                            ? AppColors.dangerLight
                                            : AppColors.primaryLight),
                                    PopupMenuButton<void>(
                                      tooltip: 'إجراءات العميل',
                                      itemBuilder: (_) => [
                                        PopupMenuItem<void>(
                                            onTap: () =>
                                                widget.onRemove(client),
                                            child: const Text('حذف العميل'))
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ]);
          }),
        ),
      ),
    ]);
  }
}
