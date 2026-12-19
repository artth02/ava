/// Pieces the Hangar tabs share: pictures, the name search and amount
/// dialogs, the empty-state line.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../presentation/providers/hangar_providers.dart';
import '../../../../presentation/providers/lore_providers.dart';
import '../../../../presentation/theme/ava_theme.dart';
import '../../../../presentation/widgets/smooth_scroll.dart';
import '../../../domain/lore/item_glyph.dart';
import '../../../domain/lore/lore_entities.dart';
import '../../widgets/item_glyph_icon.dart';

/// "1,408,000" — aUEC and SCU as the Hangar prints them.
String hangarNumber(double v) =>
    formatMeasureNumber(v == v.roundToDouble() ? v : double.parse(v.toStringAsFixed(2)));

/// An entity's picture when pictures are on and it has one, else a quiet
/// box with its icon: an item's type (a sniper rifle, a helmet, a cooler),
/// anything else its kind's. Never waits on the network to lay out.
class EntityPicture extends ConsumerWidget {
  const EntityPicture({
    super.key,
    required this.kind,
    required this.id,
    this.width = 44,
    this.height = 30,
    this.fit = BoxFit.cover,
    this.background,
  });

  final EntityKind kind;
  final String id;
  final double width;
  final double height;

  /// How the picture fills the box: a ship's photo covers it; a Loadout
  /// tile shows the whole item (many are cutouts on transparent ground).
  final BoxFit fit;

  /// Behind the icon; the Hangar's card colour unless given. A tile that
  /// ripples on tap passes [Colors.transparent], or the box hides the ink.
  final Color? background;

  static IconData iconOf(EntityKind kind) => switch (kind) {
        EntityKind.ship => Icons.rocket_launch_outlined,
        EntityKind.item => Icons.memory_outlined,
        EntityKind.commodity => Icons.diamond_outlined,
        EntityKind.blueprint => Icons.architecture_outlined,
        EntityKind.location => Icons.place_outlined,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final file = ref.watch(entityPictureProvider((kind: kind, id: id))).value;
    ItemGlyph? glyph;
    if (kind == EntityKind.item) glyph = ref.watch(itemGlyphsProvider).value?[id];
    final size = height * 0.62;
    final ground = background ?? AvaTheme.surfaceHi;
    final icon = ColoredBox(
      color: ground,
      child: Center(
        child: glyph == null
            ? Icon(iconOf(kind), size: height * 0.5, color: AvaTheme.textDim)
            : ItemGlyphIcon(glyph, size: size, color: AvaTheme.textDim),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        width: width,
        height: height,
        child: file == null
            ? icon
            : ColoredBox(
                color: ground,
                child: Image.file(file, fit: fit, errorBuilder: (_, _, _) => icon),
              ),
      ),
    );
  }
}

/// Where the pictures come from, while they're shown (the Hangar's ship
/// banner, the Loadout's stats).
class PictureCredit extends ConsumerWidget {
  const PictureCredit({super.key, this.padding = EdgeInsets.zero, this.ships = false});

  final EdgeInsets padding;

  /// Credits a ship photo: shown while ship pictures are on, whatever the
  /// other pictures' setting.
  final bool ships;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ships ? ref.watch(shipPicturesProvider) : ref.watch(showPicturesProvider);
    if (!on) return const SizedBox.shrink();
    final credit = ref.watch(corpusMetaProvider).value?['imageAttribution'];
    if (credit == null) return const SizedBox.shrink();
    return Padding(
      padding: padding,
      child: Text(credit, style: TextStyle(color: AvaTheme.textDim, fontSize: 10.5)),
    );
  }
}

/// The dim line a tab shows with nothing in it.
class HangarEmpty extends StatelessWidget {
  const HangarEmpty(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: AvaTheme.textDim)),
        ),
      );
}

/// Picks one ship, item, commodity or blueprint by name; null when closed.
Future<EntityRef?> showEntitySearch(
  BuildContext context, {
  required EntityKind kind,
  required String title,
}) =>
    showDialog<EntityRef>(
      context: context,
      builder: (_) => _EntitySearchDialog(kind: kind, title: title),
    );

class _EntitySearchDialog extends ConsumerStatefulWidget {
  const _EntitySearchDialog({required this.kind, required this.title});

  final EntityKind kind;
  final String title;

  @override
  ConsumerState<_EntitySearchDialog> createState() => _EntitySearchDialogState();
}

class _EntitySearchDialogState extends ConsumerState<_EntitySearchDialog> {
  String _query = '';
  late Future<List<EntityRef>> _results = _search('');

  Future<List<EntityRef>> _search(String q) async {
    final catalog = await ref.read(hangarCatalogProvider.future);
    return catalog == null ? const [] : catalog.search(widget.kind, q);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 460,
        height: 420,
        child: Column(
          children: [
            TextField(
              autofocus: true,
              decoration: InputDecoration(hintText: l10n.hangarSearchHint),
              onChanged: (q) => setState(() {
                _query = q;
                _results = _search(q);
              }),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: FutureBuilder<List<EntityRef>>(
                key: ValueKey(_query),
                future: _results,
                builder: (context, snap) {
                  final found = snap.data;
                  if (found == null) return const SizedBox.shrink();
                  return SmoothScroll(child: ListView.builder(
                    itemCount: found.length,
                    itemBuilder: (context, i) {
                      final r = found[i];
                      return ListTile(
                        dense: true,
                        leading: EntityPicture(kind: r.kind, id: r.id),
                        title: Text(r.name),
                        onTap: () => Navigator.of(context).pop(r),
                      );
                    },
                  ));
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.keybindCustomizeCancel),
        ),
      ],
    );
  }
}

/// Asks for a positive amount (SCU or a count); null when cancelled.
Future<double?> showAmountDialog(
  BuildContext context, {
  required String title,
  required String label,
  double? initial,
  bool whole = false,
}) =>
    showDialog<double>(
      context: context,
      builder: (_) => _AmountDialog(title: title, label: label, initial: initial, whole: whole),
    );

class _AmountDialog extends StatefulWidget {
  const _AmountDialog({required this.title, required this.label, this.initial, required this.whole});

  final String title;
  final String label;
  final double? initial;
  final bool whole;

  @override
  State<_AmountDialog> createState() => _AmountDialogState();
}

class _AmountDialogState extends State<_AmountDialog> {
  late final _controller = TextEditingController(
    text: widget.initial == null ? '' : formatMeasureNumber(widget.initial!).replaceAll(',', ''),
  );

  double? get _value {
    final v = double.tryParse(_controller.text.trim());
    if (v == null || !v.isFinite || v <= 0) return null;
    if (widget.whole && v != v.roundToDouble()) return null;
    return v;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    void submit() {
      final v = _value;
      if (v != null) Navigator.of(context).pop(v);
    }

    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 280,
        child: TextField(
          controller: _controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
          decoration: InputDecoration(labelText: widget.label),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => submit(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.keybindCustomizeCancel),
        ),
        FilledButton(
          onPressed: _value == null ? null : submit,
          child: Text(l10n.keybindCustomizeSave),
        ),
      ],
    );
  }
}
