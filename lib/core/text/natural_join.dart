/// "X, Y and Z" instead of "X, Y, Z" — one small touch that reads far less
/// like a bullet list. Shared between the lore template synthesizer and the
/// assistant's help/capability answer.
String naturalJoin(List<String> items) {
  if (items.isEmpty) return '';
  if (items.length == 1) return items.single;
  return '${items.sublist(0, items.length - 1).join(', ')} and ${items.last}';
}
