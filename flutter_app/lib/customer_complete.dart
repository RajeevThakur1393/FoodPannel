import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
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
        scaffoldBackgroundColor: const Color(0xFFF7F8FA),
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
  static final ValueNotifier<int> cartRevision = ValueNotifier<int>(0);

  static num get subtotal {
    return cart.values.fold(0, (sum, item) => sum + item.price * item.quantity);
  }

  static void changed() => cartRevision.value++;

  static void add(CartItem item) {
    if (cart.containsKey(item.id)) {
      cart[item.id]!.quantity++;
    } else {
      cart[item.id] = item;
    }
    changed();
  }

  static void decrease(String id) {
    final item = cart[id];
    if (item == null) return;
    item.quantity--;
    if (item.quantity <= 0) cart.remove(id);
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

class CustomerShell extends StatefulWidget {
  const CustomerShell({super.key});

  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final pages = const [HomePage(), SearchPage(), OrdersPage(), ProfilePage()];

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 74,
        backgroundColor: Colors.white,
        elevation: 0,
        title: Row(
          children: [
            const Text(
              'MY CANTEEN',
              style: TextStyle(
                color: Color(0xFFFF5A00),
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
            if (wide) const SizedBox(width: 28),
            if (wide)
              const Expanded(
                child: Row(
                  children: [
                    Icon(Icons.location_on, color: Color(0xFFFF5A00)),
                    SizedBox(width: 6),
                    Text('MG Road, Bengaluru'),
                  ],
                ),
              ),
          ],
        ),
      ),
      body: ValueListenableBuilder<int>(
        valueListenable: CustomerState.cartRevision,
        builder: (_, __, ___) {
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
                  MaterialPageRoute(builder: (_) => const CheckoutPage()),
                ).then((_) => setState(() {}));
              },
              backgroundColor: const Color(0xFF1BA672),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.shopping_bag_outlined),
              label: Text(
                '${CustomerState.cart.length} items â€¢ â‚¹${CustomerState.subtotal.toStringAsFixed(0)}',
              ),
            ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<dynamic> restaurants = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      restaurants = List<dynamic>.from(await apiGet('/restaurants'));
    } catch (_) {
      restaurants = [];
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: EdgeInsets.symmetric(horizontal: wide ? 48 : 16, vertical: 20),
        children: [
          Container(
            height: 180,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFF5A00), Color(0xFFFF922B)],
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Cravings deserve speed.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Extra 20% OFF on favourites',
                        style: TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.delivery_dining, color: Colors.white, size: 90),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Top restaurants near you',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 12),
          if (loading)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (restaurants.isEmpty)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: Text('Could not load restaurants')),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 1000
                    ? 3
                    : constraints.maxWidth >= 650
                    ? 2
                    : 1;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisExtent: 290,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                  ),
                  itemCount: restaurants.length,
                  itemBuilder: (_, index) => RestaurantCard(restaurants[index]),
                );
              },
            ),
        ],
      ),
    );
  }
}

class RestaurantCard extends StatelessWidget {
  final Map<String, dynamic> restaurant;

