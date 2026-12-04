import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

const apiBase = 'http://localhost:3000/api';

class ZiykaCustomerApp extends StatelessWidget {
  const ZiykaCustomerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'My Canteen Food',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFFF5A00)),
        scaffoldBackgroundColor: const Color(0xFFF8F7F4),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF211F1B),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFFEDEAE4)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 15,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFEDEAE4)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFEDEAE4)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFFF5A00), width: 1.5),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFFF5A00),
            foregroundColor: Colors.white,
            minimumSize: const Size(48, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ),
      home: const CustomerShell(),
    );
  }
}

class CartItem {
  final String id;
  final String name;
  final String restaurantId;
  final String restaurantName;
  final num price;
  int quantity;
  String get cartKey => '$restaurantId::$id';

  CartItem({
    required this.id,
    required this.name,
    required this.restaurantId,
    required this.restaurantName,
    required this.price,
    this.quantity = 1,
  });
}

class CustomerState {
  static String? token;
  static Map<String, dynamic>? user;
  static final Map<String, CartItem> cart = {};
  static final Set<String> favorites = {};
  static final ValueNotifier<int> cartRevision = ValueNotifier<int>(0);
  static double? deliveryLatitude;
  static double? deliveryLongitude;

  static bool get hasDeliveryLocation =>
      deliveryLatitude != null && deliveryLongitude != null;

  static num get subtotal {
    return cart.values.fold(0, (sum, item) => sum + item.price * item.quantity);
  }

  static void changed() => cartRevision.value++;

  static void add(CartItem item) {
    final key = item.cartKey;
    if (cart.containsKey(key)) {
      cart[key]!.quantity++;
    } else {
      cart[key] = item;
    }
    changed();
  }

  static void decrease(String key) {
    final item = cart[key];
    if (item == null) return;
    item.quantity--;
    if (item.quantity <= 0) cart.remove(key);
    changed();
  }

  static void clear() {
    cart.clear();
    changed();
  }
}

Future<dynamic> apiGet(String path, {bool auth = false}) async {
  final response = await http.get(
    Uri.parse('$apiBase$path'),
    headers: {
      if (auth && CustomerState.token != null)
        'Authorization': 'Bearer ${CustomerState.token}',
    },
  );
  final data = jsonDecode(response.body);
  if (response.statusCode >= 400) {
    throw Exception(data['message'] ?? 'Request failed');
  }
  return data;
}

Future<dynamic> apiPost(
  String path,
  Map<String, dynamic> body, {
  bool auth = false,
}) async {
  final response = await http.post(
    Uri.parse('$apiBase$path'),
    headers: {
      'Content-Type': 'application/json',
      if (auth && CustomerState.token != null)
        'Authorization': 'Bearer ${CustomerState.token}',
    },
    body: jsonEncode(body),
  );
  final data = jsonDecode(response.body);
  if (response.statusCode >= 400) {
    throw Exception(data['message'] ?? 'Request failed');
  }
  return data;
}

Future<Position> getCurrentDeviceLocation() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw Exception('Turn on location services and try again.');
  }
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.denied) {
    throw Exception(
      'Location permission was denied. You can enter coordinates manually.',
    );
  }
  if (permission == LocationPermission.deniedForever) {
    throw Exception(
      'Allow location access in your phone settings, or enter coordinates manually.',
    );
  }
  return Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.high,
      timeLimit: Duration(seconds: 15),
    ),
  );
}

class CustomerShell extends StatefulWidget {
  const CustomerShell({super.key});

  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  int tab = 0;
  bool locating = false;

  Future<void> useCurrentLocation() async {
    setState(() => locating = true);
    try {
      final position = await getCurrentDeviceLocation();
      CustomerState.deliveryLatitude = position.latitude;
      CustomerState.deliveryLongitude = position.longitude;
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Delivery location updated')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final pages = const [HomePage(), SearchPage(), OrdersPage(), ProfilePage()];

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        backgroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 18,
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFFFF5A00),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(
                Icons.restaurant,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'mycanteen',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                  Text(
                    CustomerState.hasDeliveryLocation
                        ? '${CustomerState.deliveryLatitude!.toStringAsFixed(4)}, ${CustomerState.deliveryLongitude!.toStringAsFixed(4)}'
                        : 'Set your delivery location',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF77736D),
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            IconButton.filledTonal(
              tooltip: 'Use current location',
              onPressed: locating ? null : useCurrentLocation,
              icon: locating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location_rounded),
            ),
          ],
        ),
      ),
      body: ValueListenableBuilder<int>(
        valueListenable: CustomerState.cartRevision,
        builder: (_, _, _) {
          final desktopCart = wide && tab != 2 && tab != 3;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: pages[tab]),
              if (desktopCart)
                Container(
                  width: 330,
                  margin: const EdgeInsets.only(top: 16, right: 16, bottom: 16),
                  child: const DesktopCartPanel(),
                ),
            ],
          );
        },
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: tab,
              onDestinationSelected: (value) {
                setState(() => tab = value);
              },
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: 'Home',
                ),
                NavigationDestination(
                  icon: Icon(Icons.search),
                  label: 'Search',
                ),
                NavigationDestination(
                  icon: Icon(Icons.receipt_long_outlined),
                  selectedIcon: Icon(Icons.receipt_long),
                  label: 'Orders',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline),
                  selectedIcon: Icon(Icons.person),
                  label: 'Profile',
                ),
              ],
            ),
      floatingActionButton: CustomerState.cart.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CartPage()),
                ).then((_) => setState(() {}));
              },
              backgroundColor: const Color(0xFF1BA672),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.shopping_bag_outlined),
              label: Text(
                '${CustomerState.cart.values.fold<int>(0, (sum, item) => sum + item.quantity)} items • ₹${CustomerState.subtotal.toStringAsFixed(0)}',
              ),
            ),
    );
  }
}

