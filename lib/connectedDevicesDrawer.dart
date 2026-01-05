import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:easy_localization/easy_localization.dart';

class ConnectedDevicesDrawer extends StatefulWidget {
  const ConnectedDevicesDrawer({super.key});

  @override
  State<ConnectedDevicesDrawer> createState() => _ConnectedDevicesDrawerState();
}

class _ConnectedDevicesDrawerState extends State<ConnectedDevicesDrawer> {
  // State variables
  List<String> _connectedDevices = [];
  bool _isLoading = true;
  final String _storageKey = 'connected_devices';

  @override
  void initState() {
    super.initState();
    _loadDevices();
  }

  // Load device list from storage
  Future<void> _loadDevices() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    if (!mounted) return;

    setState(() {
      _connectedDevices = prefs.getStringList(_storageKey) ?? [];
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      width: 190,
      backgroundColor: const Color(0xFF3f2e26),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // -------------------------------------------------------
            // 1. DRAWER HEADER
            // -------------------------------------------------------
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16.0, vertical: 20.0),
              child: Row(
                children: [
                  const Icon(Icons.router, color: Colors.white, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      tr('connected_device'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                      // <--- Fix 1: Allow header to wrap to 2 lines
                      maxLines: 2,
                      overflow: TextOverflow.visible,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(color: Colors.white54, height: 1),

            // -------------------------------------------------------
            // 2. DEVICE LIST
            // -------------------------------------------------------
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    )
                  : _connectedDevices.isEmpty
                      ? Center(
                          child: Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 16.0),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.link_off,
                                    color: Colors.white38, size: 40),
                                const SizedBox(height: 10),
                                Text(
                                  tr('no_devices'),
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 14,
                                  ),
                                  textAlign: TextAlign.center,
                                  // <--- Fix 2: Safety for empty state text
                                  maxLines: 3,
                                  overflow: TextOverflow.visible,
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          itemCount: _connectedDevices.length,
                          itemBuilder: (context, index) {
                            return ListTile(
                              contentPadding:
                                  const EdgeInsets.symmetric(horizontal: 16.0),
                              title: Text(
                                _connectedDevices[index],
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                ),
                                // <--- Fix 3: Allow long device names to wrap
                                maxLines: 2,
                                overflow: TextOverflow.visible,
                              ),
                              onTap: () {
                                // Close drawer and optionally return the selected device
                                Navigator.pop(context);
                              },
                            );
                          },
                          separatorBuilder: (context, index) => const Divider(
                            color: Colors.white12,
                            height: 1,
                            indent: 16,
                            endIndent: 16,
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
