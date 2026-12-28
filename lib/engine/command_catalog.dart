class AppCommand {
  /// [also] are further words that find it.
  final String id, title, description, target, also;
  const AppCommand(this.id, this.title, this.description, this.target,
      [this.also = '']);
}

List<AppCommand> searchCommands(String query, List<AppCommand> catalog) {
  final words = query
      .trim()
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  final matches = catalog
      .where((c) => words.every((w) =>
          '${c.title} ${c.description} ${c.id} ${c.also}'.toLowerCase().contains(w)))
      .toList();
  int score(AppCommand c) => words.isEmpty
      ? 0
      : c.title.toLowerCase() == query.trim().toLowerCase()
          ? 0
          : c.title.toLowerCase().startsWith(words.first)
              ? 1
              : 2;
  matches.sort((a, b) {
    final rank = score(a).compareTo(score(b));
    return rank == 0
        ? catalog
            .indexOf(a)
            .compareTo(catalog.indexOf(b))
        : rank;
  });
  return matches;
}
