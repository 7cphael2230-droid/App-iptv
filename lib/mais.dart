import 'dart:convert';
import 'dart:math';

import 'package:chewie/chewie.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

const spiderRed = Color(0xFFE23636);
const spiderBlue = Color(0xFF1B3A8C);
const spiderDark = Color(0xFF0A0F24);

void main() => runApp(const IptvApp());

class IptvApp extends StatelessWidget {
  const IptvApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Aranha TV',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: spiderDark,
        colorScheme: const ColorScheme.dark(
          primary: spiderRed,
          secondary: spiderBlue,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: spiderRed,
          foregroundColor: Colors.white,
        ),
        useMaterial3: true,
      ),
      home: const StartPage(),
    );
  }
}

class Session {
  final String server, user, pass;
  Session(this.server, this.user, this.pass);

  String get base =>
      server.endsWith('/') ? server.substring(0, server.length - 1) : server;
  String api(String action) =>
      '$base/player_api.php?username=$user&password=$pass&action=$action';
  String streamUrl(String id) => '$base/live/$user/$pass/$id.m3u8';
}

class WebPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color.fromRGBO(255, 255, 255, 0.10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final center = Offset(size.width, 0);
    final maxR = size.height * 0.9;
    const rays = 7;
    Offset point(double r, int i) {
      final a = (i / rays) * (pi / 2);
      return center + Offset(-r * cos(a), r * sin(a));
    }

    for (int i = 0; i <= rays; i++) {
      canvas.drawLine(center, point(maxR, i), paint);
    }
    for (int k = 1; k <= 6; k++) {
      final r = maxR * k / 6;
      final path = Path()..moveTo(point(r, 0).dx, point(r, 0).dy);
      for (int i = 1; i <= rays; i++) {
        path.lineTo(point(r, i).dx, point(r, i).dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class StartPage extends StatefulWidget {
  const StartPage({super.key});

  @override
  State<StartPage> createState() => _StartPageState();
}

class _StartPageState extends State<StartPage> {
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final s = p.getString('server');
    final u = p.getString('user');
    final pw = p.getString('pass');
    if (!mounted) return;
    final Widget page = (s != null && u != null && pw != null)
        ? ChannelsPage(session: Session(s, u, pw))
        : const LoginPage();
    Navigator.of(context)
        .pushReplacement(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _server = TextEditingController();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  bool _loading = false;
  String? _error;

  Future<void> _login() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    var server = _server.text.trim();
    if (!server.startsWith('http')) server = 'http://$server';
    final s = Session(
      server,
      Uri.encodeComponent(_user.text.trim()),
      Uri.encodeComponent(_pass.text.trim()),
    );
    try {
      final r = await http
          .get(Uri.parse(s.api('get_live_categories')))
          .timeout(const Duration(seconds: 20));
      if (r.statusCode != 200) throw 'Servidor respondeu ${r.statusCode}';
      final data = jsonDecode(r.body);
      if (data is! List) throw 'Usuário ou senha inválidos';
      final p = await SharedPreferences.getInstance();
      await p.setString('server', s.server);
      await p.setString('user', s.user);
      await p.setString('pass', s.pass);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => ChannelsPage(session: s)),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Não consegui entrar: $e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [spiderBlue, spiderDark],
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: WebPainter())),
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Text('🕷️',
                        style: TextStyle(fontSize: 64)),
                    const Text('Aranha TV',
                        style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: Colors.white)),
                    const SizedBox(height: 24),
                    TextField(
                      controller: _server,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                          labelText: 'Servidor',
                          border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _user,
                      decoration: const InputDecoration(
                          labelText: 'Usuário',
                          border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _pass,
                      obscureText: true,
                      decoration: const InputDecoration(
                          labelText: 'Senha',
                          border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 16),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(_error!,
                            style:
                                const TextStyle(color: Colors.amberAccent)),
                      ),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton(
                        onPressed: _loading ? null : _login,
                        child: _loading
                            ? const CircularProgressIndicator()
                            : const Text('Entrar'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ChannelsPage extends StatefulWidget {
  final Session session;
  const ChannelsPage({super.key, required this.session});

  @override
  State<ChannelsPage> createState() => _ChannelsPageState();
}

class _ChannelsPageState extends State<ChannelsPage> {
  List<dynamic> _channels = [];
  List<dynamic> _cats = [];
  Set<String> _favs = {};
  String _search = '';
  String? _cat;
  bool _onlyFavs = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      _favs = (p.getStringList('favs') ?? []).toSet();
      final s = widget.session;
      final c = await http
          .get(Uri.parse(s.api('get_live_categories')))
          .timeout(const Duration(seconds: 30));
      final l = await http
          .get(Uri.parse(s.api('get_live_streams')))
          .timeout(const Duration(seconds: 60));
      final cats = jsonDecode(utf8.decode(c.bodyBytes)) as List<dynamic>;
      final chans = jsonDecode(utf8.decode(l.bodyBytes)) as List<dynamic>;
      if (!mounted) return;
      setState(() {
        _cats = cats;
        _channels = chans;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Não consegui carregar: $e';
        _loading = false;
      });
    }
  }

  Future<void> _toggleFav(String id) async {
    setState(() {
      if (!_favs.remove(id)) _favs.add(id);
    });
    final p = await SharedPreferences.getInstance();
    await p.setStringList('favs', _favs.toList());
  }

  Future<void> _logout() async {
    final p = await SharedPreferences.getInstance();
    await p.remove('server');
    await p.remove('user');
    await p.remove('pass');
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginPage()),
    );
  }

  Widget _icon(String url) {
    if (url.isEmpty || !url.startsWith('http')) {
      return const Icon(Icons.tv, color: spiderRed);
    }
    return Image.network(
      url,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => const Icon(Icons.tv, color: spiderRed),
    );
  }

  Widget _chip(String label, String? id) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(
          label: Text(label),
          selected: _cat == id,
          selectedColor: spiderBlue,
          onSelected: (_) => setState(() => _cat = id),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final shown = _channels.where((c) {
      final id = '${c['stream_id']}';
      if (_onlyFavs && !_favs.contains(id)) return false;
      if (_cat != null && '${c['category_id']}' != _cat) return false;
      return '${c['name']}'.toLowerCase().contains(_search.toLowerCase());
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('🕷️ Aranha TV'),
        actions: [
          IconButton(
            icon: Icon(_onlyFavs ? Icons.star : Icons.star_border),
            onPressed: () => setState(() => _onlyFavs = !_onlyFavs),
          ),
          IconButton(icon: const Icon(Icons.logout), onPressed: _logout),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_error!),
                  ),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: TextField(
                        decoration: const InputDecoration(
                          hintText: 'Buscar canal',
                          prefixIcon: Icon(Icons.search),
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (v) => setState(() => _search = v),
                      ),
                    ),
                    SizedBox(
                      height: 44,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        children: [
                          _chip('Todos', null),
                          for (final c in _cats)
                            _chip('${c['category_name']}',
                                '${c['category_id']}'),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: shown.length,
                        itemBuilder: (context, i) {
                          final c = shown[i];
                          final id = '${c['stream_id']}';
                          return ListTile(
                            leading: SizedBox(
                              width: 48,
                              height: 48,
                              child: _icon('${c['stream_icon'] ?? ''}'),
                            ),
                            title: Text('${c['name']}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis),
                            trailing: IconButton(
                              icon: Icon(
                                _favs.contains(id)
                                    ? Icons.star
                                    : Icons.star_border,
                                color: spiderRed,
                              ),
                              onPressed: () => _toggleFav(id),
                            ),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => PlayerPage(
                                  title: '${c['name']}',
                                  url: widget.session.streamUrl(id),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
    );
  }
}

class PlayerPage extends StatefulWidget {
  final String title, url;
  const PlayerPage({super.key, required this.title, required this.url});

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  VideoPlayerController? _video;
  ChewieController? _chewie;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final v = VideoPlayerController.networkUrl(Uri.parse(widget.url));
      await v.initialize();
      final c = ChewieController(
        videoPlayerController: v,
        autoPlay: true,
        isLive: true,
        aspectRatio: v.value.aspectRatio,
      );
      if (!mounted) {
        c.dispose();
        v.dispose();
        return;
      }
      setState(() {
        _video = v;
        _chewie = c;
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Não consegui abrir esse canal.');
    }
  }

  @override
  void dispose() {
    _chewie?.dispose();
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Center(
        child: _error != null
            ? Text(_error!)
            : _chewie == null
                ? const CircularProgressIndicator()
                : Chewie(controller: _chewie!),
      ),
    );
  }
}