String menuPhotoFor(String name, String category, {String fallback = ''}) {
  final query = '$category $name'.toLowerCase();
  if (RegExp(r'\b(biryani|pulao|rice)\b').hasMatch(query)) {
    return 'https://images.unsplash.com/photo-1563379926898-05f4575a45d8?auto=format&fit=crop&w=560&q=80';
  }
  if (RegExp(r'\b(pizza|pasta|noodle|maggi)\b').hasMatch(query)) {
    return 'https://images.unsplash.com/photo-1579751626657-72bc17010498?auto=format&fit=crop&w=560&q=80';
  }
  if (RegExp(
    r'\b(burger|sandwich|wrap|roll|fries|snack|starter)\b',
  ).hasMatch(query)) {
    return 'https://images.unsplash.com/photo-1568901346375-23c9450c58cd?auto=format&fit=crop&w=560&q=80';
  }
  if (RegExp(
    r'\b(salad|bowl|healthy|paneer|vegetable|veggie)\b',
  ).hasMatch(query)) {
    return 'https://images.unsplash.com/photo-1547592180-85f173990554?auto=format&fit=crop&w=560&q=80';
  }
  return fallback;
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<Map<String, dynamic>> restaurants = [];
  bool loading = true;
  String error = '';
  String query = '';
  String cuisineFilter = 'All';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (mounted)
      setState(() {
        loading = true;
        error = '';
      });
    try {
      final data = await apiGet('/restaurants') as List<dynamic>;
      restaurants = data
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  List<Map<String, dynamic>> get visibleRestaurants {
    final normalizedQuery = query.trim().toLowerCase();
    return restaurants.where((restaurant) {
      final id = '${restaurant['id'] ?? restaurant['_id'] ?? ''}';
      final cuisines = (restaurant['cuisine'] as List? ?? [])
          .join(' ')
          .toLowerCase();
      final menuNames = (restaurant['menu'] as List? ?? [])
          .map((item) => '${item['name'] ?? ''} ${item['category'] ?? ''}')
          .join(' ')
          .toLowerCase();
      final matchesQuery =
          normalizedQuery.isEmpty ||
          '${restaurant['name'] ?? ''} $cuisines $menuNames'
              .toLowerCase()
              .contains(normalizedQuery);
      final matchesCuisine = cuisineFilter == 'All'
          ? true
          : cuisineFilter == 'Favourites'
          ? CustomerState.favorites.contains(id)
          : cuisines.contains(cuisineFilter.toLowerCase());
      return restaurant['isOpen'] != false && matchesQuery && matchesCuisine;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 900;
    final columns = width >= 1100
        ? 3
        : width >= 660
        ? 2
        : 1;
    final categories = const [
      ('All', Icons.grid_view_rounded),
      ('Biryani', Icons.rice_bowl_rounded),
      ('Pizza', Icons.local_pizza_rounded),
      ('Burger', Icons.lunch_dining_rounded),
      ('Healthy', Icons.eco_rounded),
      ('Favourites', Icons.favorite_rounded),
    ];

    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: EdgeInsets.fromLTRB(wide ? 42 : 18, 12, wide ? 42 : 18, 110),
        children: [
          Container(
            height: width < 380 ? 176 : 190,
            padding: EdgeInsets.all(wide ? 28 : 20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFEB4F1F), Color(0xFFFF8B36)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x22EB4F1F),
                  blurRadius: 22,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .18),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'GOOD FOOD, GOOD MOOD',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Your next favourite meal is just a tap away.',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: width < 380 ? 21 : 24,
                          height: 1.15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Fresh picks from the best kitchens near you.',
                        maxLines: 2,
                        style: TextStyle(color: Colors.white, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.delivery_dining_rounded,
                  color: Colors.white.withValues(alpha: .95),
                  size: width < 380 ? 50 : 64,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            onChanged: (value) => setState(() => query = value),
            decoration: InputDecoration(
              hintText: 'Search restaurants, dishes...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: query.isEmpty
                  ? const Icon(Icons.tune_rounded)
                  : IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() => query = ''),
                    ),
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'What are you craving?',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 42,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, index) {
                final (name, icon) = categories[index];
                final selected = cuisineFilter == name;
                return ChoiceChip(
                  selected: selected,
                  onSelected: (_) => setState(() => cuisineFilter = name),
                  avatar: Icon(
                    icon,
                    size: 16,
                    color: selected ? Colors.white : const Color(0xFF77736D),
                  ),
                  label: Text(name),
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : const Color(0xFF514D47),
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                  selectedColor: const Color(0xFF27231F),
                  backgroundColor: Colors.white,
                  side: BorderSide(
                    color: selected
                        ? const Color(0xFF27231F)
                        : const Color(0xFFEDEAE4),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  showCheckmark: false,
                );
              },
            ),
          ),
          const SizedBox(height: 24),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'HANDPICKED FOR YOU',
                      style: TextStyle(
                        color: Color(0xFFEF5A2A),
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Popular restaurants',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              if (!loading)
                Text(
                  '${visibleRestaurants.length} places',
                  style: const TextStyle(
                    color: Color(0xFF89847C),
                    fontSize: 11,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 13),
          if (loading)
            const Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (error.isNotEmpty)
            _HomeMessage(
              icon: Icons.wifi_off_rounded,
              title: 'Could not load restaurants',
              detail: error,
              action: load,
            )
          else if (visibleRestaurants.isEmpty)
            _HomeMessage(
              icon: Icons.search_off_rounded,
              title: 'No restaurants found',
              detail: cuisineFilter == 'Favourites'
                  ? 'Save a restaurant with the heart icon to see it here.'
                  : 'Try another search or category.',
            )
          else
            LayoutBuilder(
              builder: (context, constraints) => GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: visibleRestaurants.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: constraints.maxWidth >= 1000
                      ? 3
                      : constraints.maxWidth >= 660
                      ? 2
                      : 1,
                  mainAxisExtent: constraints.maxWidth >= 660 ? 310 : 296,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                ),
                itemBuilder: (_, index) => RestaurantCard(
                  visibleRestaurants[index],
                  onFavoriteChanged: () => setState(() {}),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HomeMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback? action;

  const _HomeMessage({
    required this.icon,
    required this.title,
    required this.detail,
    this.action,
  });

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(vertical: 22),
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFEDEAE4)),
    ),
    child: Column(
      children: [
        Icon(icon, color: const Color(0xFFE95A2A), size: 34),
        const SizedBox(height: 10),
        Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
        const SizedBox(height: 5),
        Text(
          detail,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFF89847C), fontSize: 11),
        ),
        if (action != null) ...[
          const SizedBox(height: 12),
          OutlinedButton(onPressed: action, child: const Text('Try again')),
        ],
      ],
    ),
  );
}

class RestaurantCard extends StatefulWidget {
  final Map<String, dynamic> restaurant;
  final VoidCallback? onFavoriteChanged;

