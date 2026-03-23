import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  runApp(const RiassuntoFacileAIApp());
}

class RiassuntoFacileAIApp extends StatelessWidget {
  const RiassuntoFacileAIApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Riassunto Facile AI',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _controller = TextEditingController();

  String titolo = '';
  String categoria = '';
  String riassunto = '';
  bool caricamento = false;

  List<String> preferiti = [];

  List<Map<String, String>> domande = [];
  String quizDomanda = '';
  List<String> quizOpzioni = [];
  int quizCorretta = 0;
  int rispostaSelezionata = -1;

  @override
  void initState() {
    super.initState();
    caricaPreferiti();
  }

  Future<void> caricaPreferiti() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      preferiti = prefs.getStringList('preferiti') ?? [];
    });
  }

  Future<void> salvaPreferiti() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('preferiti', preferiti);
  }

  void aggiungiPreferito() {
    if (titolo.isEmpty) return;

    if (!preferiti.contains(titolo)) {
      setState(() {
        preferiti.add(titolo);
      });

      salvaPreferiti();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Salvato nei preferiti'),
        ),
      );
    }
  }

  void apriPreferiti() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Preferiti'),
        content: SizedBox(
          width: double.maxFinite,
          child: preferiti.isEmpty
              ? const Text('Nessun preferito')
              : ListView(
                  shrinkWrap: true,
                  children: preferiti.map((argomento) {
                    return ListTile(
                      title: Text(argomento),
                      onTap: () {
                        Navigator.pop(context);
                        _controller.text = argomento;
                        cercaArgomento();
                      },
                    );
                  }).toList(),
                ),
        ),
      ),
    );
  }

  Future<void> cercaArgomento() async {
    final testo = _controller.text.trim();

    if (testo.isEmpty) {
      setState(() {
        titolo = '';
        categoria = '';
        riassunto = 'Scrivi un argomento prima di cercare.';
        domande = [];
        quizDomanda = '';
        quizOpzioni = [];
        quizCorretta = 0;
        rispostaSelezionata = -1;
      });
      return;
    }

    setState(() {
      caricamento = true;
      titolo = testo;
      categoria = '';
      riassunto = 'Caricamento...';
      domande = [];
      quizDomanda = '';
      quizOpzioni = [];
      quizCorretta = 0;
      rispostaSelezionata = -1;
    });

    try {
      final response = await http.post(
        Uri.parse('http://127.0.0.1:3000/riassunto'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'argomento': testo}),
      );

      if (response.statusCode != 200) {
        throw Exception('Errore server: ${response.body}');
      }

      final data = jsonDecode(response.body);

      final categoriaRicevuta = (data['categoria'] ?? '').toString();
      final riassuntoRicevuto = (data['riassunto'] ?? '').toString();

      final listaDomande = (data['domande'] as List<dynamic>? ?? [])
          .map(
            (e) => {
              'domanda': (e['domanda'] ?? '').toString(),
              'risposta': (e['risposta'] ?? '').toString(),
            },
          )
          .toList();

      final quiz = data['quiz'] is Map ? data['quiz'] as Map : {};

      final domandaQuiz = (quiz['domanda'] ?? '').toString();
      final opzioniQuiz = (quiz['opzioni'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList();
      final correttaQuiz = quiz['corretta'] is int ? quiz['corretta'] as int : 0;

      setState(() {
        categoria = categoriaRicevuta;
        riassunto = riassuntoRicevuto;
        domande = listaDomande;
        quizDomanda = domandaQuiz;
        quizOpzioni = opzioniQuiz;
        quizCorretta = correttaQuiz;
      });
    } catch (e) {
      setState(() {
        categoria = 'Errore';
        riassunto =
            'Non riesco a collegarmi al backend. Controlla se node server.js è acceso nella cartella backend_riassunto.';
        domande = [];
        quizDomanda = '';
        quizOpzioni = [];
        quizCorretta = 0;
      });
    } finally {
      setState(() {
        caricamento = false;
      });
    }
  }

  Future<void> copiaTesto() async {
    if (riassunto.isEmpty) return;

    await Clipboard.setData(ClipboardData(text: riassunto));

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Testo copiato'),
      ),
    );
  }

  Future<void> apriGoogle() async {
    if (titolo.isEmpty) return;

    final url = Uri.parse(
      'https://www.google.com/search?q=${Uri.encodeComponent(titolo)}',
    );

    await launchUrl(url, mode: LaunchMode.externalApplication);
  }

  Future<void> apriYouTube() async {
    if (titolo.isEmpty) return;

    final url = Uri.parse(
      'https://www.youtube.com/results?search_query=${Uri.encodeComponent(titolo)}',
    );

    await launchUrl(url, mode: LaunchMode.externalApplication);
  }

  void controllaQuiz() {
    if (rispostaSelezionata == -1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Seleziona una risposta'),
        ),
      );
      return;
    }

    final corretto = rispostaSelezionata == quizCorretta;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(corretto ? 'Giusto!' : 'Sbagliato!'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool haRisultato = titolo.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riassunto Facile AI'),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: apriPreferiti,
            icon: const Icon(Icons.star),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _controller,
              decoration: InputDecoration(
                labelText: 'Scrivi argomento',
                hintText: 'Esempio: Napoleone',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onSubmitted: (_) => cercaArgomento(),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: caricamento ? null : cercaArgomento,
                child: Text(caricamento ? 'Caricamento...' : 'Cerca'),
              ),
            ),
            const SizedBox(height: 20),
            if (haRisultato) ...[
              Text(
                'Titolo: $titolo',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Categoria: $categoria',
                style: const TextStyle(fontSize: 18),
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  riassunto,
                  style: const TextStyle(fontSize: 16),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  ElevatedButton(
                    onPressed: copiaTesto,
                    child: const Text('Copia'),
                  ),
                  ElevatedButton(
                    onPressed: apriGoogle,
                    child: const Text('Google'),
                  ),
                  ElevatedButton(
                    onPressed: apriYouTube,
                    child: const Text('YouTube'),
                  ),
                  ElevatedButton(
                    onPressed: aggiungiPreferito,
                    child: const Text('⭐ Salva'),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              if (domande.isNotEmpty) ...[
                const Text(
                  'Domande e risposte',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                ...domande.map(
                  (d) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          d['domanda'] ?? '',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(d['risposta'] ?? ''),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              if (quizDomanda.isNotEmpty) ...[
                const Text(
                  'Quiz',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                Text(quizDomanda),
                const SizedBox(height: 8),
                ...List.generate(quizOpzioni.length, (i) {
                  return RadioListTile<int>(
                    value: i,
                    groupValue: rispostaSelezionata,
                    title: Text(quizOpzioni[i]),
                    onChanged: (val) {
                      setState(() {
                        rispostaSelezionata = val ?? -1;
                      });
                    },
                  );
                }),
                ElevatedButton(
                  onPressed: controllaQuiz,
                  child: const Text('Controlla'),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}