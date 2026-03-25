import 'package:flutter/material.dart';
import 'package:logbook_app_031/features/auth/login_view.dart';

class OnBoardingView extends StatefulWidget {
  const OnBoardingView({super.key});

  @override
  State<OnBoardingView> createState() => _OnBoardingViewState();
}

class _OnBoardingViewState extends State<OnBoardingView> {
  int _step = 1;

  final List<Map<String, String>> onboardingData = [
  {
    "title": "Pencatatan Mudah",
    "desc": "Catat setiap progres langkahmu dengan mudah dan cepat.",
    
  },
  {
    "title": "Keamanan Terjamin",
    "desc": "Data aktivitasmu aman terjaga dengan sistem Gatekeeper.",
  },
  {
    "title": "Riwayat Terintegrasi",
    "desc": "Pantau riwayat perubahan angka kapan saja secara permanen.",
  },
];

  void _nextStep() {
    setState(() {
      if (_step < 3) {
        _step++;
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const LoginView()),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
          Image.asset(
            'assets/images/onboarding$_step.png',
            height: 300,
            fit: BoxFit.contain,
          ),

          const SizedBox(height: 40),
          
          Text(
            onboardingData[_step - 1]["title"]!,
            style: const TextStyle(
              fontSize: 24, 
              fontWeight: FontWeight.bold,
              color: Color(0xFF607D8B),
            ),
          ),
          
          const SizedBox(height: 15),
          
          Text(
            onboardingData[_step - 1]["desc"]!,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, color: Colors.grey),
          ),
          
          const SizedBox(height: 50),
          
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(3, (index) => Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              height: 8,
              width: _step == index + 1 ? 24 : 8,
              decoration: BoxDecoration(
                color: _step == index + 1 ? const Color(0xFF607D8B) : Colors.grey[300],
                borderRadius: BorderRadius.circular(4),
              ),
            )),
          ),

          const SizedBox(height: 50),

          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF607D8B),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: _nextStep,
              child: Text(_step < 3 ? "Lanjut" : "Mulai Sekarang"),
            ),
          ),
        ],),
      )
    );
  }
}