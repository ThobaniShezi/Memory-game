import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flip_card/flip_card.dart';
import 'dart:async';
import 'dart:math';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:confetti/confetti.dart'; // NEW

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  MobileAds.instance.initialize();
  runApp(const MemoryGameApp());
}

// ---------------------
// Main App
// ---------------------
class MemoryGameApp extends StatelessWidget {
  const MemoryGameApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Memory Game',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const SplashScreen(),
    );
  }
}

// ---------------------
// Splash Screen
// ---------------------
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 2), () {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const ModeSelectionPage()),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        color: Colors.blueAccent,
        child: Center(
          child: Image.asset('assets/logo.png', width: 200, height: 200),
        ),
      ),
    );
  }
}

// ---------------------
// Mode Selection Screen
// ---------------------
enum GameMode { onePlayer, twoPlayer, bot }

class ModeSelectionPage extends StatefulWidget {
  const ModeSelectionPage({super.key});

  @override
  State<ModeSelectionPage> createState() => _ModeSelectionPageState();
}

class _ModeSelectionPageState extends State<ModeSelectionPage> {
  int _gridSize = 4;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.blue, Colors.lightBlueAccent],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'Memory Game',
                  style: TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.bold,
                      color: Colors.white),
                ),
                const SizedBox(height: 40),
                const Text(
                  'Select Grid Size:',
                  style: TextStyle(color: Colors.white, fontSize: 18),
                ),
                const SizedBox(height: 10),
                DropdownButton<int>(
                  value: _gridSize,
                  dropdownColor: Colors.blueAccent,
                  items: const [
                    DropdownMenuItem(value: 4, child: Text('4x4')),
                    DropdownMenuItem(value: 6, child: Text('6x6')),
                    DropdownMenuItem(value: 8, child: Text('8x8')),
                  ],
                  onChanged: (val) {
                    setState(() {
                      _gridSize = val!;
                    });
                  },
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                    onPressed: () => _startGame(GameMode.onePlayer),
                    style:
                        ElevatedButton.styleFrom(minimumSize: const Size(200, 50)),
                    child: const Text('1 Player')),
                const SizedBox(height: 20),
                ElevatedButton(
                    onPressed: () => _startGame(GameMode.twoPlayer),
                    style:
                        ElevatedButton.styleFrom(minimumSize: const Size(200, 50)),
                    child: const Text('2 Players')),
                const SizedBox(height: 20),
                ElevatedButton(
                    onPressed: () => _startGame(GameMode.bot),
                    style:
                        ElevatedButton.styleFrom(minimumSize: const Size(200, 50)),
                    child: const Text('Player vs Bot')),
                const SizedBox(height: 40),
                ElevatedButton(
                  onPressed: () => SystemNavigator.pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                    minimumSize: const Size(200, 50),
                  ),
                  child: const Text('Quit'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _startGame(GameMode mode) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MemoryGamePage(gameMode: mode, gridSize: _gridSize),
      ),
    );
  }
}

// ---------------------
// Memory Game Page
// ---------------------
class MemoryGamePage extends StatefulWidget {
  final GameMode gameMode;
  final int gridSize;
  const MemoryGamePage({super.key, required this.gameMode, required this.gridSize});

  @override
  State<MemoryGamePage> createState() => _MemoryGamePageState();
}

class _MemoryGamePageState extends State<MemoryGamePage> {
  List<String> _allEmojis = [
    '🍎','🍌','🍒','🍇','🍉','🥝','🍍','🍑','🍓','🍋','🍏','🥭','🍐','🥑','🥥','🍈','🍊','🥔','🌽','🥕','🥦','🥬','🌶️','🫑','🍆','🥒','🧄','🧅'
  ];
  late List<String> _gameIcons;
  late List<GlobalKey<FlipCardState>> _cardKeys;
  late List<bool> _matched;

  int? _firstIndex;
  int? _secondIndex;
  bool _waiting = false;
  bool _gameOver = false;

  int _moves = 0;
  int _seconds = 0;
  Timer? _timer;

  int _currentPlayer = 1;
  int _player1Score = 0;
  int _player2Score = 0;

  // AdMob
  BannerAd? _bannerAd;
  InterstitialAd? _interstitialAd;

