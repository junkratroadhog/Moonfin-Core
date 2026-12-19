import 'package:flutter/material.dart';

import '../../../data/viewmodels/terfin_media_detail_view_model.dart';
import '../../../l10n/app_localizations.dart';
import '../track_selector_dialog.dart';
import 'terfin_request_action.dart';
import 'terfin_tv_controls.dart';

/// Lists the open requests on a title so a request manager can approve or
/// decline each one.
///
/// A sheet rather than a pair of buttons in the action row, because approve
/// and decline belong to a request rather than to the title, and a title can
/// carry several.
void showTerfinManageRequestsSheet({
  required BuildContext context,
  required TerfinMediaDetailViewModel vm,
}) {
  showStyledPlayerDialog<void>(
    context,
    title: AppLocalizations.of(context).manageRequests,
    builder: (_) => _TerfinManageRequestsSheet(vm: vm),
  );
}

class _TerfinManageRequestsSheet extends StatefulWidget {
  final TerfinMediaDetailViewModel vm;

  const _TerfinManageRequestsSheet({required this.vm});

  @override
  State<_TerfinManageRequestsSheet> createState() =>
      _TerfinManageRequestsSheetState();
}

class _TerfinManageRequestsSheetState extends State<_TerfinManageRequestsSheet> {
  @override
  void initState() {
    super.initState();
    widget.vm.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.vm.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (!mounted) return;
    // Once nothing is left to decide, the sheet has nothing to show.
    if (terfinPendingRequests(widget.vm.state).isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = widget.vm.state;
    final requests = terfinPendingRequests(state);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final request in requests) ...[
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 8),
            child: Text(
              terfinRequestedByLabel(request, l10n),
              style: const TextStyle(color: Colors.white),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Row(
            children: [
              Expanded(
                child: TerfinDialogButton(
                  label: l10n.approve,
                  icon: Icons.check_circle_outline,
                  primary: true,
                  primaryColor: Colors.green[700],
                  onPressed: state.isRequesting
                      ? null
                      : () => widget.vm.approveRequest(request.id),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TerfinDialogButton(
                  label: l10n.declineAction,
                  icon: Icons.cancel_outlined,
                  foreground: Colors.red[300],
                  onPressed: state.isRequesting
                      ? null
                      : () => widget.vm.declineRequest(request.id),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
