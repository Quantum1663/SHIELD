part of 'sos_home_screen.dart';

const _circleAccent = Color(0xFF4CC9F0);

/// Safety Circles: grouped contacts, who each alert type reaches, and a
/// dry-run rehearsal that sends nothing.
class _CirclesTab extends ConsumerWidget {
  const _CirclesTab({required this.state});

  final SafetyDashboardState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(safetyDashboardProvider.notifier);
    final contactsById = {
      for (final contact in state.contacts)
        if (contact.id != null) contact.id!: contact,
    };

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _ActionCard(
          title: 'Safety Circles',
          subtitle:
              'Group your trusted contacts (family, hostel, campus, work) and choose which alerts each group receives.',
          accent: _circleAccent,
          children: [
            const Text(
              'If no circle is switched on for an alert, every trusted contact receives it.',
              style: TextStyle(color: Colors.white70, height: 1.4),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: state.contacts.isEmpty
                  ? null
                  : () => _showCircleEditor(context, state, null),
              style: FilledButton.styleFrom(
                backgroundColor: _circleAccent,
                foregroundColor: const Color(0xFF06131A),
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(Icons.group_add_outlined),
              label: const Text('New circle'),
            ),
            if (state.contacts.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text(
                  'Add trusted contacts first, then group them here.',
                  style: TextStyle(color: Colors.white60),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (state.circles.isEmpty)
          const _EmptyState(
            title: 'No circles yet',
            body:
                'Try a Family circle for Full Panic and a Hostel or Campus circle for journey updates.',
          )
        else
          ...state.circles.map(
            (circle) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _CircleTile(
                circle: circle,
                memberNames: [
                  for (final id in circle.memberContactIds)
                    if (contactsById[id] != null) contactsById[id]!.name,
                ],
                onEdit: () => _showCircleEditor(context, state, circle),
                onDelete: circle.id == null
                    ? null
                    : () => controller.deleteCircle(circle.id!),
              ),
            ),
          ),
        const SizedBox(height: 4),
        _ResponderOverviewCard(
          audiences: [
            for (final kind in AlertKind.values) controller.audienceFor(kind),
          ],
          emergencyNumber: state.settings.primaryEmergencyNumber,
          onDryRun: (kind) async {
            final result = await controller.dryRun(kind);
            if (context.mounted) {
              _showDryRunSheet(context, result);
            }
          },
        ),
      ],
    );
  }
}

class _CircleTile extends StatelessWidget {
  const _CircleTile({
    required this.circle,
    required this.memberNames,
    required this.onEdit,
    required this.onDelete,
  });

  final SafetyCircle circle;
  final List<String> memberNames;
  final VoidCallback onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final uses = [
      for (final kind in AlertKind.values)
        if (circle.usedFor(kind)) kind.label,
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: const Color(0xFF11131A),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CircleAvatar(
            backgroundColor: Color(0xFF16303A),
            child: Icon(Icons.groups_2_outlined, color: _circleAccent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  circle.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  memberNames.isEmpty ? 'No members' : memberNames.join(', '),
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (uses.isEmpty)
                      const _CircleUseChip(label: 'Not used for alerts')
                    else
                      for (final use in uses) _CircleUseChip(label: use),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Edit circle',
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: 'Delete circle',
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
    );
  }
}

class _CircleUseChip extends StatelessWidget {
  const _CircleUseChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0x224CC9F0),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: const TextStyle(color: _circleAccent, fontSize: 12),
      ),
    );
  }
}

/// Who each alert type reaches and the order people are expected to respond.
class _ResponderOverviewCard extends StatelessWidget {
  const _ResponderOverviewCard({
    required this.audiences,
    required this.emergencyNumber,
    required this.onDryRun,
  });

  final List<AlertAudience> audiences;
  final String emergencyNumber;
  final ValueChanged<AlertKind> onDryRun;

  @override
  Widget build(BuildContext context) {
    return _ActionCard(
      title: 'Responder overview',
      subtitle:
          'Who each alert reaches and who should call first. Use a dry run to rehearse without sending anything.',
      accent: const Color(0xFFFFB703),
      children: [
        for (final audience in audiences) ...[
          _AudienceSummary(
            audience: audience,
            emergencyNumber: emergencyNumber,
            onDryRun: () => onDryRun(audience.kind),
          ),
          if (audience != audiences.last)
            const Divider(height: 28, color: Colors.white12),
        ],
      ],
    );
  }
}

class _AudienceSummary extends StatelessWidget {
  const _AudienceSummary({
    required this.audience,
    required this.emergencyNumber,
    required this.onDryRun,
  });

  final AlertAudience audience;
  final String emergencyNumber;
  final VoidCallback onDryRun;