  const RestaurantCard(this.restaurant, {super.key, this.onFavoriteChanged});

  @override
  State<RestaurantCard> createState() => _RestaurantCardState();
}

class _RestaurantCardState extends State<RestaurantCard> {
  String get id =>
      '${widget.restaurant['id'] ?? widget.restaurant['_id'] ?? ''}';

  @override
  Widget build(BuildContext context) {
    final restaurant = widget.restaurant;
    final image = '${restaurant['image'] ?? ''}';
    final cuisines = (restaurant['cuisine'] as List? ?? []).join(' · ');
    final menuCount = (restaurant['menu'] as List? ?? [])
        .where((item) => item['available'] != false)
        .length;
    final isFavorite = CustomerState.favorites.contains(id);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => RestaurantPage(restaurant)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 178,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    image,
                    fit: BoxFit.cover,
                    cacheWidth: 480,
                    cacheHeight: 356,
                    errorBuilder: (_, _, _) => Container(
                      color: const Color(0xFFFFEFE5),
                      child: const Icon(
                        Icons.restaurant_rounded,
                        size: 58,
                        color: Color(0xFFE85A2A),
                      ),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x33000000), Colors.transparent],
                        stops: [0, .55],
                      ),
                    ),
                  ),
                  if ('${restaurant['offer'] ?? ''}'.isNotEmpty)
                    Positioned(
                      left: 12,
                      bottom: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE84E20),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${restaurant['offer']}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Material(
                      color: Colors.white,
                      shape: const CircleBorder(),
                      child: IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: isFavorite
                            ? 'Remove favourite'
                            : 'Save favourite',
                        onPressed: () {
                          setState(() {
                            if (isFavorite) {
                              CustomerState.favorites.remove(id);
                            } else {
                              CustomerState.favorites.add(id);
                            }
                          });
                          widget.onFavoriteChanged?.call();
                        },
                        icon: Icon(
                          isFavorite
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: const Color(0xFFE95A2A),
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 11, 14, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${restaurant['name'] ?? 'Restaurant'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAF6ED),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '★ ${restaurant['rating'] ?? '4.5'}',
                            style: const TextStyle(
                              color: Color(0xFF267142),
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      cuisines,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF77736D),
                        fontSize: 11,
                      ),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        const Icon(
                          Icons.schedule_rounded,
                          size: 14,
                          color: Color(0xFF77736D),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${restaurant['deliveryTime'] ?? '25-30 min'}',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 9),
                        const Icon(
                          Icons.restaurant_menu_rounded,
                          size: 14,
                          color: Color(0xFF77736D),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '$menuCount dishes',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Color(0xFF77736D),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '₹${restaurant['costForTwo'] ?? 0} for two',
                          style: const TextStyle(
                            fontSize: 9,
                            color: Color(0xFF77736D),
                          ),
                        ),
                      ],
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

class RestaurantPage extends StatefulWidget {
  final Map<String, dynamic> restaurant;

  const RestaurantPage(this.restaurant, {super.key});

  @override
  State<RestaurantPage> createState() => _RestaurantPageState();
}

class _RestaurantPageState extends State<RestaurantPage> {
  String selectedCategory = 'All';

  @override
  Widget build(BuildContext context) {
    final restaurant = widget.restaurant;
    final menu = (restaurant['menu'] as List? ?? [])
        .where((item) => item['available'] != false)
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final item in menu) {
      final category = '${item['category'] ?? ''}'.trim().isEmpty
          ? 'Menu'
          : '${item['category']}'.trim();
      grouped.putIfAbsent(category, () => []).add(item);
    }
    final categories = grouped.keys.toList();
    final visibleItems = selectedCategory == 'All'
        ? menu
        : grouped[selectedCategory] ?? [];
    final customImages = restaurant['categoryImages'] is Map
        ? Map<String, dynamic>.from(restaurant['categoryImages'] as Map)
        : <String, dynamic>{};
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = width < 400 ? 14.0 : 20.0;
    final menuHeader = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: SizedBox(
            height: 176,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.network(
                  '${restaurant['image'] ?? ''}',
                  fit: BoxFit.cover,
                  cacheWidth: 720,
                  cacheHeight: 528,
                  errorBuilder: (_, __, ___) => Container(
                    color: const Color(0xFFFFEFE5),
                    child: const Icon(
                      Icons.restaurant,
                      color: Color(0xFFE95A2A),
                      size: 54,
                    ),
                  ),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [Color(0xC9000000), Colors.transparent],
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 15,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${restaurant['name'] ?? 'Restaurant'}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${(restaurant['cuisine'] as List? ?? []).join(' · ')}  •  ★ ${restaurant['rating'] ?? '4.5'}  •  ${restaurant['deliveryTime'] ?? '25-30 min'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'EXPLORE THE MENU',
                    style: TextStyle(
                      color: Color(0xFFE95A2A),
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Choose your favourites',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                ],
              ),
            ),
            Text(
              '${visibleItems.length} items',
              style: const TextStyle(color: Color(0xFF817C74), fontSize: 11),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 112,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _MenuCategoryTile(
                name: 'All',
                count: menu.length,
                image: '${restaurant['image'] ?? ''}',
                selected: selectedCategory == 'All',
                onTap: () => setState(() => selectedCategory = 'All'),
              ),
              for (final category in categories)
                _MenuCategoryTile(
                  name: category,
                  count: grouped[category]!.length,
                  image:
                      '${customImages[category] ?? grouped[category]!.firstWhere((item) => item['image'] != null && '${item['image']}'.isNotEmpty, orElse: () => <String, dynamic>{})['image'] ?? menuPhotoFor(category, category, fallback: '${restaurant['image'] ?? ''}')}',
                  selected: selectedCategory == category,
                  onTap: () => setState(() => selectedCategory = category),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${restaurant['name'] ?? 'Restaurant'}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          IconButton(
            tooltip: 'Order history',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const _OrderHistoryRoute()),
            ),
            icon: const Icon(Icons.receipt_long_rounded),
          ),
          IconButton(
            onPressed: () => setState(() {
              final id = '${restaurant['id'] ?? restaurant['_id'] ?? ''}';
              if (!CustomerState.favorites.add(id))
                CustomerState.favorites.remove(id);
            }),
            icon: Icon(
              CustomerState.favorites.contains(
                    '${restaurant['id'] ?? restaurant['_id'] ?? ''}',
                  )
                  ? Icons.favorite
                  : Icons.favorite_border,
              color: const Color(0xFFE95A2A),
            ),
          ),
        ],
      ),
      bottomNavigationBar: ValueListenableBuilder<int>(
        valueListenable: CustomerState.cartRevision,
        builder: (context, _, _) {
          if (CustomerState.cart.isEmpty) {
            return SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const _OrderHistoryRoute()),
                ),
                icon: const Icon(Icons.receipt_long_rounded),
                label: const Text('View order history'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
              ),
            );
          }
          final itemCount = CustomerState.cart.values.fold<int>(
            0,
            (sum, item) => sum + item.quantity,
          );
          return SafeArea(
            minimum: const EdgeInsets.fromLTRB(14, 8, 14, 12),
            child: SizedBox(
              height: 58,
              child: ElevatedButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CartPage()),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1BA672),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.shopping_bag_rounded),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'View cart • $itemCount ${itemCount == 1 ? 'item' : 'items'}',
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                    Text(
                      '₹${CustomerState.subtotal.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.arrow_forward_rounded, size: 19),
                  ],
                ),
              ),
            ),
          );
        },
      ),
      body: ListView.builder(
        padding: EdgeInsets.fromLTRB(
          horizontalPadding,
          12,
          horizontalPadding,
          110,
        ),
        itemCount: visibleItems.isEmpty ? 2 : visibleItems.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) return menuHeader;
          if (visibleItems.isEmpty) {
            return const _HomeMessage(
              icon: Icons.restaurant_menu,
              title: 'Menu coming soon',
              detail: 'This category does not have any available dishes yet.',
            );
          }
          final item = visibleItems[index - 1];
          return _DishCard(
            key: ValueKey(
              '${restaurant['id'] ?? restaurant['_id']}::${item['id']}',
            ),
            item: item,
            category: '${item['category'] ?? selectedCategory}',
            restaurant: restaurant,
          );
        },
      ),
    );
  }
}

