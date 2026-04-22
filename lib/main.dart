import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: AssistantScreen(),
    );
  }
}

class AssistantScreen extends StatefulWidget {
  @override
  _AssistantScreenState createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen>
    with SingleTickerProviderStateMixin {
  bool _match(String msg, List<String> keywords) {
    msg = msg.toLowerCase();
    for (var k in keywords) {
      if (msg.contains(k.toLowerCase())) return true;
    }
    return false;
  }
  late AnimationController _controller;
  late Animation<double> _animation;

  SpeechToText speech = SpeechToText();
  FlutterTts tts = FlutterTts();

  bool isListening = false;
  bool isActivated = false;

  String text = "Starting...";

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 800),
    );

    _animation = Tween<double>(begin: 80, end: 140).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _controller.reverse();
      } else if (status == AnimationStatus.dismissed) {
        if (isListening) _controller.forward();
      }
    });

    initTTS();

    // 👋 Welcome
    Future.delayed(Duration(seconds: 1), () {
      welcomeUser();
    });

    // 🎤 Start Listening
    Future.delayed(const Duration(seconds: 1), () {
      startListening();
    });

  }

  void initTTS() async {
    await tts.setLanguage("en-IN");
    await tts.setSpeechRate(0.5);
  }

  void welcomeUser() {
    String msg =
        "${getGreeting()}";
    setState(() => text = msg);
    speak(msg);
  }

  String getGreeting() {
    int hour = DateTime.now().hour;
    if (hour < 12) return "good morning sir, sir aaj ka wether hai!";
    if (hour < 17) return "good afternoon sir!";
    return "good evening sir!";
  }
  bool isProcessing = false;
  String lastWords = "";
  Future<String> getAIResponse(String message) async {
    final url = Uri.parse("https://openrouter.ai/api/v1/chat/completions");

    final response = await http.post(
      url,
      headers: {
        "Authorization": "Bearer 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",
        "Content-Type": "application/json",
        "X-Title": "Rose AI Assistant"
      },
      body: jsonEncode({
        "model": "openai/gpt-3.5-turbo", // or deepseek model
        "messages": [
          {"role": "user", "content": message}
        ]
      }),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      print("---------api key----------");
      print(data);
      print("-------------------");
      return data["choices"][0]["message"]["content"];
    } else {
      print(response.body);
      return "Error from AI";
    }
  }

  Future<void> startListening() async {
    if (isListening) return;

    bool available = await speech.initialize(
      onStatus: (status) {
        print("STATUS: $status");
      },
      onError: (error) {
        print("ERROR: $error");
        setState(() => isListening = false);

        Future.delayed(Duration(seconds: 2), () {
          startListening();
        });
      },
    );

    if (!available) return;

    setState(() => isListening = true);
    _controller.forward();

    speech.listen(
      listenFor: Duration(minutes: 5),
      pauseFor: Duration(seconds: 5),

      // 🔥 IMPORTANT FIX
      partialResults: false,
      cancelOnError: true,

      listenMode: ListenMode.dictation,
      localeId: "en_IN",

      onResult: (result) async {
        String userSpeech = result.recognizedWords
            .toLowerCase()
            .replaceAll(RegExp(r'[^\w\s]'), '')
            .trim();

        if (userSpeech.isEmpty) return;

        // ❌ same input repeat ignore
        if (userSpeech == lastWords) return;

        setState(() => text = userSpeech);

        if (result.finalResult && !isProcessing) {
          isProcessing = true;
          lastWords = userSpeech;

          await speech.stop();
          setState(() => isListening = false);

          String reply = "";

          if (_match(userSpeech, ["rose"])) {
            isActivated = true;
            reply = "yes sir boliye kya madad karu?";
          }
          else if (isActivated) {
            reply = await getAIResponse(userSpeech);
          }
          else {
            reply = "say rose";
          }

          setState(() => text = reply);
          await speak(reply);

          isProcessing = false;
        }
      },
    );
  }



  Future<void> speak(String msg) async {
    await speech.stop();
    setState(() => isListening = false);

    await tts.stop();

    tts.setCompletionHandler(() {
      print("TTS DONE");

      // 🔁 Restart listening ONLY here
      startListening();
    });

    await tts.speak(msg);
  }

  @override
  void dispose() {
    _controller.dispose();
    speech.stop();
    tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text("I am Rose 👩",style: TextStyle(color: Colors.white),),
        centerTitle: true,
        backgroundColor: Colors.black,
      ),
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(height: 10),
          // 👩 Avatar Image
          Center(
            child: CircleAvatar(
              radius: 120,
              backgroundColor: Colors.white38, // 👈 black background
              child: ClipOval(
                child: Image.asset(
                  "assets/img/shijuka.png",
                  width: 200,
                  height: 200,
                  fit: BoxFit.cover, // 👈 important for proper fill
                ),
              ),
            ),
          ),

          SizedBox(height: 30),

          // 🔵 Listening Animation
          AnimatedBuilder(
            animation: _animation,
            builder: (context, child) {
              return Container(
                width: _animation.value,
                height: _animation.value,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: isListening
                        ? [Colors.blueAccent, Colors.blue]
                        : [Colors.grey, Colors.black],
                  ),
                ),
              );
            },
          ),

          SizedBox(height: 30),

          // 💬 Text Output
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SingleChildScrollView(
                child: Text(
                  text,
                  style: TextStyle(color: Colors.white, fontSize: 18),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}