  @override
  Widget build(BuildContext context) {
    final source = audience.usesAllContacts
        ? 'All trusted contacts'
        : audience.circleNames.join(' + ');
    final first = audience.firstCaller;
    final steps = <String>[
      if (audience.kind == AlertKind.fullPanic) 'Phone calls $emergencyNumber',
      if (first != null)
        audience.kind == AlertKind.journeyUpdate
            ? 'Watching first: ${first.name}'
            : 'Calls back first: ${first.name}',
      if (audience.backups.isNotEmpty)
        'Backup: ${audience.backups.map((c) => c.name).join(', ')}',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                audience.kind.label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: onDryRun,
              icon: const Icon(Icons.science_outlined, size: 18),
              label: const Text('Dry run'),
            ),
          ],
        ),
        Text(
          audience.isEmpty
              ? 'Nobody yet. Add trusted contacts.'
              : '$source · ${audience.recipients.length} '
                  '${audience.recipients.length == 1 ? 'person' : 'people'}',
          style: const TextStyle(color: Colors.white70),
        ),
        for (final step in steps)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              step,
              style: const TextStyle(color: Colors.white60),
            ),
          ),
      ],
    );
  }
}

void _showDryRunSheet(BuildContext context, DryRunResult result) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF11131A),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) {
      final recipients = result.audience.recipients;
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${result.audience.kind.label} dry run',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              const Row(
                children: [
                  Icon(Icons.check_circle, color: Color(0xFF7AE582), size: 18),
                  SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Nothing was sent. Saved to History.',
                      style: TextStyle(color: Color(0xFF7AE582)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                recipients.isEmpty
                    ? 'Nobody would receive this alert.'
                    : 'Would text: ${recipients.map((c) => c.name).join(', ')}',
                style: const TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF0B0D12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white10),
                ),
                child: Text(
                  result.message,
                  style: const TextStyle(color: Colors.white70, height: 1.4),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

void _showCircleEditor(
  BuildContext context,
  SafetyDashboardState state,
  SafetyCircle? circle,
) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF11131A),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) => _CircleEditorSheet(state: state, circle: circle),
  );
}

class _CircleEditorSheet extends ConsumerStatefulWidget {
  const _CircleEditorSheet({required this.state, required this.circle});

  final SafetyDashboardState state;
  final SafetyCircle? circle;

  @override
  ConsumerState<_CircleEditorSheet> createState() => _CircleEditorSheetState();
}

class _CircleEditorSheetState extends ConsumerState<_CircleEditorSheet> {
  late final TextEditingController _nameController;
  late final Set<int> _members;
  late bool _fullPanic;
  late bool _alertFamily;
  late bool _journey;

  @override
  void initState() {
    super.initState();
    final circle = widget.circle;
    _nameController = TextEditingController(text: circle?.name ?? '');
    _members = {...?circle?.memberContactIds};
    _fullPanic = circle?.useForFullPanic ?? true;
    _alertFamily = circle?.useForAlertFamily ?? true;
    _journey = circle?.useForJourneyUpdates ?? false;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          28 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.circle == null ? 'New circle' : 'Edit circle',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Circle name',
                hintText: 'Family, Hostel, Campus, Office, Neighbours',
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Members',
              style:
                  TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
            for (final contact in widget.state.contacts)
              if (contact.id != null)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _members.contains(contact.id),
                  title: Text(contact.name),
                  subtitle: Text(contact.relationship),
                  onChanged: (selected) => setState(() {
                    if (selected == true) {
                      _members.add(contact.id!);
                    } else {
                      _members.remove(contact.id);
                    }
                  }),
                ),
            const SizedBox(height: 8),
            const Text(
              'Use this circle for',
              style:
                  TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Full Panic'),
              value: _fullPanic,
              onChanged: (value) => setState(() => _fullPanic = value),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Alert Family'),
              value: _alertFamily,
              onChanged: (value) => setState(() => _alertFamily = value),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Journey and live location updates'),
              value: _journey,
              onChanged: (value) => setState(() => _journey = value),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _circleAccent,
                  foregroundColor: const Color(0xFF06131A),
                  minimumSize: const Size.fromHeight(50),
                ),
                onPressed: () async {
                  await ref.read(safetyDashboardProvider.notifier).saveCircle(
                        id: widget.circle?.id,
                        name: _nameController.text,
                        memberContactIds: _members.toList(),
                        useForFullPanic: _fullPanic,
                        useForAlertFamily: _alertFamily,
                        useForJourneyUpdates: _journey,
                      );
                  if (context.mounted) {
                    Navigator.of(context).pop();
                  }
                },
                child: const Text('Save circle'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