  const RestaurantCard(this.restaurant, {super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => RestaurantPage(restaurant)),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 170,
              width: double.infinity,
              child: Image.network(
                restaurant['image'] ?? '',
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: Colors.orange.shade50,
                  child: const Icon(
                    Icons.restaurant,
                    size: 64,
                    color: Color(0xFFFF5A00),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            restaurant['name'],
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            (restaurant['cuisine'] as List).join(', '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.black54,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.green,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'â˜… ${restaurant['rating']}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${restaurant['deliveryTime']}\nâ‚¹${restaurant['costForTwo']} for two',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.black54,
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

class RestaurantPage extends StatelessWidget {
  final Map<String, dynamic> restaurant;

  const RestaurantPage(this.restaurant, {super.key});

  @override
  Widget build(BuildContext context) {
    final menu = restaurant['menu'] as List<dynamic>? ?? [];
    return Scaffold(
      appBar: AppBar(title: Text(restaurant['name'])),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  restaurant['name'],
                  style: const TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text((restaurant['cuisine'] as List).join(' â€¢ ')),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      color: Colors.green,
                      child: Text(
                        'â˜… ${restaurant['rating']}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '${restaurant['deliveryTime']} â€¢ â‚¹${restaurant['costForTwo']} for two',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Recommended',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          for (final item in menu)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                title: Text(
                  item['name'],
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  'â‚¹${item['price']}\n${item['description'] ?? ''}',
                ),
                trailing: ElevatedButton(
                  onPressed: () {
                    final id = item['id'] as String;
                    CustomerState.add(CartItem(
                      id: id,
                      name: item['name'],
                      price: item['price'],
                      restaurantId:
                          restaurant['id'] ?? restaurant['_id'] ?? '',
                      restaurantName: restaurant['name'],
                    ));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Added to cart'),
                        duration: Duration(milliseconds: 600),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    foregroundColor: Colors.green,
                  ),
                  child: const Text('ADD'),
                ),
              ),
            ),
        ],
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
                subtitle: Text('${item['restaurantName']} â€¢ â‚¹${item['price']}'),
                trailing: const Icon(Icons.chevron_right),
              ),
            ),
      ],
    );
  }
}

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});
  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  String payment = 'UPI';
  String coupon = '';
  num discount = 0;
  bool freeDelivery = false;

  Future<void> applyCoupon() async {
    try {
      final data = await apiPost('/coupon/validate', {
        'code': coupon,
        'subtotal': CustomerState.subtotal,
      });
      setState(() {
        discount = data['discount'] ?? 0;
        freeDelivery = data['freeDelivery'] == true;
      });
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Coupon applied')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> placeOrder() async {
    if (CustomerState.token == null) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
      );
      return;
    }
    try {
      final subtotal = CustomerState.subtotal;
      final fee = freeDelivery || subtotal >= 299 ? 0 : 29;
      final total = subtotal - discount + fee;
      final first = CustomerState.cart.values.first;
      await apiPost('/payment/create-order', {
        'amount': total,
        'method': payment,
      }, auth: true);
      final response = await http.post(
        Uri.parse('$apiBase/orders'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${CustomerState.token}',
        },
        body: jsonEncode({
          'restaurantId': first.restaurantId,
          'restaurantName': first.restaurantName,
          'items': CustomerState.cart.values
              .map(
                (item) => {
                  'id': item.id,
                  'name': item.name,
                  'price': item.price,
                  'quantity': item.quantity,
                },
              )
              .toList(),
          'address': {
            'label': 'Home',
            'line1': 'MG Road, Bengaluru',
            'city': 'Bengaluru',
            'pincode': '560001',
          },
          'paymentMethod': payment,
          'coupon': coupon,
          'discount': discount,
        }),
      );
      if (response.statusCode >= 400)
        throw Exception(jsonDecode(response.body)['message']);
      CustomerState.clear();
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const OrderPlacedPage()),
        );
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (CustomerState.cart.isEmpty) {
      return const Scaffold(body: Center(child: Text('Your cart is empty')));
    }
    final subtotal = CustomerState.subtotal;
    final fee = freeDelivery || subtotal >= 299 ? 0 : 29;
    final total = subtotal - discount + fee;

    return Scaffold(
      appBar: AppBar(title: const Text('Secure checkout')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Card(
            child: ListTile(
              leading: Icon(Icons.location_on, color: Color(0xFFFF5A00)),
              title: Text('Delivery address'),
              subtitle: Text('MG Road, Bengaluru'),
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
                          onChanged: (value) => coupon = value,
                          decoration: const InputDecoration(
                            hintText: 'MY CANTEENWELCOME',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        onPressed: applyCoupon,
                        child: const Text('Apply'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: Column(
              children: [
                RadioListTile(
                  value: 'UPI',
                  groupValue: payment,
                  onChanged: (value) =>
                      setState(() => payment = value ?? payment),
                  title: const Text('UPI'),
                ),
                RadioListTile(
                  value: 'Card',
                  groupValue: payment,
                  onChanged: (value) =>
                      setState(() => payment = value ?? payment),
                  title: const Text('Credit / debit card'),
                ),
                RadioListTile(
                  value: 'COD',
                  groupValue: payment,
                  onChanged: (value) =>
                      setState(() => payment = value ?? payment),
                  title: const Text('Cash on delivery'),
                ),
              ],
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  for (final item in CustomerState.cart.values)
                    ListTile(
                      title: Text(item.name),
                      subtitle: Text('â‚¹${item.price}'),
                      trailing: Text('Ã—${item.quantity}'),
                    ),
                  const Divider(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('To pay'),
                      Text(
                        'â‚¹${total.toStringAsFixed(0)}',
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          ElevatedButton(
            onPressed: placeOrder,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF5A00),
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(54),
            ),
            child: Text(
              'Place order â€¢ â‚¹${total.toStringAsFixed(0)}',
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }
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
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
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
  const OrderPlacedPage({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle, color: Color(0xFF16A34A), size: 92),
            const SizedBox(height: 16),
            const Text(
              'Order confirmed!',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            const Text('Your food is being prepared'),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Track order'),
            ),
          ],
        ),
      ),
    );
  }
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
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> reorder(String id) async {
    try {
      await apiPost('/orders/$id/reorder', {}, auth: true);
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Order placed again')));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (CustomerState.token == null) {
      return const Center(child: Text('Login to view your orders'));
    }
    return FutureBuilder<List>(
      future: apiGet(
        '/orders',
        auth: true,
      ).then((value) => List<dynamic>.from(value)),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done)
          return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Center(child: Text('${snapshot.error}'));
        if (snapshot.data?.isEmpty != false)
          return const Center(child: Text('No orders yet'));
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
                Text('Your cart', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
              ],
            ),
            const SizedBox(height: 14),
            if (empty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: Text('Add dishes to start an order')),
              )
            else
              ...CustomerState.cart.values.map((item) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Expanded(child: Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis)),
                        Container(
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.green),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(
                              onPressed: () => CustomerState.decrease(item.id),
                              icon: const Icon(Icons.remove, size: 16),
                              visualDensity: VisualDensity.compact,
                            ),
                            Text('${item.quantity}', style: const TextStyle(fontWeight: FontWeight.w900)),
                            IconButton(
                              onPressed: () => CustomerState.add(CartItem(
                                id: item.id,
                                name: item.name,
                                restaurantId: item.restaurantId,
                                restaurantName: item.restaurantName,
                                price: item.price,
                              )),
                              icon: const Icon(Icons.add, size: 16),
                              visualDensity: VisualDensity.compact,
                            ),
                          ]),
                        ),
                      ],
                    ),
                  )),
            if (!empty) ...[
              const Divider(),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Subtotal'), Text('â‚¹${subtotal.toStringAsFixed(0)}'),
              ]),
              const SizedBox(height: 6),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Delivery'), Text(deliveryFee == 0 ? 'FREE' : 'â‚¹$deliveryFee'),
              ]),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CheckoutPage())),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF5A00),
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text('Checkout â€¢ â‚¹${(subtotal + deliveryFee).toStringAsFixed(0)}'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
