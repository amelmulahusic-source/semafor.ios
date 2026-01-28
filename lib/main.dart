import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';

void main() => runApp(SemaforApp());

class SemaforApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'SEMAFOR',
      theme: ThemeData(
        brightness: Brightness.dark,
        primaryColor: Colors.blueAccent,
        scaffoldBackgroundColor: const Color(0xFF121212),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
          focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.blueAccent)),
        ),
      ),
      home: KontrolerScreen(),
    );
  }
}

class KontrolerScreen extends StatefulWidget {
  @override
  _KontrolerScreenState createState() => _KontrolerScreenState();
}

class _KontrolerScreenState extends State<KontrolerScreen> {
  // Postavi IP adresu svog Raspberry Pi-ja
  final TextEditingController _ipController = TextEditingController(text: "192.168.1.22");
  final TextEditingController _homeNameInput = TextEditingController();
  final TextEditingController _awayNameInput = TextEditingController();
  final TextEditingController _timeInput = TextEditingController(text: "10");

  String homeName = "DOMAĆIN";
  String awayName = "GOST";
  int homeScore = 0;
  int awayScore = 0;
  String timeStr = "00:00";
  bool isRunning = false;
  bool isConnected = false;
  Timer? _pollingTimer;

  @override
  void initState() {
    super.initState();
    // Provjera stanja svake sekunde
    _pollingTimer = Timer.periodic(const Duration(seconds: 1), (timer) => fetchState());
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _ipController.dispose();
    _homeNameInput.dispose();
    _awayNameInput.dispose();
    _timeInput.dispose();
    super.dispose();
  }