class _MenuCategoryTile extends StatelessWidget {
  final String name;
  final int count;
  final String image;
  final bool selected;
  final VoidCallback onTap;

  const _MenuCategoryTile({
    required this.name,
    required this.count,
    required this.image,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 96,
        margin: const EdgeInsets.only(right: 9),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFEEE5) : Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: selected ? const Color(0xFFEF5A2A) : const Color(0xFFEDEAE4),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: SizedBox(
                  width: double.infinity,
                  child: Image.network(
                    image,
                    fit: BoxFit.cover,
                    cacheWidth: 240,
                    cacheHeight: 240,
                    errorBuilder: (_, __, ___) => Container(
                      color: const Color(0xFFFFF3E9),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.fastfood_rounded,
                        color: Color(0xFFE95A2A),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w900,
                color: selected
                    ? const Color(0xFFE95A2A)
                    : const Color(0xFF29251F),
              ),
            ),
            Text(
              '$count items',
              style: const TextStyle(color: Color(0xFF8A857D), fontSize: 8),
            ),
          ],
        ),
      ),
    );
  }
}

class _DishCard extends StatefulWidget {
  final Map<String, dynamic> item;
  final String category;
  final Map<String, dynamic> restaurant;

  const _DishCard({
    super.key,
    required this.item,
    required this.category,
    required this.restaurant,
  });

  @override
  State<_DishCard> createState() => _DishCardState();
}

class _DishCardState extends State<_DishCard> {
  String get itemId => '${widget.item['id'] ?? ''}';
  String get restaurantId =>
      '${widget.restaurant['id'] ?? widget.restaurant['_id'] ?? ''}';
  String get cartKey => '$restaurantId::$itemId';
  String get itemName => '${widget.item['name'] ?? 'Dish'}';

  CartItem get _cartItem => CartItem(
    id: itemId,
    name: itemName,
    price: num.tryParse('${widget.item['price'] ?? 0}') ?? 0,
    restaurantId: restaurantId,
    restaurantName: '${widget.restaurant['name'] ?? 'Restaurant'}',
  );

