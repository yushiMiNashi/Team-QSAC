import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:easy_localization/easy_localization.dart';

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
      _isLoading = false;
    });
  }

  Future<void> _saveDevices() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.setStringList(_storageKey, _connectedDevices);
  }

  void _connectedDevice() {
    // Trim removes spaces from start/end
    final String serialNumber = _serialController.text.trim();

    if (serialNumber.isNotEmpty) {
      // 1. Check for duplicates
      if (_connectedDevices.contains(serialNumber)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr('device_already_exists')),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 2),
          ),
        );
        return;
      }

      // 2. Add Device
      setState(() {
        _connectedDevices.add(serialNumber);
      });

      _serialController.clear();
      _saveDevices();

      // 3. Success Feedback
      FocusScope.of(context).unfocus(); // Close keyboard
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('device_added_success')),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _disconnectDevice(int index) {
    setState(() {
      _connectedDevices.removeAt(index);
    });
    _saveDevices();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(tr('device_removed_success')),
        backgroundColor: Colors.grey,
        duration: const Duration(seconds: 2),
      ),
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
              onTap: _connectedDevice,
              child: Container(
                width: double.infinity,
                alignment: Alignment.center,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFC9B7AB),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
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
                                  style: const TextStyle(fontSize: 16),
                                ),
                                trailing: IconButton(
                                  icon: const Icon(
                                    Icons.link_off,
                                    color: Colors.redAccent,
                                  ),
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
