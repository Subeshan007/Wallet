import 'package:flutter/material.dart';
import '../models/family_member_model.dart';

class MemberSearchDelegate extends SearchDelegate<String?> {
  final List<FamilyMemberModel> members;
  MemberSearchDelegate({required this.members}) : super(searchFieldLabel: 'Search family members');

  @override
  List<Widget>? buildActions(BuildContext context) {
    return [
      if (query.isNotEmpty)
        IconButton(
          icon: const Icon(Icons.clear),
          onPressed: () => query = '',
          tooltip: 'Clear',
        ),
    ];
  }

  @override
  Widget? buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      onPressed: () => close(context, null),
      tooltip: 'Back',
    );
  }

  Iterable<FamilyMemberModel> _filter(String q) {
    final lower = q.trim().toLowerCase();
    if (lower.isEmpty) return members;
    return members.where((m) =>
        m.name.toLowerCase().contains(lower) ||
        m.relationship.toLowerCase().contains(lower));
  }

  @override
  Widget buildResults(BuildContext context) {
    final results = _filter(query).toList();
    if (results.isEmpty) {
      return const Center(child: Text('No matches'));
    }
    return ListView.builder(
      itemCount: results.length,
      itemBuilder: (context, i) {
        final m = results[i];
        return ListTile(
          leading: const Icon(Icons.person),
          title: Text(m.name),
          subtitle: Text(m.relationship),
          onTap: () => close(context, m.id),
        );
      },
    );
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    final results = _filter(query).take(8).toList();
    return ListView.builder(
      itemCount: results.length,
      itemBuilder: (context, i) {
        final m = results[i];
        return ListTile(
          leading: const Icon(Icons.person_outline),
          title: Text(m.name),
          subtitle: Text(m.relationship),
          onTap: () => close(context, m.id),
        );
      },
    );
  }
}