  // Dohvatanje podataka sa servera
  Future<void> fetchState() async {
    if (_ipController.text.isEmpty) return;
    
    try {
      final response = await http.get(Uri.parse('http://${_ipController.text}:5000/api/display'))
          .timeout(const Duration(milliseconds: 900));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          homeName = data['home_name'] ?? "DOMAĆIN";
          awayName = data['away_name'] ?? "GOST";
          homeScore = data['home_score'] ?? 0;
          awayScore = data['away_score'] ?? 0;
          timeStr = data['main_time'] ?? "00:00";
          isRunning = data['main_running'] ?? false;
          isConnected = true; 
        });
      } else {
        setState(() => isConnected = false);
      }
    } catch (e) {
      setState(() => isConnected = false);
    }
  }

  // Slanje komandi na server
  Future<void> sendCmd(String cmd, [Map<String, dynamic>? extra]) async {
    final Map<String, dynamic> body = {'command': cmd};
    if (extra != null) body.addAll(extra);

    try {
      await http.post(
        Uri.parse('http://${_ipController.text}:5000/api/control'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 2));
      
      fetchState(); // Odmah osvježi nakon klika
    } catch (e) {
      _showErrorSnackBar("Greška: Server nije dostupan!");
    }
  }

  void _showErrorSnackBar(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: Colors.redAccent,
      duration: const Duration(seconds: 1),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text("SEMAFOR", style: TextStyle(letterSpacing: 3, fontWeight: FontWeight.bold)),
          centerTitle: true,
          actions: [
            _statusIndikator(),
          ],
          bottom: const TabBar(
            indicatorColor: Colors.blueAccent,
            tabs: [
              Tab(icon: Icon(Icons.sports_soccer), text: "KONTROLA"),
              Tab(icon: Icon(Icons.settings), text: "POSTAVKE"),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildControlTab(),
            _buildSettingsTab(),
          ],
        ),
      ),
    );
  }

  Widget _statusIndikator() {
    return Padding(
      padding: const EdgeInsets.only(right: 15.0),
      child: Row(
        children: [
          Text(isConnected ? "SPOJEN" : "PREKID", 
               style: TextStyle(fontSize: 10, color: isConnected ? Colors.green : Colors.red, fontWeight: FontWeight.bold)),
          const SizedBox(width: 5),
          Icon(Icons.circle, size: 12, color: isConnected ? Colors.green : Colors.red),
        ],
      ),
    );
  }

  Widget _buildControlTab() {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // VELIKI SAT
            Container(
              margin: const EdgeInsets.symmetric(vertical: 20),
              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 25),
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: isConnected ? Colors.blueAccent : Colors.redAccent, width: 2),
              ),
              child: Text(timeStr, 
                style: const TextStyle(fontSize: 85, color: Colors.yellowAccent, fontWeight: FontWeight.bold, fontFamily: 'monospace')),
            ),
            
            // REZULTATI I TIMOVI
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _scoreWidget(homeName, homeScore, 'home', Colors.blue),
                _scoreWidget(awayName, awayScore, 'away', Colors.red),
              ],
            ),
            
            const SizedBox(height: 40),
            
            // DUGMIĆI ZA TAJMER
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _actionButton(isRunning ? "STOP" : "START", isRunning ? Colors.orange : Colors.green, 
                  () => sendCmd(isRunning ? 'stop_timer' : 'start_timer')),
                const SizedBox(width: 20),
                _actionButton("RESET", Colors.blueGrey, () => sendCmd('reset_timer')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("MREŽNE POSTAVKE", style: TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          TextField(controller: _ipController, decoration: const InputDecoration(labelText: "IP Adresa Raspberry Pi")),
          const SizedBox(height: 30),
          
          const Text("UPRAVLJANJE UTAKMICOM", style: TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          TextField(controller: _homeNameInput, decoration: const InputDecoration(labelText: "Naziv Domaćina")),
          const SizedBox(height: 10),
          TextField(controller: _awayNameInput, decoration: const InputDecoration(labelText: "Naziv Gosta")),
          const SizedBox(height: 15),
          SizedBox(width: double.infinity, child: ElevatedButton(
            onPressed: () => sendCmd('update_names', {'home_name': _homeNameInput.text, 'away_name': _awayNameInput.text}), 
            child: const Text("SPREMI NAZIVE TIMOVA"))),
          
          const Divider(height: 50),
          
          const Text("POSTAVI VRIJEME (MIN)", style: TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: TextField(controller: _timeInput, keyboardType: TextInputType.number)),
              const SizedBox(width: 10),
              ElevatedButton(onPressed: () => sendCmd('set_custom_time', {'minutes': int.tryParse(_timeInput.text) ?? 10}), child: const Text("POSTAVI")),
            ],
          ),
          
          const SizedBox(height: 60),
          
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red[900]),
              onPressed: () => sendCmd('reset_game'),
              child: const Text("RESETUJ CIJELU UTAKMICU", style: TextStyle(color: Colors.white)),
            ),
          ),
          const SizedBox(height: 30),
          const Center(child: Text("Software by Amel Mulahusić 2026", style: TextStyle(color: Colors.grey, fontSize: 11))),
        ],
      ),
    );
  }

  Widget _scoreWidget(String name, int score, String team, Color color) {
    return Column(
      children: [
        Text(name.toUpperCase(), style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color)),
        const SizedBox(height: 5),
        // Ovdje je popravljen FontWeight.w900
        Text("$score", style: const TextStyle(fontSize: 90, fontWeight: FontWeight.w900)),
        Row(
          children: [
            IconButton(icon: const Icon(Icons.remove_circle, size: 45), onPressed: () => sendCmd('update_score', {'team': team, 'score': score - 1})),
            IconButton(icon: Icon(Icons.add_circle, size: 45, color: color), onPressed: () => sendCmd('update_score', {'team': team, 'score': score + 1})),
          ],
        ),
      ],
    );
  }

  Widget _actionButton(String title, Color color, VoidCallback action) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(backgroundColor: color, padding: const EdgeInsets.symmetric(horizontal: 45, vertical: 18)),
      onPressed: action,
      child: Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
    );
  }
}