  void _addToCart(BuildContext context, {bool showFeedback = false}) {
    CustomerState.add(_cartItem);
    setState(() {});
    if (showFeedback) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$itemName added to your cart'),
          duration: const Duration(milliseconds: 900),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final category = widget.category;
    final quantity = CustomerState.cart[cartKey]?.quantity ?? 0;
    final image =
        '${item['image'] ?? menuPhotoFor(itemName, category, fallback: '${widget.restaurant['image'] ?? ''}')}';
    final description = '${item['description'] ?? ''}'.trim();
    final subcategory = '${item['subcategory'] ?? ''}'.trim();
    final isVeg = item['veg'] != false;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEAE7E1)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: SizedBox(
                  width: 100,
                  height: 112,
                  child: Image.network(
                    image,
                    fit: BoxFit.cover,
                    cacheWidth: 300,
                    cacheHeight: 336,
                    frameBuilder:
                        (context, child, frame, wasSynchronouslyLoaded) {
                          if (wasSynchronouslyLoaded || frame != null)
                            return child;
                          return Container(
                            color: const Color(0xFFFFF3E9),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.restaurant_menu_rounded,
                              color: Color(0xFFE95A2A),
                              size: 30,
                            ),
                          );
                        },
                    errorBuilder: (_, __, ___) => Container(
                      color: const Color(0xFFFFF3E9),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.restaurant_menu_rounded,
                        color: Color(0xFFE95A2A),
                        size: 30,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 16,
                          height: 16,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: isVeg
                                  ? const Color(0xFF24874B)
                                  : const Color(0xFFB63D31),
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Center(
                            child: Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: isVeg
                                    ? const Color(0xFF24874B)
                                    : const Color(0xFFB63D31),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            itemName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              height: 1.15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (subcategory.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF3E9),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          subcategory,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF9B4C28),
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF817C74),
                          fontSize: 10,
                          height: 1.35,
                        ),
                      ),
                    ],
                    const SizedBox(height: 9),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '₹${item['price'] ?? 0}',
                            style: const TextStyle(
                              color: Color(0xFF28231E),
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          switchInCurve: Curves.easeOutBack,
                          switchOutCurve: Curves.easeIn,
                          child: quantity == 0
                              ? SizedBox(
                                  key: const ValueKey('add'),
                                  height: 38,
                                  child: OutlinedButton.icon(
                                    onPressed: () =>
                                        _addToCart(context, showFeedback: true),
                                    icon: const Icon(
                                      Icons.add_rounded,
                                      size: 17,
                                    ),
                                    label: const Text('ADD'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFFE95A2A),
                                      side: const BorderSide(
                                        color: Color(0xFFE95A2A),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 13,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      textStyle: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                )
                              : Container(
                                  key: const ValueKey('quantity'),
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1BA672),
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color(0x261BA672),
                                        blurRadius: 8,
                                        offset: Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Remove one',
                                        onPressed: () {
                                          CustomerState.decrease(cartKey);
                                          setState(() {});
                                        },
                                        padding: EdgeInsets.zero,
                                        visualDensity: VisualDensity.compact,
                                        constraints:
                                            const BoxConstraints.tightFor(
                                              width: 34,
                                              height: 38,
                                            ),
                                        icon: const Icon(
                                          Icons.remove_rounded,
                                          color: Colors.white,
                                          size: 17,
                                        ),
                                      ),
                                      Text(
                                        'ADDED $quantity',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 0.2,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Add one more',
                                        onPressed: () => _addToCart(context),
                                        padding: EdgeInsets.zero,
                                        visualDensity: VisualDensity.compact,
                                        constraints:
                                            const BoxConstraints.tightFor(
                                              width: 34,
                                              height: 38,
                                            ),
                                        icon: const Icon(
                                          Icons.add_rounded,
                                          color: Colors.white,
                                          size: 17,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  String query = '';
  List<dynamic> results = [];
  bool loading = false;

  Future<void> search(String value) async {
    setState(() {
      query = value;
      loading = value.isNotEmpty;
    });
    if (value.isEmpty) {
      setState(() => results = []);
      return;
    }
    try {
      results =
          await apiGet(
                '/restaurants/search/dishes?q=${Uri.encodeComponent(value)}',
              )
              as List<dynamic>;
    } catch (_) {
      results = [];
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        TextField(
          onChanged: search,
          decoration: InputDecoration(
            hintText: 'Search dishes or restaurants',
            prefixIcon: const Icon(Icons.search),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 20),
        if (query.isEmpty)
          const Text('Popular: Biryani â€¢ Pizza â€¢ Burger â€¢ Healthy')
        else if (loading)
          const Center(child: CircularProgressIndicator())
        else if (results.isEmpty)
          const Center(child: Text('No dishes found'))
        else
          for (final item in results)
            Card(
              child: ListTile(
                title: Text(item['name']),
                subtitle: Text(
                  '${item['restaurantName']} â€¢ â‚¹${item['price']}',
                ),
                trailing: const Icon(Icons.chevron_right),
              ),
            ),
      ],
    );
  }
}

class CartPage extends StatefulWidget {
  const CartPage({super.key});

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  late Future<Map<String, dynamic>> checkoutConfig;

  @override
  void initState() {
    super.initState();
    checkoutConfig = _loadCheckoutConfig();
  }

  Future<Map<String, dynamic>> _loadCheckoutConfig() async =>
      Map<String, dynamic>.from(await apiGet('/checkout/config') as Map);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Canteen'),
        actions: [
          IconButton(
            tooltip: 'Order history',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const _OrderHistoryRoute()),
            ),
            icon: const Icon(Icons.receipt_long_rounded),
          ),
        ],
      ),
      body: ValueListenableBuilder<int>(
        valueListenable: CustomerState.cartRevision,
        builder: (context, _, _) {
          if (CustomerState.cart.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(18),
              children: [
                _cartHeading(0),
                const _HomeMessage(
                  icon: Icons.shopping_bag_outlined,
                  title: 'Your cart is empty',
                  detail:
                      'Add a dish from a restaurant and it will appear here.',
                ),
                OutlinedButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.restaurant_menu_rounded),
                  label: const Text('Browse restaurants'),
                ),
              ],
            );
          }
          final count = CustomerState.cart.values.fold<int>(
            0,
            (sum, item) => sum + item.quantity,
          );
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
            children: [
              _cartHeading(count),
              const SizedBox(height: 8),
              for (final item in CustomerState.cart.values)
                _CartItemRow(
                  key: ValueKey(item.cartKey),
                  item: item,
                  onRemove: () =>
                      setState(() => CustomerState.decrease(item.cartKey)),
                  onAdd: () => setState(
                    () => CustomerState.add(
                      CartItem(
                        id: item.id,
                        name: item.name,
                        restaurantId: item.restaurantId,
                        restaurantName: item.restaurantName,
                        price: item.price,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              _CartBill(
                cart: CustomerState.cart.values.toList(),
                config: checkoutConfig,
                onRetry: () =>
                    setState(() => checkoutConfig = _loadCheckoutConfig()),
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: ValueListenableBuilder<int>(
        valueListenable: CustomerState.cartRevision,
        builder: (context, _, _) {
          if (CustomerState.cart.isEmpty) return const SizedBox.shrink();
          return SafeArea(
            minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 54,
                  child: ElevatedButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const CheckoutPage()),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF5A1F),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      elevation: 3,
                    ),
                    child: Row(
                      children: [
                        const Spacer(),
                        const Text(
                          'Continue to checkout',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const Spacer(),
                        const Icon(Icons.arrow_forward_rounded, size: 19),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 9),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.check_rounded,
                      color: Color(0xFF27814A),
                      size: 14,
                    ),
                    SizedBox(width: 5),
                    Text(
                      'Safe, secure & contactless delivery',
                      style: TextStyle(color: Color(0xFF89847C), fontSize: 9),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _cartHeading(int count) => Padding(
    padding: const EdgeInsets.fromLTRB(1, 5, 1, 13),
    child: Row(
      children: [
        const Expanded(
          child: Text(
            'Your cart',
            style: TextStyle(
              color: Color(0xFF211F1B),
              fontSize: 21,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
        ),
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: Color(0xFFFFF0E8),
            shape: BoxShape.circle,
          ),
          child: Text(
            '$count',
            style: const TextStyle(
              color: Color(0xFFFF5A1F),
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ],
    ),
  );
}

class _CartItemRow extends StatelessWidget {
  final CartItem item;
  final VoidCallback onRemove;
  final VoidCallback onAdd;

  const _CartItemRow({
    super.key,
    required this.item,
    required this.onRemove,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 13),
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: Color(0xFFEDEAE4))),
    ),
    child: Row(
      children: [
        Container(
          height: 28,
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: const Color(0xFFCBE4D3)),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _CartQuantityButton(
                tooltip: 'Remove one ${item.name}',
                icon: Icons.remove_rounded,
                onPressed: onRemove,
              ),
              SizedBox(
                width: 20,
                child: Text(
                  '${item.quantity}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF28231E),
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              _CartQuantityButton(
                tooltip: 'Add one ${item.name}',
                icon: Icons.add_rounded,
                onPressed: onAdd,
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.name.toUpperCase(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF28231E),
                  fontSize: 10,
                  height: 1.35,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                item.restaurantName.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFF89847C), fontSize: 9),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '₹${(item.price * item.quantity).toStringAsFixed(0)}',
          textAlign: TextAlign.end,
          style: const TextStyle(
            color: Color(0xFF28231E),
            fontSize: 11,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    ),
  );
}

class _CartQuantityButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  const _CartQuantityButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 24,
    height: 27,
    child: IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      icon: Icon(icon, size: 14, color: const Color(0xFF24874B)),
    ),
  );
}

class _CartBill extends StatelessWidget {
  final List<CartItem> cart;
  final Future<Map<String, dynamic>> config;
  final VoidCallback onRetry;

  const _CartBill({
    required this.cart,
    required this.config,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: config,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Card(
          child: ListTile(
            leading: const Icon(Icons.error_outline, color: Color(0xFFB63D31)),
            title: const Text('Could not load delivery charges'),
            subtitle: Text(
              snapshot.error.toString().replaceFirst('Exception: ', ''),
            ),
            trailing: IconButton(
              tooltip: 'Retry',
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ),
        );
      }
      if (!snapshot.hasData) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 18),
          child: Center(child: CircularProgressIndicator()),
        );
      }

      final settings = snapshot.data!;
      final grouped = <String, List<CartItem>>{};
      for (final item in cart) {
        grouped.putIfAbsent(item.restaurantId, () => []).add(item);
      }
      num configValue(String key) => num.tryParse('${settings[key] ?? 0}') ?? 0;
      final subtotal = cart.fold<num>(
        0,
        (sum, item) => sum + item.price * item.quantity,
      );
      final tax = grouped.values.fold<num>(
        0,
        (sum, items) =>
            sum +
            (items.fold<num>(
                      0,
                      (groupSubtotal, item) =>
                          groupSubtotal + item.price * item.quantity,
                    ) *
                    configValue('taxPercent') /
                    100)
                .round(),
      );
      final platform = grouped.length * configValue('platformFee');
      final delivery = grouped.values.fold<num>(0, (sum, items) {
        final restaurantSubtotal = items.fold<num>(
          0,
          (groupSubtotal, item) => groupSubtotal + item.price * item.quantity,
        );
        return sum +
            (restaurantSubtotal >= configValue('freeDeliveryAbove')
                ? 0
                : configValue('deliveryFee'));
      });
      final total = subtotal + tax + platform + delivery;

      return Padding(
        padding: const EdgeInsets.only(top: 5),
        child: Column(
          children: [
            _CartBillLine(label: 'Food subtotal', value: '₹$subtotal'),
            _CartBillLine(label: 'Tax', value: '₹$tax'),
            _CartBillLine(label: 'Platform fees', value: '₹$platform'),
            _CartBillLine(
              label: 'Delivery',
              value: delivery == 0 ? 'FREE' : '₹$delivery',
            ),
            const Padding(
              padding: EdgeInsets.only(top: 7, bottom: 5),
              child: Divider(color: Color(0xFFDED8D0), height: 1),
            ),
            _CartBillLine(
              label: 'Total',
              value: '₹${total.toStringAsFixed(0)}',
              strong: true,
            ),
          ],
        ),
      );
    },
  );
}

class _CartBillLine extends StatelessWidget {
  final String label;
  final String value;
  final bool strong;

  const _CartBillLine({
    required this.label,
    required this.value,
    this.strong = false,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: strong ? 9 : 5),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: strong ? const Color(0xFF28231E) : const Color(0xFF77716A),
            fontSize: strong ? 16 : 11,
            fontWeight: strong ? FontWeight.w900 : FontWeight.w400,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: const Color(0xFF28231E),
            fontSize: strong ? 16 : 11,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    ),
  );
}

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});
  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final nameController = TextEditingController();
  final phoneController = TextEditingController();
  final addressController = TextEditingController();
  final cityController = TextEditingController();
  final pincodeController = TextEditingController();
  final couponController = TextEditingController();
  String couponCode = '';
  String couponMessage = '';
  String error = '';
  num discount = 0;
  bool freeDelivery = false;
  bool applyingCoupon = false;
  bool placingOrder = false;
  bool locating = false;

  @override
  void initState() {
    super.initState();
    nameController.text = '${CustomerState.user?['name'] ?? ''}';
    phoneController.text = '${CustomerState.user?['phone'] ?? ''}';
  }

  @override
  void dispose() {
    nameController.dispose();
    phoneController.dispose();
    addressController.dispose();
    cityController.dispose();
    pincodeController.dispose();
    couponController.dispose();
    super.dispose();
  }

  Map<String, List<CartItem>> get groupedCart {
    final grouped = <String, List<CartItem>>{};
    for (final item in CustomerState.cart.values) {
      grouped.putIfAbsent(item.restaurantId, () => []).add(item);
    }
    return grouped;
  }

  num _subtotal(List<CartItem> items) =>
      items.fold(0, (total, item) => total + item.price * item.quantity);

  num get deliveryFee => groupedCart.values.fold<num>(
    0,
    (total, items) =>
        total + (freeDelivery || _subtotal(items) >= 299 ? 0 : 29),
  );

  num get tax => groupedCart.values.fold<num>(
    0,
    (total, items) => total + (_subtotal(items) * 0.05).round(),
  );

  num get platformFee => groupedCart.length * 5;

  num get total =>
      CustomerState.subtotal + tax + platformFee + deliveryFee - discount;

  Future<void> useCurrentLocation() async {
    setState(() {
      locating = true;
      error = '';
    });
    try {
      final position = await getCurrentDeviceLocation();
      CustomerState.deliveryLatitude = position.latitude;
      CustomerState.deliveryLongitude = position.longitude;
    } catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  Future<void> applyCoupon() async {
    final code = couponController.text.trim().toUpperCase();
    if (code.isEmpty) return;
    setState(() {
      applyingCoupon = true;
      couponMessage = '';
      error = '';
    });
    try {
      final data = Map<String, dynamic>.from(
        await apiPost('/coupon/validate', {
              'code': code,
              'subtotal': CustomerState.subtotal,
            })
            as Map,
      );
      setState(() {
        discount = data['discount'] ?? 0;
        freeDelivery = data['freeDelivery'] == true;
        couponCode = code;
        couponMessage = '${data['title'] ?? code} applied — ₹$discount off';
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          couponCode = '';
          discount = 0;
          freeDelivery = false;
          couponMessage = e.toString().replaceFirst('Exception: ', '');
        });
      }
    } finally {
      if (mounted) setState(() => applyingCoupon = false);
    }
  }

  Future<void> placeOrder() async {
    FocusScope.of(context).unfocus();
    if (nameController.text.trim().isEmpty ||
        phoneController.text.trim().isEmpty ||
        addressController.text.trim().isEmpty ||
        cityController.text.trim().isEmpty) {
      setState(() {
        error = 'Enter your name, phone number and complete delivery address.';
      });
      return;
    }
    setState(() {
      placingOrder = true;
      error = '';
    });
    try {
      final result = Map<String, dynamic>.from(
        await apiPost('/checkout/orders', {
              'customer': {
                'name': nameController.text.trim(),
                'phone': phoneController.text.trim(),
                'email': '${CustomerState.user?['email'] ?? ''}',
              },
              'address': {
                'label': 'Delivery',
                'line1': addressController.text.trim(),
                'city': cityController.text.trim(),
                'pincode': pincodeController.text.trim(),
                if (CustomerState.hasDeliveryLocation)
                  'latitude': CustomerState.deliveryLatitude,
                if (CustomerState.hasDeliveryLocation)
                  'longitude': CustomerState.deliveryLongitude,
              },
              'restaurants': groupedCart.entries
                  .map(
                    (entry) => {
                      'restaurantId': entry.key,
                      'items': entry.value
                          .map(
                            (item) => {
                              'id': item.id,
                              'quantity': item.quantity,
                            },
                          )
                          .toList(),
                    },
                  )
                  .toList(),
              'paymentMethod': 'COD',
              if (couponCode.isNotEmpty) 'couponCode': couponCode,
            }, auth: CustomerState.token != null)
            as Map,
      );
      final orderIds = (result['orders'] as List? ?? [])
          .map((order) => '${order['id']}')
          .toList();
      CustomerState.clear();
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => OrderPlacedPage(orderIds: orderIds),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => placingOrder = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (CustomerState.cart.isEmpty) {
      return const Scaffold(body: Center(child: Text('Your cart is empty')));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Secure checkout')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  TextField(
                    controller: nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Your name',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Mobile number',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: addressController,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'House / street / area',
                      prefixIcon: Icon(Icons.home_outlined),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: cityController,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(labelText: 'City'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: pincodeController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'PIN code',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        color: Color(0xFFE95A2A),
                        size: 18,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          CustomerState.hasDeliveryLocation
                              ? '${CustomerState.deliveryLatitude!.toStringAsFixed(5)}, ${CustomerState.deliveryLongitude!.toStringAsFixed(5)}'
                              : 'Location helps verify delivery coverage',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Color(0xFF77736D),
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: locating ? null : useCurrentLocation,
                        icon: locating
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.my_location, size: 16),
                        label: Text(locating ? 'Finding' : 'Locate'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Apply coupon',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: couponController,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(
                            hintText: 'Enter coupon code',
                            prefixIcon: Icon(Icons.sell_outlined),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton(
                        onPressed: applyingCoupon ? null : applyCoupon,
                        child: applyingCoupon
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Apply'),
                      ),
                    ],
                  ),
                  if (couponMessage.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          couponMessage,
                          style: TextStyle(
                            color: couponCode.isEmpty
                                ? const Color(0xFFB63D31)
                                : const Color(0xFF267142),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const Card(
            child: ListTile(
              leading: Icon(Icons.payments_outlined, color: Color(0xFF267142)),
              title: Text(
                'Cash on delivery',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text('Pay when your order arrives.'),
              trailing: Icon(Icons.check_circle, color: Color(0xFF27814A)),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  for (final entry in groupedCart.entries) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        entry.value.first.restaurantName,
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                    for (final item in entry.value)
                      ListTile(
                        dense: true,
                        title: Text(item.name),
                        subtitle: Text('${item.quantity} × ₹${item.price}'),
                        trailing: Text(
                          '₹${(item.price * item.quantity).toStringAsFixed(0)}',
                        ),
                      ),
                  ],
                  const Divider(),
                  _CheckoutBillLine(
                    label: 'Item total',
                    value: '₹${CustomerState.subtotal.toStringAsFixed(0)}',
                  ),
                  _CheckoutBillLine(label: 'Tax / GST', value: '₹$tax'),
                  _CheckoutBillLine(
                    label: 'Platform fee',
                    value: '₹$platformFee',
                  ),
                  _CheckoutBillLine(
                    label: 'Delivery fee',
                    value: deliveryFee == 0 ? 'FREE' : '₹$deliveryFee',
                  ),
                  if (discount > 0)
                    _CheckoutBillLine(
                      label: 'Coupon discount',
                      value: '-₹$discount',
                      highlight: true,
                    ),
                  const Divider(),
                  _CheckoutBillLine(
                    label: 'To pay',
                    value: '₹${total.toStringAsFixed(0)}',
                    strong: true,
                  ),
                ],
              ),
            ),
          ),
          if (error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                error,
                style: const TextStyle(
                  color: Color(0xFFB63D31),
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                ),
              ),
            ),
          ElevatedButton(
            onPressed: placingOrder ? null : placeOrder,
            child: placingOrder
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : Text(
                    'Place COD order • ₹${total.toStringAsFixed(0)}',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
          ),
        ],
      ),
    );
  }
}

