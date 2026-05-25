import 'package:flutter/material.dart';
import 'package:qsac/logs.dart';
import 'home.dart';
import 'sales.dart';
import 'sorting_service.dart';
import 'marketPrice.dart';
import 'language.dart';
import 'connectedDevice.dart';
import 'about.dart';
import 'helpAndSupport.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:easy_localization/easy_localization.dart';
import 'restart_widget.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SettingsPage extends StatefulWidget {
  final String initialMarketPrice;
  final bool notificationsEnabled;

  const SettingsPage({
    super.key,
    required this.initialMarketPrice,
    required this.notificationsEnabled,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  int _selectedIndex = 3;
  
  late String _marketPrice;
  late bool _notificationsEnabled;

  @override
  void initState() {
    super.initState();
    // Use preloaded values
    _marketPrice = widget.initialMarketPrice;
    _notificationsEnabled = widget.notificationsEnabled;
  }

  // Save notification preference
  Future<void> _saveNotificationPref(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notifications_enabled', value);
  }

  void loadMarketPrice() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      _marketPrice = prefs.getString('market_price') ?? "0";
    });
  }

  void _onItemTapped(int index) async {
    if (index == 0) {
      // Load SharedPreferences to get market price
      final prefs = await SharedPreferences.getInstance();
      final marketPrice = prefs.getString('market_price') ?? "0";

      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (context, animation1, animation2) =>
              HomePage(title: 'QSAC', initialMarketPrice: marketPrice),
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
      );
      return;
    }

    if (index == 1) {
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (context, animation1, animation2) => const LogsPage(),
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
      );
      return;
    }

    if (index == 2) {
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (context, animation1, animation2) => const SalesPage(),
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
      );
      return;
    }

    if (index == 3) {
      return;
    }

    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFe9e7e8),

      //AappBar
      appBar: AppBar(
        backgroundColor: const Color(0xFF3f2e26),
        automaticallyImplyLeading: false,
        flexibleSpace: Padding(
          padding: EdgeInsets.only(bottom: 10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  Text(
                    'settings_title'.tr(),
                    style: const TextStyle(color: Colors.white, fontSize: 18),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),

      //Body
      body: Stack(
        children: [
          SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 100),
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                children: [
                  // Allow Notification
                  const SizedBox(
                    height: 10,
                  ),

                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    width: double.infinity,
                    // height: 60,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            'allow_notifications'.tr(),
                            style: const TextStyle(
                              fontSize: 16,
                              color: Color(0xFF565656),
                              fontWeight: FontWeight.w400,
                            ),
                            // maxLines: 2, // Optionally restrict max lines if needed
                            // overflow: TextOverflow.ellipsis, // Optionally show ellipsis if maxLines is set
                          ),
                        ),

                        const SizedBox(width: 10),

                        //ON/OFF switch
                        Switch(
                          value: _notificationsEnabled,
                          onChanged: (value) {
                            setState(() {
                              _notificationsEnabled = value;
                              _saveNotificationPref(value);
                            });
                          },
                          activeColor: Colors.white,
                          activeTrackColor: Colors.green,
                          inactiveThumbColor: Colors.white,
                          inactiveTrackColor: Colors.grey.shade400,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 10),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.only(left: 20, right: 20),
                    child: Text(
                      'allow_notifications_desc'.tr(),
                      style: const TextStyle(
                        fontSize: 14,
                        color: Colors.grey,
                        height: 1.2,
                      ),
                      textAlign: TextAlign.justify,
                    ),
                  ),

                  const SizedBox(
                    height: 20,
                  ),

                  //Market Price
                  InkWell(
                    onTap: () {
                      Navigator.push(
                        context,
                        PageRouteBuilder(
                          pageBuilder: (context, animation,
                                  secondaryAnimation) =>
                              MarketPricePage(
                                  initialPrice:
                                      _marketPrice, 
                                  onPriceChanged: (newPrice) async {
                                    if (newPrice.isNotEmpty) {
                                      setState(() {
                                        _marketPrice = newPrice;
                                      });

                                      // Save to SharedPreferences
                                      SharedPreferences prefs =
                                          await SharedPreferences.getInstance();
                                      await prefs.setString(
                                          'market_price', newPrice);
                                    }
                                  }),
                          transitionsBuilder:
                              (context, animation, secondaryAnimation, child) {
                            // Slide from right to left
                            const begin = Offset(1.0, 0.0);
                            const end = Offset.zero;
                            const curve = Curves.ease;

                            final tween = Tween(begin: begin, end: end)
                                .chain(CurveTween(curve: curve));
                            final offsetAnimation = animation.drive(tween);

                            return SlideTransition(
                              position: offsetAnimation,
                              child: child,
                            );
                          },
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      height: 60,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Text(
                            'market_price'.tr(), 
                            style: const TextStyle(
                              fontSize: 16,
                              color: Color(0xFF565656),
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            "$_marketPrice/kg",
                            style: const TextStyle(color: Colors.black54),
                          ),
                          const SizedBox(width: 10),
                          const Icon(
                            Icons.arrow_forward_ios,
                            color: Colors.grey,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(
                    height: 10,
                  ),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      'market_price_desc'.tr(),
                      style: const TextStyle(
                        fontSize: 14,
                        color: Colors.grey,
                        height: 1.2,
                      ),
                      textAlign: TextAlign.justify,
                    ),
                  ),

                  const SizedBox(
                    height: 20,
                  ),

                  // Second container with settings
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        // Connected Device
                        InkWell(
                          onTap: () {
                            Navigator.push(
                              context,
                              PageRouteBuilder(
                                pageBuilder:
                                    (context, animation, secondaryAnimation) =>
                                        const ConnectedDevicePage(),
                                transitionsBuilder: (context, animation,
                                    secondaryAnimation, child) {
                                  const begin =
                                      Offset(1.0, 0.0); // Slide from right
                                  const end = Offset.zero;
                                  const curve = Curves.ease;

                                  final tween = Tween(begin: begin, end: end)
                                      .chain(CurveTween(curve: curve));
                                  final offsetAnimation =
                                      animation.drive(tween);

                                  return SlideTransition(
                                    position: offsetAnimation,
                                    child: child,
                                  );
                                },
                              ),
                            );
                          },
                          child: Container(
                            width: double.infinity,
                            height: 65,
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.cast_connected_outlined,
                                    color: Colors.grey, size: 25),
                                const SizedBox(width: 20),
                                Text(
                                  'connected_device'.tr(),
                                  style: const TextStyle(
                                    color: Color(0xFF565656),
                                    fontSize: 16,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                                const Spacer(),
                                const Icon(Icons.arrow_forward_ios,
                                    color: Colors.grey, size: 20),
                              ],
                            ),
                          ),
                        ),
                        const Divider(
                            color: Colors.grey, thickness: 1, height: 0),

                        // Language
                        InkWell(
                          onTap: () {
                            Navigator.push(
                              context,
                              PageRouteBuilder(
                                pageBuilder:
                                    (context, animation, secondaryAnimation) =>
                                        const LanguagePage(),
                                transitionsBuilder: (context, animation,
                                    secondaryAnimation, child) {
                                  const begin = Offset(1.0, 0.0);
                                  const end = Offset.zero;
                                  const curve = Curves.ease;

                                  final tween = Tween(begin: begin, end: end)
                                      .chain(CurveTween(curve: curve));
                                  final offsetAnimation =
                                      animation.drive(tween);

                                  return SlideTransition(
                                    position: offsetAnimation,
                                    child: child,
                                  );
                                },
                              ),
                            );
                          },
                          child: Container(
                            width: double.infinity,
                            height: 65,
                            padding: const EdgeInsets.all(20),
                            child: Row(
                              children: [
                                const Icon(Icons.language,
                                    color: Colors.grey, size: 25),
                                const SizedBox(width: 20),
                                Text(
                                  'language'.tr(),
                                  style: const TextStyle(
                                    color: Color(0xFF565656),
                                    fontSize: 16,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                                const Spacer(),
                                const Icon(Icons.arrow_forward_ios,
                                    color: Colors.grey, size: 20),
                              ],
                            ),
                          ),
                        ),
                        const Divider(
                            color: Colors.grey, thickness: 1, height: 0),

                        // User Guide
                        // Container(
                        //   width: double.infinity,
                        //   height: 65,
                        //   padding: const EdgeInsets.all(20),
                        //   child: Row(
                        //     children: [
                        //       const Icon(Icons.book_outlined,
                        //           color: Colors.grey, size: 25),
                        //       const SizedBox(width: 20),
                        //       Text(
                        //         'user_guide'.tr(),
                        //         style: const TextStyle(
                        //           color: Color(0xFF565656),
                        //           fontSize: 16,
                        //           fontWeight: FontWeight.w400,
                        //         ),
                        //       ),
                        //       const Spacer(),
                        //       const Icon(Icons.arrow_forward_ios,
                        //           color: Colors.grey, size: 20),
                        //     ],
                        //   ),
                        // ),
                        // const Divider(
                        //     color: Colors.grey, thickness: 1, height: 0),

                        // Help and Support
                        InkWell(
                          onTap: () {
                            Navigator.push(
                              context,
                              PageRouteBuilder(
                                pageBuilder: (context, animation,
                                        secondaryAnimation) =>
                                    const ContactSupportPage(), 
                                transitionsBuilder: (context, animation,
                                    secondaryAnimation, child) {
                                  const begin = Offset(1.0, 0.0);
                                  const end = Offset.zero;
                                  const curve = Curves.ease;

                                  final tween = Tween(begin: begin, end: end)
                                      .chain(CurveTween(curve: curve));
                                  final offsetAnimation =
                                      animation.drive(tween);

                                  return SlideTransition(
                                    position: offsetAnimation,
                                    child: child,
                                  );
                                },
                              ),
                            );
                          },
                          child: Container(
                            width: double.infinity,
                            height: 65,
                            padding: const EdgeInsets.all(20),
                            child: Row(
                              children: [
                                const Icon(Icons.support_agent_outlined,
                                    color: Colors.grey, size: 25),
                                const SizedBox(width: 20),
                                Text(
                                  'help_support'.tr(),
                                  style: const TextStyle(
                                    color: Color(0xFF565656),
                                    fontSize: 16,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                                const Spacer(),
                                const Icon(Icons.arrow_forward_ios,
                                    color: Colors.grey, size: 20),
                              ],
                            ),
                          ),
                        ),
                        const Divider(
                            color: Colors.grey, thickness: 1, height: 0),

                        // About
                        InkWell(
                          onTap: () {
                            Navigator.push(
                              context,
                              PageRouteBuilder(
                                pageBuilder: (context, animation,
                                        secondaryAnimation) =>
                                    const AboutPage(), // Navigate to AboutPage
                                transitionsBuilder: (context, animation,
                                    secondaryAnimation, child) {
                                  const begin = Offset(1.0, 0.0);
                                  const end = Offset.zero;
                                  const curve = Curves.ease;

                                  final tween = Tween(begin: begin, end: end)
                                      .chain(CurveTween(curve: curve));
                                  final offsetAnimation =
                                      animation.drive(tween);

                                  return SlideTransition(
                                    position: offsetAnimation,
                                    child: child,
                                  );
                                },
                              ),
                            );
                          },
                          child: Container(
                            width: double.infinity,
                            height: 65,
                            padding: const EdgeInsets.all(20),
                            child: Row(
                              children: [
                                const Icon(Icons.help_outline_sharp,
                                    color: Colors.grey, size: 25),
                                const SizedBox(width: 20),
                                Text(
                                  'about'.tr(),
                                  style: const TextStyle(
                                    color: Color(0xFF565656),
                                    fontSize: 16,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                                const Spacer(),
                                const Icon(Icons.arrow_forward_ios,
                                    color: Colors.grey, size: 20),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(
                    height: 70,
                  ),

                  // Reset
                  InkWell(
                    onTap: () {
                      showDialog(
                        context: context,
                        builder: (context) => Dialog(
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [

                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 15),
                                child: Text(
                                  'reset_all'.tr(),
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),


                              Container(
                                height: 4,
                                color: Colors.red,
                                width: double.infinity,
                              ),


                              Container(
                                color: Colors.orange.shade100,
                                width: double.infinity,
                                padding: const EdgeInsets.all(15),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment
                                      .center, 
                                  crossAxisAlignment: CrossAxisAlignment
                                      .center, 
                                  children: [
                                    const Icon(
                                      Icons.warning,
                                      color: Colors.red,
                                      size: 35,
                                    ),
                                    const SizedBox(width: 15),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'warning'.tr(),
                                            style: const TextStyle(
                                              color: Colors.red,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'warning_desc'.tr(),
                                            style: const TextStyle(
                                              color: Colors.red,
                                              fontWeight: FontWeight.normal,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 10),

                              // Confirmation text
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 15),
                                child: Text(
                                  'confirm_reset'.tr(),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),



                              // Buttons
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                    vertical: 20,
                                    horizontal:
                                        25),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: () =>
                                            Navigator.of(context).pop(),
                                        style: OutlinedButton.styleFrom(
                                          side: const BorderSide(
                                              color: Colors.grey),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                                8), 
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                              vertical:
                                                  12), 
                                        ),
                                        child: Text(
                                          'cancel'.tr(),
                                          style: const TextStyle(color: Colors.black),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(
                                        width: 20), 
                                    Expanded(
                                      child: ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.red,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 12),
                                        ),
                                        onPressed: () async {
                                          // 1️⃣ Get the Serial Number and SharedPreferences instance
                                          final prefs = await SharedPreferences
                                              .getInstance();
                                          String? currentSerial = prefs.getString(
                                              'connected_device_id'); // Match your serial key name

                                          // 2️⃣ DELETE FROM SUPABASE (Remote Data)
                                          if (currentSerial != null) {
                                            final supabase =
                                                Supabase.instance.client;
                                            try {
                                              // Deletes only data linked to this specific device
                                              await supabase
                                                  .from('batch_weights')
                                                  .delete()
                                                  .eq('device_id',
                                                      currentSerial);
                                              await supabase
                                                  .from('cacao_images')
                                                  .delete()
                                                  .eq('device_id',
                                                      currentSerial);
                                              await supabase
                                                  .from('market_prices')
                                                  .delete()
                                                  .eq('device_id',
                                                      currentSerial);
                                            } catch (e) {
                                              debugPrint(
                                                  "Supabase clear failed: $e");
                                            }
                                          }

                                          // 3️⃣ RESET LANGUAGE (The part you asked about)
                                          // We close the dialog first so the context remains valid
                                          Navigator.of(context).pop();
                                          await context
                                              .setLocale(const Locale('en'));

                                          // 4️⃣ CLEAR LOCAL STORAGE (The "Logs" and settings)
                                          await prefs.clear();
                                          await prefs.setString(
                                              'selectedLocale',
                                              'en'); // Re-save English so it sticks
                                          await prefs.remove('selectedCountry');

                                          // 5️⃣ CLEAR IN-MEMORY DATA (Wipes the Logs Page data)
                                          SalesStorage()
                                              .salesList
                                              .clear(); // Clears the Sales memory
                                          SortingService.instance.sessions
                                              .clear(); // THIS clears your LogsPage data!

                                          // 6️⃣ RESTART APP
                                          RestartWidget.restartApp(context);
                                        },

                                        child: Text(
                                          'reset'.tr(),
                                          style: const TextStyle(
                                              color: Colors.white),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            ],
                          ),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      width: double.infinity,
                      height: 60,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Text(
                            'reset_all'.tr(),
                            style: const TextStyle(
                              color: Colors.red,
                              fontSize: 16,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(
                    height: 10,
                  ),

                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    width: double.infinity,
                    child: Text(
                      'reset_all_desc'.tr(),
                      style: const TextStyle(
                        fontSize: 14,
                        color: Colors.grey,
                        height: 1.2,
                      ),
                      textAlign: TextAlign.justify,
                    ),
                  )
                ],
              ),
            ),
          ),

          // NavBar
          _buildBottomNavBar()
        ],
      ),
    );
  }

  Widget _buildBottomNavBar() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: ClipRRect(
        child: BottomNavigationBar(
          backgroundColor: const Color(0xFFE9DFD5),
          currentIndex: _selectedIndex,
          onTap: _onItemTapped,
          selectedItemColor: const Color(0xFF573826),
          unselectedItemColor: Colors.grey,
          type: BottomNavigationBarType.fixed,
          iconSize: 27,
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
            BottomNavigationBarItem(
                icon: Icon(Icons.description), label: 'Reports'),
            BottomNavigationBarItem(
                icon: Icon(Icons.attach_money), label: 'Sales'),
            BottomNavigationBarItem(
                icon: Icon(Icons.settings), label: 'Settings'),
          ],
          elevation: 5,
        ),
      ),
    );
  }
}
