import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFe9e7e8),

      // ---------------------------------------------------------
      // 1. APP BAR
      // ---------------------------------------------------------
      appBar: AppBar(
        backgroundColor: const Color(0xFF3f2e26),
        centerTitle: true,
        title: Text(
          'about_title'.tr(), // "About"
          style: const TextStyle(color: Colors.white),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),

      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Container(
          // ---------------------------------------------------------
          // 2. MAIN CONTENT CONTAINER
          // ---------------------------------------------------------
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // --- App Logo ---
              Container(
                height: 100,
                width: 100,
                decoration: const BoxDecoration(
                  color: Color(0xFFE9DFD5),
                  shape: BoxShape.circle,
                  image: DecorationImage(
                    image: AssetImage('assets/app-icon2.png'),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // --- Title & Version ---
              const Text(
                "QSAC", 
                style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2.0,
                    color: Color(0xFF573826)),
              ),
              const Padding(
                padding:
                    EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                child: Text(
                  'Quality Sorting and Automation for Cacao', 
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF86543C)),
                ),
              ),
              const Text(
                'v1.0.0 (Capstone Build)', 
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 24),

              // ---------------------------------------------------------
              // 3. SECTIONS
              // ---------------------------------------------------------

              // --- Mission ---
              _buildSectionTitle('mission_title'.tr()), // "Project Mission"
              Text(
                'mission_desc'.tr(),
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 14, height: 1.5, color: Color(0xFF565656)),
              ),
              const SizedBox(height: 24),

              // --- Features ---
              _buildSectionTitle('features_title'.tr()),
              _buildFeatureItem(
                  Icons.sensors, 'iot_title'.tr(), 'iot_desc'.tr()),
              _buildFeatureItem(Icons.analytics_outlined,
                  'analytics_title'.tr(), 'analytics_desc'.tr()),
              _buildFeatureItem(
                  Icons.wifi_off, 'offline_title'.tr(), 'offline_desc'.tr()),
              const SizedBox(height: 24),

              // --- Team ---
              _buildSectionTitle('team_title'.tr()),
              const SizedBox(height: 8),
              _buildDeveloperCard(
                  "Joelou Emmanuel B. Bioc", 'Hardware & Lead Dev'),
              _buildDeveloperCard("Jonnah Mae R. Turiao", 'Data Analysis & QA'),
              _buildDeveloperCard("Ayumi V. Yamada", 'Mobile App & UI/UX'),

              const SizedBox(height: 24),

              // --- Adviser ---
              _buildSectionTitle('adviser_title'.tr()),
              const SizedBox(height: 8),
              _buildDeveloperCard(
                  "Ariel V. Ando, MEng-CpE", 'Research Adviser'.tr()),

              const SizedBox(height: 24),

              // --- School Info ---
              const Text(
                'University of Mindanao, Tagum City', 
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontWeight: FontWeight.bold, color: Color(0xFF573826)),
              ),
              const Text(
                'Department of Information Technology', 
                textAlign: TextAlign.center,
                style:  TextStyle(color: Colors.grey, fontSize: 12),
              ),

              const SizedBox(height: 40),

              // ---------------------------------------------------------
              // 4. FOOTER
              // ---------------------------------------------------------
              const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16.0),
                child: Text(
                  'footer_disclaimer'.tr(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 10,
                      color: Colors.grey,
                      fontStyle: FontStyle.italic),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- Helper Widgets ---

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.2,
          color: Color(0xFF86543C),
        ),
      ),
    );
  }

  Widget _buildFeatureItem(IconData icon, String title, String subtitle) {
    return ListTile(
      leading: Icon(icon, color: const Color(0xFF19B27A)),
      title: Text(title,
          style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: Color(0xFF565656))),
      subtitle: Text(subtitle,
          style: const TextStyle(fontSize: 12, color: Colors.grey)),
      contentPadding: EdgeInsets.zero,
      dense: true,
    );
  }

  Widget _buildDeveloperCard(String name, String role) {
    return Card(
      elevation: 0,
      color: const Color(0xFFF5F5F5),
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFC9B7AB),
          child: Text(name[0],
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.bold)),
        ),
        title: Text(name,
            style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: Color(0xFF573826))),
        subtitle: Text(role,
            style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ),
    );
  }
}