  // AudioPlayer
  final AudioPlayer _audioPlayer = AudioPlayer();

  // Confetti
  late ConfettiController _confettiController;

  // High Score
  int _highScore = 0;

  @override
  void initState() {
    super.initState();
    _confettiController =
        ConfettiController(duration: const Duration(seconds: 2));
    _loadHighScore();
    _startGame();
    _loadBannerAd();
    _loadInterstitialAd();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _audioPlayer.dispose();
    _confettiController.dispose();
    super.dispose();
  }

  Future<void> _playSound(String asset) async {
    await _audioPlayer.play(AssetSource('sounds/$asset.mp3'));
  }

  Future<void> _loadHighScore() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      _highScore = prefs.getInt('highScore') ?? 0;
    });
  }

  Future<void> _saveHighScore() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    if (_moves < _highScore || _highScore == 0) {
      prefs.setInt('highScore', _moves);
      setState(() => _highScore = _moves);
    }
  }

  void _loadBannerAd() {
    _bannerAd = BannerAd(
      adUnitId: '<YOUR_BANNER_AD_UNIT_ID>',
      size: AdSize.banner,
      request: const AdRequest(),
      listener: const BannerAdListener(),
    )..load();
  }

  void _loadInterstitialAd() {
    InterstitialAd.load(
      adUnitId: '<YOUR_INTERSTITIAL_AD_UNIT_ID>',
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) => _interstitialAd = ad,
        onAdFailedToLoad: (err) => _interstitialAd = null,
      ),
    );
  }

  void _showInterstitialAd() {
    if (_interstitialAd != null) {
      _interstitialAd!.show();
      _interstitialAd = null;
      _loadInterstitialAd();
    }
  }

  void _startGame() {
    int pairs = (widget.gridSize * widget.gridSize) ~/ 2;
    _gameIcons = _allEmojis.take(pairs).toList();
    _gameIcons = [..._gameIcons, ..._gameIcons]..shuffle(Random());
    _cardKeys = List.generate(_gameIcons.length, (_) => GlobalKey<FlipCardState>());
    _matched = List.generate(_gameIcons.length, (_) => false);

    _firstIndex = null;
    _secondIndex = null;
    _waiting = false;
    _gameOver = false;
    _moves = 0;
    _seconds = 0;
    _currentPlayer = 1;
    _player1Score = 0;
    _player2Score = 0;

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _seconds++);
    });
  }

  Future<void> _onCardTap(int index) async {
    if (_matched[index] || _waiting || _gameOver) return;

    await _playSound('flip');
    _cardKeys[index].currentState?.toggleCard();

    if (_firstIndex == null) {
      _firstIndex = index;
    } else {
      _secondIndex = index;
      _waiting = true;
      _moves++;

      await Future.delayed(const Duration(milliseconds: 800));

      bool match = _gameIcons[_firstIndex!] == _gameIcons[_secondIndex!];

      setState(() {
        if (match) {
  _playSound('match');
  _matched[_firstIndex!] = true;
  _matched[_secondIndex!] = true;

  if (widget.gameMode != GameMode.onePlayer) {
    if (_currentPlayer == 1) {
      _player1Score++;
    } else {
      _player2Score++;
    }
        } else {
          // flip back unmatched
          _cardKeys[_firstIndex!].currentState?.toggleCard();
          _cardKeys[_secondIndex!].currentState?.toggleCard();

          if (widget.gameMode != GameMode.onePlayer) {
            _currentPlayer = _currentPlayer == 1 ? 2 : 1;
          }
        }
        _firstIndex = null;
        _secondIndex = null;
        _waiting = false;
      }});

      if (widget.gameMode == GameMode.bot && _currentPlayer == 2) {
        await Future.delayed(const Duration(milliseconds: 500));
        await _botMove();
      }
    }

    // game over
    if (_matched.every((e) => e)) {
      _gameOver = true;
      _timer?.cancel();
      _playSound('win');
      _confettiController.play(); // <-- confetti
      _saveHighScore();
      _showInterstitialAd();
      Future.delayed(const Duration(milliseconds: 500), () {
        _showGameOverDialog();
      });
    }
  }

  Future<void> _botMove() async {
    List<int> available = [];
    for (int i = 0; i < _gameIcons.length; i++) {
      if (!_matched[i]) available.add(i);
    }
    if (available.length >= 2) {
      available.shuffle();
      await _onCardTap(available[0]);
      await Future.delayed(const Duration(milliseconds: 400));
      await _onCardTap(available[1]);
    }
  }

  void _showGameOverDialog() {
  String winner = '';
  if (widget.gameMode == GameMode.twoPlayer) {
    if (_player1Score > _player2Score) {
      winner = 'Player 1 Wins!';
    } else if (_player2Score > _player1Score) {
      winner = 'Player 2 Wins!';
    } else {
      winner = 'It\'s a Tie!';
    }
  } else if (widget.gameMode == GameMode.bot) {
    if (_player1Score > _player2Score) {
      winner = 'You Won!';
    } else if (_player2Score > _player1Score) {
      winner = 'Bot Wins!';
    } else {
      winner = 'It\'s a Tie!';
    }
  } else {
    winner = 'You Won!';
  }

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(winner),
        content: Text('Moves: $_moves\nTime: $_seconds sec\nHigh Score: $_highScore'),
        actions: [
          TextButton(
              onPressed: () {
                Navigator.pop(context);
                setState(_startGame);
              },
              child: const Text('Play Again')),
          TextButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pop(context);
              },
              child: const Text('Menu')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    double width = MediaQuery.of(context).size.width;
    double spacing = 8;
    double padding = 16;

    double availableHeight = MediaQuery.of(context).size.height -
        MediaQuery.of(context).padding.top;
    if (_bannerAd != null) availableHeight -= _bannerAd!.size.height.toDouble();
    double cardSize =
        (availableHeight - padding * 2 - spacing * (widget.gridSize - 1)) /
            widget.gridSize;

    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                  colors: [Colors.lightBlueAccent, Colors.blueAccent],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  if (_bannerAd != null)
                    SizedBox(
                      height: _bannerAd!.size.height.toDouble(),
                      width: _bannerAd!.size.width.toDouble(),
                      child: AdWidget(ad: _bannerAd!),
                    ),
                  Padding(
                    padding: EdgeInsets.all(padding),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Moves: $_moves',
                                style: const TextStyle(color: Colors.white)),
                            Text('Time: $_seconds s',
                                style: const TextStyle(color: Colors.white)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (widget.gameMode != GameMode.onePlayer)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              Text('Player 1: $_player1Score',
                                  style: const TextStyle(color: Colors.white)),
                              Text(
                                  widget.gameMode == GameMode.bot
                                      ? 'Bot: $_player2Score'
                                      : 'Player 2: $_player2Score',
                                  style: const TextStyle(color: Colors.white)),
                              Text('Turn: Player $_currentPlayer',
                                  style: const TextStyle(color: Colors.white)),
                            ],
                          ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: availableHeight,
                          child: GridView.builder(
                            itemCount: _gameIcons.length,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: widget.gridSize,
                              crossAxisSpacing: spacing,
                              mainAxisSpacing: spacing,
                            ),
                            itemBuilder: (context, index) {
                              return GestureDetector(
                                onTap: () => _onCardTap(index),
                                child: FlipCard(
                                  key: _cardKeys[index],
                                  flipOnTouch: false,
                                  front: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      boxShadow: const [
                                        BoxShadow(
                                            color: Colors.black26,
                                            offset: Offset(2, 2),
                                            blurRadius: 4)
                                      ],
                                    ),
                                  ),
                                  back: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      boxShadow: const [
                                        BoxShadow(
                                            color: Colors.black26,
                                            offset: Offset(2, 2),
                                            blurRadius: 4)
                                      ],
                                    ),
                                    child: Center(
                                      child: Text(
                                        _gameIcons[index],
                                        style: TextStyle(fontSize: cardSize / 2),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            ElevatedButton(
                                onPressed: () => setState(_startGame),
                                child: const Text('Restart')),
                            ElevatedButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text('Menu')),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confettiController,
              blastDirectionality: BlastDirectionality.explosive,
              shouldLoop: false,
              colors: const [
                Colors.red,
                Colors.blue,
                Colors.yellow,
                Colors.green,
                Colors.purple,
                Colors.orange
              ],
              emissionFrequency: 0.05,
              numberOfParticles: 30,
              gravity: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}