class _CheckoutBillLine extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;
  final bool strong;

  const _CheckoutBillLine({
    required this.label,
    required this.value,
    this.highlight = false,
    this.strong = false,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: strong ? 13 : 10,
            fontWeight: strong ? FontWeight.w900 : FontWeight.w500,
            color: highlight
                ? const Color(0xFF267142)
                : const Color(0xFF77736D),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: strong ? 15 : 10,
            fontWeight: FontWeight.w900,
            color: highlight
                ? const Color(0xFF267142)
                : const Color(0xFF25211D),
          ),
        ),
      ],
    ),
  );
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController(text: 'demo@ziyka.com');
  final password = TextEditingController(text: '123456');
  bool loading = false;

  Future<void> login() async {
    setState(() => loading = true);
    try {
      final response = await http.post(
        Uri.parse('$apiBase/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email.text, 'password': password.text}),
      );
      final data = jsonDecode(response.body);
      if (response.statusCode >= 400) throw Exception(data['message']);
      CustomerState.token = data['token'];
      CustomerState.user = data['user'];
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Login')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.delivery_dining,
                  color: Color(0xFFFF5A00),
                  size: 72,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Login to My Canteen',
                  style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: email,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: password,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: loading ? null : login,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF5A00),
                      foregroundColor: Colors.white,
                    ),
                    child: loading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text('Continue'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class OrderPlacedPage extends StatelessWidget {
  final List<String> orderIds;

  const OrderPlacedPage({super.key, this.orderIds = const []});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F7F4),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 96,
                    height: 96,
                    decoration: const BoxDecoration(
                      color: Color(0xFFEAF6ED),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_circle_rounded,
                      color: Color(0xFF27814A),
                      size: 66,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Order confirmed!',
                    style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'The restaurant has received your order. Get ready for something delicious.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF77736D),
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                  if (orderIds.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'ORDER REFERENCE',
                              style: TextStyle(
                                color: Color(0xFF89847C),
                                fontSize: 9,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1,
                              ),
                            ),
                            const SizedBox(height: 8),
                            for (final id in orderIds)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 3,
                                ),
                                child: Text(
                                  id,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        if (CustomerState.token != null) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const _OrderHistoryRoute(),
                            ),
                          );
                        } else {
                          Navigator.popUntil(context, (route) => route.isFirst);
                        }
                      },
                      icon: Icon(
                        CustomerState.token != null
                            ? Icons.receipt_long_rounded
                            : Icons.restaurant_menu_rounded,
                      ),
                      label: Text(
                        CustomerState.token != null
                            ? 'View order history'
                            : 'Continue exploring',
                      ),
                    ),
                  ),
                  if (CustomerState.token == null)
                    TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const LoginPage()),
                      ),
                      child: const Text('Sign in to track your order'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OrderHistoryRoute extends StatelessWidget {
  const _OrderHistoryRoute();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Order history')),
    body: const OrdersPage(),
  );
}

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});
  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  Future<void> cancelOrder(String id) async {
    try {
      await apiPost('/orders/$id/cancel', {}, auth: true);
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> reorder(String id) async {
    try {
      await apiPost('/orders/$id/reorder', {}, auth: true);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Order placed again')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (CustomerState.token == null) {
      return Center(
        child: _HomeMessage(
          icon: Icons.receipt_long_rounded,
          title: 'Your order history lives here',
          detail:
              'Sign in to see order status, items, totals and reorder from your previous meals.',
          action: () =>
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const LoginPage()),
              ).then((_) {
                if (mounted) setState(() {});
              }),
        ),
      );
    }
    return FutureBuilder<List>(
      future: apiGet(
        '/orders',
        auth: true,
      ).then((value) => List<dynamic>.from(value)),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) return Center(child: Text('${snapshot.error}'));
        if (snapshot.data?.isEmpty != false) {
          return const Center(child: Text('No orders yet'));
        }
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            for (final order in snapshot.data!)
              Card(
                child: ExpansionTile(
                  title: Text(order['restaurantName'] ?? 'Restaurant'),
                  subtitle: Text('${order['status']} â€¢ â‚¹${order['total']}'),
                  children: [
                    for (final item in (order['items'] as List? ?? []))
                      ListTile(
                        title: Text(item['name']),
                        trailing: Text('Ã—${item['quantity']}'),
                      ),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => cancelOrder(order['id']),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () => reorder(order['id']),
                              child: const Text('Reorder'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    if (CustomerState.user == null) {
      return Center(
        child: ElevatedButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const LoginPage()),
          ),
          child: const Text('Login / Signup'),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const CircleAvatar(radius: 38, child: Icon(Icons.person, size: 44)),
        const SizedBox(height: 12),
        Text(
          CustomerState.user!['name'] ?? '',
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
        ),
        Text(CustomerState.user!['email'] ?? ''),
        const Divider(height: 30),
        const ListTile(
          leading: Icon(Icons.location_on),
          title: Text('Saved addresses'),
          subtitle: Text('MG Road, Bengaluru'),
          trailing: Icon(Icons.chevron_right),
        ),
        const ListTile(
          leading: Icon(Icons.favorite),
          title: Text('Favorites'),
          trailing: Icon(Icons.chevron_right),
        ),
        ListTile(
          leading: const Icon(Icons.logout),
          title: const Text('Logout'),
          onTap: () {
            CustomerState.token = null;
            CustomerState.user = null;
          },
        ),
      ],
    );
  }
}

class DesktopCartPanel extends StatelessWidget {
  const DesktopCartPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final empty = CustomerState.cart.isEmpty;
    final subtotal = CustomerState.subtotal;
    final deliveryFee = subtotal >= 299 || empty ? 0 : 29;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.shopping_bag_outlined, color: Color(0xFFFF5A00)),
                SizedBox(width: 8),
                Text(
                  'Your cart',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (empty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: Text('Add dishes to start an order')),
              )
            else
              ...CustomerState.cart.values.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.green),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              onPressed: () => CustomerState.decrease(item.id),
                              icon: const Icon(Icons.remove, size: 16),
                              visualDensity: VisualDensity.compact,
                            ),
                            Text(
                              '${item.quantity}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            IconButton(
                              onPressed: () => CustomerState.add(
                                CartItem(
                                  id: item.id,
                                  name: item.name,
                                  restaurantId: item.restaurantId,
                                  restaurantName: item.restaurantName,
                                  price: item.price,
                                ),
                              ),
                              icon: const Icon(Icons.add, size: 16),
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (!empty) ...[
              const Divider(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Subtotal'),
                  Text('â‚¹${subtotal.toStringAsFixed(0)}'),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Delivery'),
                  Text(deliveryFee == 0 ? 'FREE' : 'â‚¹$deliveryFee'),
                ],
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CheckoutPage()),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF5A00),
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(
                  'Checkout â€¢ â‚¹${(subtotal + deliveryFee).toStringAsFixed(0)}',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
