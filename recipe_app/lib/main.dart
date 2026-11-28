import 'dart:async';
// jsonEncode / jsonDecode / utf8 için: JSON ile metin dönüşümleri
import 'dart:convert';

import 'package:flutter/material.dart';
// HTTP istekleri atmak için. "as http" ile http.post gibi kullanıyoruz.
import 'package:http/http.dart' as http;
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

// API'nin adresi.
// Emülatör: 10.0.2.2 (bilgisayarın localhost'unu gösteren özel adres)
// Gerçek telefon + adb reverse: http://localhost:5000
// const: değeri derleme zamanında belli, sonradan değişmez.
const String apiBaseUrl = 'http://10.0.2.2:5000';

// ---------- VERİ MODELLERİ ----------
// Backend'den gelen JSON'u Dart nesnelerine çeviriyoruz.
// Böylece kodda map['title'] yerine recipe.title yazarız ve yazım hataları derlemede yakalanır.

class Ingredient {
  final String name; // Malzeme adı
  final String amount; // Miktar ("3 adet" gibi)

  const Ingredient({required this.name, required this.amount});

  // factory constructor: bir JSON map'inden Ingredient üretir.
  factory Ingredient.fromJson(Map<String, dynamic> json) {
    return Ingredient(
      name: json['name'] as String, // "as String": bu değerin String olduğunu belirtiyoruz
      amount: json['amount'] as String,
    );
  }
}

class Recipe {
  final String title;
  final int servings;
  final List<Ingredient> ingredients;
  final List<String> steps;
  final String sourceUrl;

  const Recipe({
    required this.title,
    required this.servings,
    required this.ingredients,
    required this.steps,
    required this.sourceUrl,
  });

  factory Recipe.fromJson(Map<String, dynamic> json) {
    return Recipe(
      title: json['title'] as String,
      servings: json['servings'] as int,
      // JSON'daki listeyi önce List olarak al, her elemanı Ingredient'a çevir
      // (.map), sonra tekrar listeye dök (.toList).
      ingredients: (json['ingredients'] as List)
          .map((e) => Ingredient.fromJson(e as Map<String, dynamic>))
          .toList(),
      steps: (json['steps'] as List).map((e) => e as String).toList(),
      sourceUrl: json['sourceUrl'] as String,
    );
  }
}

// ---------- API ÇAĞRISI ----------
// Linki backend'e gönderir, tarifi döndürür.
// Future<Recipe>: sonuç hemen değil, ağdan cevap gelince hazır olacak demek.
// async/await: cevap beklenirken uygulama donmaz.
Future<Recipe> fetchRecipe(String url) async {
  final response = await http.post(
    Uri.parse('$apiBaseUrl/recipe'), // '$değişken': metnin içine değişken yerleştirir
    headers: {'Content-Type': 'application/json'}, // "JSON gönderiyorum" bilgisi
    body: jsonEncode({'url': url}), // {"url": "..."} biçiminde JSON'a çevirir
  );

  // 200 başarılı demek. Başka bir kod geldiyse hata fırlat.
  if (response.statusCode != 200) {
    throw Exception('Sunucu hatası: ${response.statusCode}');
  }

  // bodyBytes + utf8.decode: Türkçe karakterlerin (ş, ı, ğ) bozulmaması için.
  final data = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  return Recipe.fromJson(data);
}

// ---------- UYGULAMA ----------
void main() => runApp(const RecipeApp());

class RecipeApp extends StatelessWidget {
  const RecipeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Recipe App',
      theme: ThemeData(colorSchemeSeed: Colors.deepOrange, useMaterial3: true),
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
  StreamSubscription<List<SharedMediaFile>>? _sub;

  // Ekranın 4 olası durumunu bu değişkenler belirliyor:
  Recipe? _recipe; // Gelen tarif (varsa)
  bool _loading = false; // İstek sürerken true
  String? _error; // Hata mesajı (varsa)

  @override
  void initState() {
    super.initState();
    // Uygulama açıkken gelen paylaşımlar
    _sub = ReceiveSharingIntent.instance.getMediaStream().listen(_handleShared);
    // Uygulama kapalıyken paylaşımla açıldıysa gelen ilk veri
    ReceiveSharingIntent.instance.getInitialMedia().then((files) {
      _handleShared(files);
      ReceiveSharingIntent.instance.reset();
    });
  }

  // Paylaşım gelince linki alıp tarif yüklemeyi başlatır.
  void _handleShared(List<SharedMediaFile> files) {
    if (files.isEmpty) return;
    _loadRecipe(files.first.path);
  }

  // Backend'den tarifi ister ve ekran durumunu günceller.
  Future<void> _loadRecipe(String url) async {
    // 1) Yükleniyor durumuna geç, eski hatayı ve tarifi temizle.
    setState(() {
      _loading = true;
      _error = null;
      _recipe = null;
    });

    // try/catch: istek başarısız olursa (sunucu kapalı, ağ yok) uygulama çökmesin.
    try {
      final recipe = await fetchRecipe(url);
      // mounted: ekran hâlâ açık mı? İstek sürerken kapanmışsa setState çağırmayalım.
      if (!mounted) return;
      setState(() => _recipe = recipe);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Tarif alınamadı: $e');
    } finally {
      // finally: başarılı da olsa hatalı da olsa en sonda çalışır.
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _sub?.cancel(); // Dinlemeyi bırak (hafıza sızıntısını önler)
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recipe App')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: _buildBody(),
      ),
      // Paylaşım yapmadan test edebilmek için: sahte bir link gönderir.
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _loadRecipe('https://www.tiktok.com/@test/video/123'),
        label: const Text('Örnek link ile dene'),
        icon: const Icon(Icons.play_arrow),
      ),
    );
  }

  // Duruma göre ekranda ne gösterileceğini seçer.
  // Sırayla kontrol: yükleniyor mu, hata var mı, tarif var mı, hiçbiri mi?
  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(child: Text(_error!)); // "!": null olmadığından eminiz
    }
    if (_recipe != null) {
      return RecipeCard(recipe: _recipe!);
    }
    return const Center(
      child: Text('Bir tarif videosunu bu uygulamaya paylaş.'),
    );
  }
}

// ---------- TARİF KARTI ----------
// Tarifi gösteren ayrı bir widget. Ekranı parçalara bölmek kodu okunaklı tutar.
class RecipeCard extends StatelessWidget {
  final Recipe recipe;
  const RecipeCard({super.key, required this.recipe});

  @override
  Widget build(BuildContext context) {
    // ListView: içerik ekrana sığmazsa kaydırılabilir olur.
    return ListView(
      children: [
        Text(recipe.title, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4), // SizedBox: sabit boşluk bırakır
        Text('${recipe.servings} kişilik'),
        const SizedBox(height: 16),

        Text('Malzemeler', style: Theme.of(context).textTheme.titleMedium),
        // "..." (spread): bir listenin elemanlarını bu listenin içine açar.
        // Her malzeme için bir satır üretiyoruz.
        ...recipe.ingredients.map(
          (i) => ListTile(
            dense: true, // Satırı biraz sıkıştırır
            title: Text(i.name),
            trailing: Text(i.amount), // Sağ tarafa miktar
          ),
        ),
        const SizedBox(height: 16),

        Text('Yapılışı', style: Theme.of(context).textTheme.titleMedium),
        // asMap().entries: hem sıra numarasını hem adımı alabilmek için.
        ...recipe.steps.asMap().entries.map(
          (e) => ListTile(
            leading: CircleAvatar(child: Text('${e.key + 1}')), // 0'dan başladığı için +1
            title: Text(e.value),
          ),
        ),
      ],
    );
  }
}