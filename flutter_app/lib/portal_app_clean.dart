import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

const apiBase = 'http://localhost:3000/api';

void main() => runApp(const ZiykaPortal());

class ZiykaPortal extends StatelessWidget {
  const ZiykaPortal({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'My Canteen Portal',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF4F6F8),
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFFF5A00)),
      ),
      home: const PortalLogin(),
    );
  }
}

class PortalLogin extends StatefulWidget {
  const PortalLogin({super.key});

  @override
  State<PortalLogin> createState() => _PortalLoginState();
}

class _PortalLoginState extends State<PortalLogin> {
  String role = 'admin';
  final email = TextEditingController(text: 'admin@ziyka.com');
  final password = TextEditingController(text: 'admin123');

  void selectRole(String value) {
    setState(() => role = value);
    email.text = value == 'admin' ? 'admin@ziyka.com' : 'provider@ziyka.com';
    password.text = value == 'admin' ? 'admin123' : 'provider123';
  }

  Future<void> login() async {
    final response = await http.post(
      Uri.parse('$apiBase/portal/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email.text,
        'password': password.text,
        'role': role,
      }),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 400) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(data['message'])));
      return;
    }
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => role == 'admin'
            ? const AdminDashboard()
            : const ProviderDashboard(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 850;
    return Scaffold(
      body: Row(
        children: [
          if (wide)
            Expanded(
              child: Container(
                color: const Color(0xFF191A1E),
                padding: const EdgeInsets.all(64),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.restaurant_menu,
                      color: Color(0xFFFF5A00),
                      size: 56,
                    ),
                    SizedBox(height: 24),
                    Text(
                      'My Canteen for business',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 42,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Manage restaurants, menu items and orders',
                      style: TextStyle(color: Colors.white70, fontSize: 18),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Welcome back',
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text('Sign in to My Canteen Portal'),
                      const SizedBox(height: 24),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'admin',
                            label: Text('Admin'),
                            icon: Icon(Icons.dashboard),
                          ),
                          ButtonSegment(
                            value: 'provider',
                            label: Text('Restaurant'),
                            icon: Icon(Icons.storefront),
                          ),
                        ],
                        selected: {role},
                        onSelectionChanged: (values) =>
                            selectRole(values.first),
                      ),
                      const SizedBox(height: 20),
                      TextField(
                        controller: email,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: password,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Password',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.lock_outline),
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: login,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFF5A00),
                            foregroundColor: Colors.white,
                          ),
                          child: const Text(
                            'Sign in',
                            style: TextStyle(fontWeight: FontWeight.w900),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PortalShell extends StatelessWidget {
  final String title;
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;
  final Widget body;

  const PortalShell({
    super.key,
    required this.title,
    required this.labels,
    required this.selected,
    required this.onChanged,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 900;
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            backgroundColor: Colors.white,
            extended: !compact,
            minExtendedWidth: 210,
            selectedIndex: selected,
            leading: const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.restaurant_menu, color: Color(0xFFFF5A00)),
                  SizedBox(width: 8),
                  Text('MY CANTEEN', style: TextStyle(fontWeight: FontWeight.w900)),
                ],
              ),
            ),
            destinations: [
              for (final label in labels)
                NavigationRailDestination(
                  icon: const Icon(Icons.circle_outlined),
                  selectedIcon: const Icon(Icons.circle),
                  label: Text(label),
                ),
            ],
            onDestinationSelected: onChanged,
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: Column(
              children: [
                Container(
                  height: 72,
                  color: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  alignment: Alignment.centerLeft,
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Expanded(child: body),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});
  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  int selected = 0;
  List<dynamic> restaurants = [];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final response = await http.get(Uri.parse('$apiBase/restaurants'));
    if (response.statusCode < 400) {
      setState(() => restaurants = jsonDecode(response.body));
    }
  }

  Future<void> saveRestaurant([Map<String, dynamic>? existing]) async {
    final name = TextEditingController(text: existing?['name'] ?? '');
    final cuisine = TextEditingController(
      text: existing == null
          ? ''
          : (existing['cuisine'] as List? ?? []).join(', '),
    );
    final image = TextEditingController(text: existing?['image'] ?? '');
    final cost = TextEditingController(
      text: '${existing?['costForTwo'] ?? 400}',
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(existing == null ? 'Add restaurant' : 'Edit restaurant'),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: const InputDecoration(
                  labelText: 'Restaurant name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: cuisine,
                decoration: const InputDecoration(
                  labelText: 'Cuisines',
                  hintText: 'Biryani, Pizza',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: image,
                decoration: const InputDecoration(
                  labelText: 'Image URL',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: cost,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Cost for two',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF5A00),
              foregroundColor: Colors.white,
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved != true || name.text.trim().isEmpty) return;
    final payload = {
      'name': name.text.trim(),
      'cuisine': cuisine.text
          .split(',')
          .map((value) => value.trim())
          .where((value) => value.isNotEmpty)
          .toList(),
      'image': image.text.trim(),
      'costForTwo': num.tryParse(cost.text) ?? 400,
      'rating': existing?['rating'] ?? 4.5,
      'deliveryTime': existing?['deliveryTime'] ?? '25-30 min',
      'offer': existing?['offer'] ?? '',
      'distance': existing?['distance'] ?? '2 km',
      'menu': existing?['menu'] ?? [],
    };

    final response = existing == null
        ? await http.post(
            Uri.parse('$apiBase/admin/restaurants'),
            headers: {
              'Content-Type': 'application/json',
              'x-portal-role': 'admin',
            },
            body: jsonEncode(payload),
          )
        : await http.put(
            Uri.parse('$apiBase/admin/restaurants/${existing['id']}'),
            headers: {
              'Content-Type': 'application/json',
              'x-portal-role': 'admin',
            },
            body: jsonEncode(payload),
          );

    if (response.statusCode >= 400) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            jsonDecode(response.body)['message'] ?? 'Could not save',
          ),
        ),
      );
      return;
    }
    await load();
  }

  Future<void> deleteRestaurant(Map<String, dynamic> restaurant) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete restaurant'),
        content: Text('Delete ${restaurant['name']} permanently?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await http.delete(
      Uri.parse('$apiBase/admin/restaurants/${restaurant['id']}'),
      headers: {'x-portal-role': 'admin'},
    );
    await load();
  }

  @override
  Widget build(BuildContext context) {
    const labels = [
      'Overview',
      'Orders',
      'Restaurants',
      'Customers',
      'Coupons',
      'Settings',
    ];
    return PortalShell(
      title: labels[selected],
      labels: labels,
      selected: selected,
      onChanged: (value) => setState(() => selected = value),
      body: selected == 2
          ? buildRestaurants()
          : selected == 0
          ? const Center(child: Text('Revenue overview'))
          : Center(child: Text(labels[selected])),
    );
  }

  Widget buildRestaurants() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 10),
          child: Row(
            children: [
              const Text(
                'Restaurants',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
              const Spacer(),
              ElevatedButton.icon(
                onPressed: () => saveRestaurant(),
                icon: const Icon(Icons.add),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF5A00),
                  foregroundColor: Colors.white,
                ),
                label: const Text('Add restaurant'),
              ),
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 300,
              mainAxisExtent: 224,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
            ),
            itemCount: restaurants.length,
            itemBuilder: (_, index) {
              final restaurant = restaurants[index];
              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 86,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(10),
                        image:
                            restaurant['image'] == null ||
                                restaurant['image'].toString().isEmpty
                            ? null
                            : DecorationImage(
                                image: NetworkImage(restaurant['image']),
                                fit: BoxFit.cover,
                              ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      restaurant['name'] ?? '',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      '${restaurant['rating']} â€¢ ${restaurant['deliveryTime']}',
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 12,
                      ),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => saveRestaurant(
                            Map<String, dynamic>.from(restaurant),
                          ),
                          icon: const Icon(Icons.edit, size: 16),
                          label: const Text('Edit'),
                        ),
                        const Spacer(),
                        IconButton(
                          onPressed: () => deleteRestaurant(
                            Map<String, dynamic>.from(restaurant),
                          ),
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.red,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class ProviderDashboard extends StatefulWidget {
  const ProviderDashboard({super.key});
  @override
  State<ProviderDashboard> createState() => _ProviderDashboardState();
}

class _ProviderDashboardState extends State<ProviderDashboard> {
  int selected = 0;
  final List<Map<String, dynamic>> menu = [
    {
      'id': 'm1',
      'name': 'Hyderabadi Chicken Biryani',
      'price': 299,
      'available': true,
      'veg': false,
    },
    {
      'id': 'm2',
      'name': 'Paneer 65',
      'price': 249,
      'available': true,
      'veg': true,
    },
  ];

  Future<void> saveItem([Map<String, dynamic>? existing, int? index]) async {
    final name = TextEditingController(text: existing?['name'] ?? '');
    final price = TextEditingController(text: '${existing?['price'] ?? 199}');
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(existing == null ? 'Add menu item' : 'Edit menu item'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(
                labelText: 'Item name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: price,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Price',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF5A00),
              foregroundColor: Colors.white,
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved != true || name.text.trim().isEmpty) return;
    final item = {
      'id': existing?['id'] ?? 'm${DateTime.now().millisecondsSinceEpoch}',
      'name': name.text.trim(),
      'price': num.tryParse(price.text) ?? 199,
      'available': existing?['available'] ?? true,
      'veg': existing?['veg'] ?? true,
    };
    setState(() {
      if (index == null) {
        menu.add(item);
      } else {
        menu[index] = item;
      }
    });
    await http.put(
      Uri.parse('$apiBase/provider/menu/r1'),
      headers: {
        'Content-Type': 'application/json',
        'x-portal-role': 'provider',
      },
      body: jsonEncode({'menu': menu}),
    );
  }

  @override
  Widget build(BuildContext context) {
    const labels = ['Overview', 'Orders', 'Menu', 'Analytics', 'Profile'];
    return PortalShell(
      title: labels[selected],
      labels: labels,
      selected: selected,
      onChanged: (value) => setState(() => selected = value),
      body: selected == 2
          ? buildMenu()
          : selected == 1
          ? buildOrders()
          : Center(child: Text(labels[selected])),
    );
  }

  Widget buildOrders() => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      Card(
        child: Column(
          children: [
            for (var i = 0; i < 5; i++)
              ListTile(
                leading: CircleAvatar(child: Text('${i + 1}')),
                title: Text('Order #ZK${10021 + i}'),
                subtitle: const Text('Preparing â€¢ ETA 18 min'),
                trailing: PopupMenuButton<String>(
                  onSelected: (status) async {
                    await http.patch(
                      Uri.parse(
                        '$apiBase/provider/orders/order_${i + 1}/status',
                      ),
                      headers: {
                        'Content-Type': 'application/json',
                        'x-portal-role': 'provider',
                      },
                      body: jsonEncode({
                        'status': status == 'Completed' ? 'Delivered' : status,
                      }),
                    );
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'Preparing', child: Text('Preparing')),
                    PopupMenuItem(
                      value: 'Ready',
                      child: Text('Ready for pickup'),
                    ),
                    PopupMenuItem(value: 'Completed', child: Text('Completed')),
                  ],
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [Text('Update'), Icon(Icons.arrow_drop_down)],
                  ),
                ),
              ),
          ],
        ),
      ),
    ],
  );

  Widget buildMenu() => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'Menu items',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
          ),
          ElevatedButton.icon(
            onPressed: () => saveItem(),
            icon: const Icon(Icons.add),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF5A00),
              foregroundColor: Colors.white,
            ),
            label: const Text('Add item'),
          ),
        ],
      ),
      const SizedBox(height: 16),
      Card(
        child: Column(
          children: [
            for (var i = 0; i < menu.length; i++)
              ListTile(
                title: Text(menu[i]['name']),
                subtitle: Text('â‚¹${menu[i]['price']}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: menu[i]['available'],
                      onChanged: (value) =>
                          setState(() => menu[i]['available'] = value),
                    ),
                    IconButton(
                      onPressed: () => saveItem(menu[i], i),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    IconButton(
                      onPressed: () => setState(() => menu.removeAt(i)),
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ],
  );
}
