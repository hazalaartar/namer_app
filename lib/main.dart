import 'package:cloud_firestore/cloud_firestore.dart'; // Veritabanı paketi
import 'package:firebase_core/firebase_core.dart';
import 'package:english_words/english_words.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(); // Firebase'i başlat
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => MyAppState(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Namer App',
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepOrange),
        ),
        home: MyHomePage(),
      ),
    );
  }
}

class MyAppState extends ChangeNotifier {
  var current = WordPair.random();

  // YENİ: Veritabanı bağlantı noktamız ('favorites' adında klasör açar)
  final CollectionReference favoritesCollection = FirebaseFirestore.instance
      .collection('favorites');

  void getNext() {
    current = WordPair.random();
    notifyListeners();
  }

  // YENİ: Favoriye ekleme/çıkarma (İnternet üzerinden)
  Future<void> toggleFavorite(WordPair pair) async {
    String docId = pair.asLowerCase; // Kelimeyi ID olarak kullan

    // Önce veritabanına sor: Bu kelime var mı?
    var doc = await favoritesCollection.doc(docId).get();

    if (doc.exists) {
      // Varsa sil
      await favoritesCollection.doc(docId).delete();
    } else {
      // Yoksa ekle
      await favoritesCollection.doc(docId).set({
        'word': pair.asLowerCase,
        'date': FieldValue.serverTimestamp(), // Eklendiği zamanı da kaydet
      });
    }
    notifyListeners();
  }
}

class MyHomePage extends StatefulWidget {
  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  var selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    Widget page;
    switch (selectedIndex) {
      case 0:
        page = GeneratorPage();
        break;
      case 1:
        page = FavoritesPage();
        break;
      default:
        throw UnimplementedError('Böyle bir sayfa yok: $selectedIndex');
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        return Scaffold(
          body: Row(
            children: [
              SafeArea(
                child: NavigationRail(
                  extended: constraints.maxWidth >= 600,
                  destinations: [
                    NavigationRailDestination(
                      icon: Icon(Icons.home),
                      label: Text('Ana Sayfa'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.favorite),
                      label: Text('Favoriler'),
                    ),
                  ],
                  selectedIndex: selectedIndex,
                  onDestinationSelected: (value) {
                    setState(() {
                      selectedIndex = value;
                    });
                  },
                ),
              ),
              Expanded(
                child: Container(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  child: page,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class GeneratorPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    var appState = context.watch<MyAppState>();
    var pair = appState.current;

    // YENİ: Veritabanını dinle (Anlık kalp kontrolü)
    return StreamBuilder<DocumentSnapshot>(
      stream: appState.favoritesCollection.doc(pair.asLowerCase).snapshots(),
      builder: (context, snapshot) {
        IconData icon;
        // Eğer veri geldiyse ve veritabanında bu kelime varsa kalbi doldur
        if (snapshot.hasData && snapshot.data!.exists) {
          icon = Icons.favorite;
        } else {
          icon = Icons.favorite_border;
        }

        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              BigCard(pair: pair),
              SizedBox(height: 10),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ElevatedButton.icon(
                    onPressed: () {
                      appState.toggleFavorite(pair);
                    },
                    icon: Icon(icon),
                    label: Text('Beğen'),
                  ),
                  SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: () {
                      appState.getNext();
                    },
                    child: Text('Sıradaki'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

// YENİ: Favoriler Sayfası (Listeyi internetten çeker)
class FavoritesPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    var appState = context.watch<MyAppState>();

    return StreamBuilder<QuerySnapshot>(
      stream: appState.favoritesCollection.snapshots(),
      builder: (context, snapshot) {
        // Yükleniyorsa dönen yuvarlak göster
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(child: CircularProgressIndicator());
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(child: Text('Henüz hiç favori yok.'));
        }

        var docs = snapshot.data!.docs;

        return ListView(
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text('Veritabanında ${docs.length} kelime var:'),
            ),
            for (var doc in docs)
              ListTile(
                leading: Icon(Icons.favorite),
                title: Text(doc['word'].toString()),
                trailing: IconButton(
                  icon: Icon(Icons.delete),
                  onPressed: () {
                    appState.favoritesCollection.doc(doc.id).delete();
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}

class BigCard extends StatelessWidget {
  const BigCard({super.key, required this.pair});

  final WordPair pair;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.displayMedium!.copyWith(
      color: theme.colorScheme.onPrimary,
    );

    return Card(
      color: theme.colorScheme.primary,
      elevation: 10,
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Text(
          pair.asLowerCase,
          style: style,
          semanticsLabel: "${pair.first} ${pair.second}",
        ),
      ),
    );
  }
}
