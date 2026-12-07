import 'package:flutter/material.dart';

class AssignedAgentRow extends StatelessWidget {
  const AssignedAgentRow({super.key, required this.label, this.avatarUrl});
  final String label;
  final String? avatarUrl;

  @override
  Widget build(BuildContext context) {
    final url = avatarUrl;
    const fallback = CircleAvatar(
      radius: 12,
      child: Icon(Icons.person, size: 16),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('負責經紀：'),
          if (url == null || url.isEmpty)
            fallback
          else
            ClipOval(
              child: Image.network(
                url,
                width: 24,
                height: 24,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => fallback,
              ),
            ),
          const SizedBox(width: 6),
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
  }
}
