import 'package:flutter/material.dart';

class PortadaPlayer extends StatelessWidget {
  final String thumbnail;

  const PortadaPlayer({
    super.key,
    required this.thumbnail,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 280,
      height: 280,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00C6FF).withOpacity(0.2),
            blurRadius: 40,
            spreadRadius: 5,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: thumbnail.isNotEmpty
            ? Image.network(
                thumbnail,
                key: ValueKey(thumbnail),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _buildPlaceholder(),
              )
            : _buildPlaceholder(),
      ),
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      color: const Color(0xFF1A1A2E),
      child: const Center(
        child: Icon(Icons.music_note, color: Color(0xFF00C6FF), size: 80),
      ),
    );
  }
}
