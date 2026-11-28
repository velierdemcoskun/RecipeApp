// WebApplication.CreateBuilder: uygulamanın ayarlarını ve servislerini hazırlayan "inşaatçı".
// args: komut satırından gelen parametreler (örn. --urls).
var builder = WebApplication.CreateBuilder(args);

// Build: hazırlanan ayarlardan çalışmaya hazır uygulamayı üretir.
var app = builder.Build();

// MapGet: GET isteklerini karşılayan bir adres tanımlar.
// "/" kök adres. Sunucunun ayakta olup olmadığını kontrol etmek için kullanışlı.
app.MapGet("/", () => "RecipeApi çalışıyor");

// MapPost: POST isteklerini karşılar. Veri gönderen istekler (link gibi) genelde POST olur.
// Parametredeki RecipeRequest, gelen JSON'u otomatik olarak bu tipe çevirir.
app.MapPost("/recipe", (RecipeRequest request) =>
{
    // Doğrulama: link boşsa ya da sadece boşluktan oluşuyorsa hata dön.
    // Results.BadRequest: HTTP 400 (istemci hatası) cevabı verir.
    if (string.IsNullOrWhiteSpace(request.Url))
        return Results.BadRequest(new { error = "url boş olamaz" });

    // Şimdilik sabit (sahte) bir tarif oluşturuyoruz.
    // İleride burası gerçek analiz sonucuyla (caption/transkript + LLM) dolacak.
    var recipe = new Recipe(
        Title: "Menemen (örnek tarif)",
        Servings: 2,
        Ingredients:
        [
            new Ingredient("Yumurta", "3 adet"),
            new Ingredient("Domates", "2 adet"),
            new Ingredient("Sivri biber", "2 adet"),
            new Ingredient("Tereyağı", "1 yemek kaşığı"),
            new Ingredient("Tuz", "1 çay kaşığı"),
        ],
        Steps:
        [
            "Biberleri küçük küçük doğrayıp tereyağında soteleyin.",
            "Rendelenmiş domatesleri ekleyip suyunu çekene kadar pişirin.",
            "Yumurtaları kırıp tuzla birlikte hafifçe karıştırın.",
            "Yumurtalar kıvamını alınca ocaktan alıp sıcak servis edin.",
        ],
        SourceUrl: request.Url // Kullanıcının gönderdiği linki geri döndürüyoruz.
    );

    // Results.Ok: HTTP 200 (başarılı) ile tarifi JSON olarak döner.
    return Results.Ok(recipe);
});

// Uygulamayı başlatır ve istekleri dinlemeye başlar.
app.Run();

// --- Veri modelleri ---
// record: sadece veri taşımak için kullanılan kısa sınıf tanımı.
// Alan adları JSON'a otomatik olarak camelCase çevrilir (Title -> title).

// Flutter'dan gelen istek: sadece link içerir.
record RecipeRequest(string Url);

// Tek bir malzeme: ad ve miktar.
record Ingredient(string Name, string Amount);

// Backend'in döndüreceği tarif.
record Recipe(
    string Title,
    int Servings,
    List<Ingredient> Ingredients,
    List<string> Steps,
    string SourceUrl);