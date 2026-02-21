import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class InfoCancionPlayer extends StatelessWidget {
  final String title;
  final String author;

  const InfoCancionPlayer({
    super.key,
    required this.title,
    required this.author,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40),
      child: Column(
        children: [
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: GoogleFonts.rajdhani(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (author.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              author,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.rajdhani(
                color: Colors.white54,
                fontSize: 15,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
