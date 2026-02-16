import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'sorting_service.dart';

class SessionDetailPage extends StatelessWidget {
  final SortingSession session;

  const SessionDetailPage({super.key, required this.session});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        // Set the Scaffold background color
        backgroundColor: const Color(0xFFe9e7e8),
        appBar: AppBar(
          backgroundColor: const Color(0xFF3f2e26),
          elevation: 0,
          centerTitle: true,
          // Custom White iOS-style Back Icon
          leading: IconButton(
            icon:
                const Icon(Icons.arrow_back_ios, color: Colors.white, size: 22),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: const Text(
            'Batch Details',
            style: TextStyle(color: Colors.white, fontSize: 18),
          ),
          bottom: TabBar(
            // Styling the indicator to match the theme
            indicatorColor: const Color(0xFFC7A185),
            indicatorWeight: 3,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: const [
              Tab(
                icon: Icon(Icons.check_circle, color: Colors.greenAccent),
                text: 'Good',
              ),
              Tab(
                icon: Icon(Icons.warning, color: Colors.redAccent),
                text: 'Low',
              ),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // Add .toString() to the session.id
            // Change these lines in your TabBarView
            _ImageGrid(
              sessionId: session.id.toString(), // Pass the ID "2"
              folder: 'good',
            ),
            _ImageGrid(
              sessionId: session.id.toString(), // Pass the ID "2"
              folder: 'bad',
            ),
          ],
        ),
      ),
    );
  }
}

class _ImageGrid extends StatelessWidget {
  final String sessionId;
  final String folder;

  const _ImageGrid({required this.sessionId, required this.folder});

  Future<List<String>> _fetchImageUrls() async {
    final response = await Supabase.instance.client
        .from('cacao_images')
        .select('filename')
        .eq('batch_id', sessionId)
        .eq('classification', folder);

    final List data = response as List;

    return data.map((item) {
      return Supabase.instance.client.storage
          .from('images')
          .getPublicUrl(item['filename'] as String);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<String>>(
      future: _fetchImageUrls(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(color: Color(0xFF3f2e26)));
        }

        final urls = snapshot.data ?? [];

        if (urls.isEmpty) {
          return const Center(
            child:
                Text('No images found.', style: TextStyle(color: Colors.grey)),
          );
        }

        return GridView.builder(
          padding: const EdgeInsets.all(2),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 2,
            mainAxisSpacing: 2,
          ),
          itemCount: urls.length,
          itemBuilder: (context, index) {
            // 'index' is defined here
            return GestureDetector(
              onTap: () {
                showDialog(
                  context: context,
                  builder: (_) => Dialog(
                    backgroundColor: Colors.transparent,
                    insetPadding:
                        EdgeInsets.zero, // Allows the image to be larger
                    child: Stack(
                      alignment: Alignment.topRight,
                      children: [
                        InteractiveViewer(
                          child: Image.network(urls[index]),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close,
                              color: Colors.white, size: 30),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                );
              },
              child: Image.network(
                urls[index],
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  color: Colors.grey[300],
                  child: const Icon(Icons.broken_image, color: Colors.grey),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
