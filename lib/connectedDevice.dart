import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'sorting_service.dart';

class ConnectedDevicePage extends StatefulWidget {
  const ConnectedDevicePage({super.key});

  @override
  State<ConnectedDevicePage> createState() => _ConnectedDevicePageState();
}

class _ConnectedDevicePageState extends State<ConnectedDevicePage> {
  final TextEditingController _serialController = TextEditingController();
  List<String> _connectedDevices = [];
  bool _isLoading = true;
  final String _storageKey = 'connected_devices';
  bool _isConnecting = false; // New state for the button loading
  String? _activeDeviceId;

  @override
  void initState() {
    super.initState();
    _loadDevices();
  }

  @override
  void dispose() {
    _serialController.dispose();
    super.dispose();
  }

  // --- Logic Functions ---

  Future<void> _loadDevices() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      _connectedDevices = prefs.getStringList(_storageKey) ?? [];

      // --- ADD THIS LINE HERE ---
      _activeDeviceId = prefs.getString('connected_device_id');

      _isLoading = false;
    });
  }

  Future<void> _saveDevices() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.setStringList(_storageKey, _connectedDevices);
  }

  // 1. Update the Connect Logic
  Future<void> _connectedDevice() async {
    final String serialNumber = _serialController.text.trim();
    if (serialNumber.isEmpty) return;

    if (_connectedDevices.contains(serialNumber)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(tr('device_already_exists')),
            backgroundColor: Colors.red),
      );
      return;
    }

    setState(() => _isConnecting = true);

    try {
      final supabase = Supabase.instance.client;
      final data = await supabase
          .from('registered_devices')
          .select()
          .eq('device_id', serialNumber)
          .maybeSingle();

      if (data != null) {
        setState(() {
          _connectedDevices.add(serialNumber);
          _isConnecting = false;
        });

        _serialController.clear();

        // --- ADD THESE LINES ---
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setStringList(_storageKey, _connectedDevices);
        // Save the ACTIVE device ID for the SortingService
        await prefs.setString('connected_device_id', serialNumber);
        // Restart the stream immediately with the new ID
        await SortingService.instance.init();
        // -----------------------

        FocusScope.of(context).unfocus();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(tr('device_connected')),
              backgroundColor: Colors.green),
        );
      } else {
        setState(() => _isConnecting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(tr('device_not_found')),
              backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      setState(() => _isConnecting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("Connection Error. Please check internet."),
            backgroundColor: Colors.orange),
      );
    }
  }

  // 2. Update the Disconnect Logic
  void _disconnectDevice(int index) async {
    final String removedId = _connectedDevices[index];

    setState(() {
      _connectedDevices.removeAt(index);
    });

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_storageKey, _connectedDevices);

    // --- ADD THESE LINES ---
    // If we removed the currently active device, clear it from SortingService too
    String? activeId = prefs.getString('connected_device_id');
    if (activeId == removedId) {
      await prefs.remove('connected_device_id');
      await SortingService.instance.init(); // This will stop the stream
    }
    // -----------------------

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(tr('device_removed_success')),
          backgroundColor: Colors.grey),
    );
  }

  // --- Dialogs ---

  Future<void> _showDisconnectDialog(int index) async {
    final String serialNumber = _connectedDevices[index];

    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          title: const Icon(
            Icons.link_off,
            color: Colors.red,
            size: 40,
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tr('disconnect_confirm'),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                '"$serialNumber"',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          actions: <Widget>[
            // "Cancel" Button
            SizedBox(
              width: 125,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.black87,
                  side: const BorderSide(color: Colors.grey),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(tr('cancel')),
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                },
              ),
            ),

            // "Disconnect" Button
            SizedBox(
              width: 125,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFc82729),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(tr('yes')), // Or tr('disconnect')
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  _disconnectDevice(index);
                },
              ),
            ),
          ],
          actionsAlignment: MainAxisAlignment.center,
          actionsPadding:
              const EdgeInsets.only(bottom: 20, left: 20, right: 20),
        );
      },
    );
  }

  // --- UI Build ---

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFe9e7e8),
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: const Color(0xFF3f2e26),
        automaticallyImplyLeading: false,
        flexibleSpace: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Stack(
                alignment: Alignment.centerLeft,
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: const Padding(
                      padding: EdgeInsets.only(left: 20, bottom: 3),
                      child: Icon(
                        Icons.arrow_back_ios,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                  ),
                  Center(
                    child: Text(
                      tr('connected_device'),
                      style: const TextStyle(color: Colors.white, fontSize: 18),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 10),
            Text(
              tr('enter_serial_number'),
              style: const TextStyle(
                  color: Colors.black54,
                  fontSize: 16,
                  fontWeight: FontWeight.w400),
            ),
            const SizedBox(height: 5),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              height: 60,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: TextField(
                controller: _serialController,
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  hintText: "A0000",
                  hintStyle: TextStyle(color: Colors.grey),
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Connect Button
            GestureDetector(
              onTap: _isConnecting
                  ? null
                  : _connectedDevice, // Disable button while loading
              child: Container(
                width: double.infinity,
                alignment: Alignment.center,
                height: 40,
                decoration: BoxDecoration(
                  color: _isConnecting ? Colors.grey : const Color(0xFFC9B7AB),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: _isConnecting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2),
                      )
                    : Text(
                        tr('connect'),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w500),
                      ),
              ),
            ),
            const SizedBox(height: 30),

            // List of Devices
            Container(
              height: 550,
              decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(8)),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF3f2e26),
                        ),
                      )
                    : _connectedDevices.isEmpty
                        ? Center(
                            child: Text(
                              tr('no_devices'),
                              style: const TextStyle(
                                  color: Colors.grey, fontSize: 16),
                            ),
                          )
                        : ListView.separated(
                            itemCount: _connectedDevices.length,
                            itemBuilder: (BuildContext context, int index) {
                              return ListTile(
                                title: Text(
                                  _connectedDevices[index],
                                  style: TextStyle(
                                    fontSize: 16,
                                    // Bold the text if this is the currently active device
                                    fontWeight: _activeDeviceId ==
                                            _connectedDevices[index]
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    color: _activeDeviceId ==
                                            _connectedDevices[index]
                                        ? Colors.green
                                        : Colors.black,
                                  ),
                                ),
                                onTap: () async {
                                  final selectedId = _connectedDevices[index];
                                  final prefs =
                                      await SharedPreferences.getInstance();

                                  // Save this as the active ID
                                  await prefs.setString(
                                      'connected_device_id', selectedId);

                                  // Refresh the SortingService stream
                                  await SortingService.instance.init();

                                  // Update the UI to show which one is selected
                                  setState(() {
                                    _activeDeviceId = selectedId;
                                  });

                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                        content:
                                            Text("Switched to $selectedId")),
                                  );
                                },
                                trailing: IconButton(
                                  icon: const Icon(Icons.link_off,
                                      color: Colors.redAccent),
                                  onPressed: () => _showDisconnectDialog(index),
                                ),
                              );
                            },
                            separatorBuilder:
                                (BuildContext context, int index) {
                              return const Divider(
                                height: 1,
                                color: Colors.grey,
                              );
                            },
                          ),
              ),
            )
          ],
        ),
      ),
    );
  }
}
