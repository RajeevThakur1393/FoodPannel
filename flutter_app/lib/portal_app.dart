import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

const apiBase = 'http://localhost:3000/api';

void main() => runApp(const PortalApp());

class PortalApp extends StatelessWidget {
  const PortalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'My Canteen Partner Portal',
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
  bool loading = false;

  void selectRole(String value) {
    setState(() {
      role = value;
      if (value == 'admin') {
        email.text = 'admin@ziyka.com';
        password.text = 'admin123';
      } else {
        email.text = 'provider@ziyka.com';
        password.text = 'provider123';
      }
    });
  }

  Future<void> login() async {
    setState(() => loading = true);
    try {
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
      if (response.statusCode >= 400) throw Exception(data['message']);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => role == 'admin'
              ? const AdminDashboard()
              : const ProviderDashboard(),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width > 850;
    return Scaffold(
      body: Row(
        children: [
          if (wide)
            Expanded(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF191A1E), Color(0xFF34363D)],
                  ),
                ),
                child: const Padding(
                  padding: EdgeInsets.all(64),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.restaurant_menu,
                        color: Color(0xFFFF5A00),
                        size: 52,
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
                      SizedBox(height: 14),
                      Text(
                        'Manage orders, revenue and your restaurant in one place.',
                        style: TextStyle(color: Colors.white70, fontSize: 18),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(32),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),
                  child: Column(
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
                      const Text('Sign in to your My Canteen portal'),
                      const SizedBox(height: 28),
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
                      const SizedBox(height: 14),
                      TextField(
                        controller: password,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Password',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.lock_outline),
                        ),
                      ),
                      const SizedBox(height: 22),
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
                              ? const CircularProgressIndicator(
                                  color: Colors.white,
                                )
                              : const Text(
                                  'Sign in',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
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
  final List<Widget>? actions;

  const PortalShell({
    super.key,
    required this.title,
    required this.labels,
    required this.selected,
    required this.onChanged,
    required this.body,
    this.actions,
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
                  child: Row(
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      ...?actions,
                      const SizedBox(width: 12),
                      const CircleAvatar(
                        backgroundColor: Color(0xFFFFE7D6),
                        child: Icon(Icons.person, color: Color(0xFFFF5A00)),
                      ),
                    ],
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
  bool loading = true;
  Map<String, dynamic> stats = {
    'orders': 128,
    'revenue': 48690,
    'restaurants': 4,
    'customers': 842,
  };
  List<dynamic> orders = [];
  List<dynamic> restaurants = [];

  @override
  void initState() {
    super.initState();
    loadData();
  }

  Future<void> loadData() async {
    setState(() => loading = true);
    try {
      final statResponse = await http.get(
        Uri.parse('$apiBase/admin/stats'),
        headers: {'x-portal-role': 'admin'},
      );
      final orderResponse = await http.get(
        Uri.parse('$apiBase/admin/orders'),
        headers: {'x-portal-role': 'admin'},
      );
      final restaurantResponse = await http.get(
        Uri.parse('$apiBase/restaurants'),
      );
      if (statResponse.statusCode < 400) stats = jsonDecode(statResponse.body);
      if (orderResponse.statusCode < 400) {
        orders = jsonDecode(orderResponse.body);
      }
      if (restaurantResponse.statusCode < 400) {
        restaurants = jsonDecode(restaurantResponse.body);
      }
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    const labels = [
      'Overview',
      'Orders',
      'Restaurants',
      'Customers',
      'Promotions',
      'Settings',
    ];
    return PortalShell(
      title: labels[selected],
      labels: labels,
      selected: selected,
      onChanged: (value) => setState(() => selected = value),
      actions: [
        IconButton(onPressed: loadData, icon: const Icon(Icons.refresh)),
      ],
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : buildBody(),
    );
  }

  Widget buildBody() {
    if (selected == 1) return buildOrders();
    if (selected == 2) return buildRestaurants();
    if (selected == 3) return buildCustomers();
    if (selected == 4) return buildPromotions();
    if (selected == 5) return buildSettings();

    return RefreshIndicator(
      onRefresh: loadData,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              metric(
                'Total revenue',
                'â‚¹${stats['revenue']}',
                Icons.currency_rupee,
                const Color(0xFF16A34A),
              ),
              metric(
                'Orders',
                '${stats['orders']}',
                Icons.receipt_long,
                const Color(0xFFFF5A00),
              ),
              metric(
                'Restaurants',
                '${stats['restaurants']}',
                Icons.storefront,
                const Color(0xFF2563EB),
              ),
              metric(
                'Customers',
                '${stats['customers']}',
                Icons.people,
                const Color(0xFF7C3AED),
              ),
            ],
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              final chartWidth = constraints.maxWidth;
              return chartWidth < 900
                  ? Column(
                      children: [
                        card(
                          'Revenue overview',
                          SizedBox(height: 260, child: chart()),
                        ),
                        const SizedBox(height: 16),
                        card(
                          'Order status',
                          SizedBox(height: 220, child: statusPanel()),
                        ),
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: card(
                            'Revenue overview',
                            SizedBox(height: 260, child: chart()),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: card(
                            'Order status',
                            SizedBox(height: 260, child: statusPanel()),
                          ),
                        ),
                      ],
                    );
            },
          ),
          const SizedBox(height: 16),
          card(
            'Recent orders',
            SizedBox(height: 280, child: orderList(orders.take(8).toList())),
          ),
        ],
      ),
    );
  }

  Widget metric(String label, String value, IconData icon, Color color) {
    return SizedBox(
      width: 260,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(label, style: const TextStyle(color: Colors.black54)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget card(String title, Widget child) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 14),
        child,
      ],
    ),
  );

  Widget chart() => CustomPaint(painter: ChartPainter());

  Widget statusPanel() => const Column(
    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
    children: [
      StatusRow('Delivered', 78, Color(0xFF16A34A)),
      StatusRow('Preparing', 14, Color(0xFFF59E0B)),
      StatusRow('On the way', 8, Color(0xFF2563EB)),
    ],
  );

  Widget orderList(List<dynamic> items) {
    if (items.isEmpty) return const Center(child: Text('No recent orders'));
    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (_, index) {
        final order = items[index];
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: const Color(0xFFFFE7D6),
            child: Text(
              '#${index + 1}',
              style: const TextStyle(color: Color(0xFFFF5A00), fontSize: 11),
            ),
          ),
          title: Text(order['restaurantName'] ?? 'Restaurant'),
          subtitle: Text(
            '${order['status'] ?? 'Confirmed'} â€¢ ${order['items']?.length ?? 1} items',
          ),
          trailing: Text(
            'â‚¹${order['total'] ?? order['subtotal'] ?? 0}',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        );
      },
    );
  }

  Widget buildOrders() => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      card('All orders', SizedBox(height: 560, child: orderList(orders))),
    ],
  );

  Future<void> saveRestaurant(Map<String, dynamic>? existing) async {
    final nameController = TextEditingController(text: existing?['name'] ?? '');
    final cuisineController = TextEditingController(text: existing == null ? '' : (existing['cuisine'] as List? ?? []).join(', '));
    final imageController = TextEditingController(text: existing?['image'] ?? '');
    final costController = TextEditingController(text: '${existing?['costForTwo'] ?? 400}');
    final offerController = TextEditingController(text: existing?['offer'] ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(existing == null ? 'Add restaurant' : 'Edit restaurant'),
        content: SizedBox(width: 460, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Restaurant name', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: cuisineController, decoration: const InputDecoration(labelText: 'Cuisines (comma separated)', border: OutlineInputBorder(), hintText: 'Biryani, North Indian')),
          const SizedBox(height: 12),
          TextField(controller: imageController, decoration: const InputDecoration(labelText: 'Image URL', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: costController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Cost for two', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: offerController, decoration: const InputDecoration(labelText: 'Offer', border: OutlineInputBorder(), hintText: '20% OFF')),
        ]))),
        actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), ElevatedButton(onPressed: () => Navigator.pop(context, true), style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF5A00), foregroundColor: Colors.white), child: const Text('Save'))],
      ),
    );
    if (saved != true || nameController.text.trim().isEmpty) return;

    final payload = <String, dynamic>{
      'name': nameController.text.trim(),
      'cuisine': cuisineController.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
      'image': imageController.text.trim(),
      'costForTwo': num.tryParse(costController.text) ?? 400,
      'offer': offerController.text.trim(),
      'rating': existing?['rating'] ?? 4.5,
      'deliveryTime': existing?['deliveryTime'] ?? '25-30 min',
      'distance': existing?['distance'] ?? '2 km',
      'menu': existing?['menu'] ?? [],
    };

    try {
      final response = existing == null
          ? await http.post(Uri.parse('$apiBase/admin/restaurants'), headers: {'Content-Type': 'application/json', 'x-portal-role': 'admin'}, body: jsonEncode(payload))
          : await http.put(Uri.parse('$apiBase/admin/restaurants/${existing['id']}'), headers: {'Content-Type': 'application/json', 'x-portal-role': 'admin'}, body: jsonEncode(payload));
      if (response.statusCode >= 400) throw Exception(jsonDecode(response.body)['message']);
      await loadData();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(existing == null ? 'Restaurant added' : 'Restaurant updated')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> deleteRestaurant(Map<String, dynamic> restaurant) async {
    final confirm = await showDialog<bool>(context: context, builder: (_) => AlertDialog(title: const Text('Delete restaurant'), content: Text('Delete ${restaurant['name']} permanently?'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), ElevatedButton(onPressed: () => Navigator.pop(context, true), style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white), child: const Text('Delete'))]));
    if (confirm != true) return;
    try {
      final response = await http.delete(Uri.parse('$apiBase/admin/restaurants/${restaurant['id']}'), headers: {'x-portal-role': 'admin'});
      if (response.statusCode >= 400) throw Exception(jsonDecode(response.body)['message']);
      await loadData();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Widget buildRestaurants() {
    return Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(24, 18, 24, 10), child: Row(children: [const Text('Restaurants', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)), const Spacer(), ElevatedButton.icon(onPressed: () => saveRestaurant(null), icon: const Icon(Icons.add), style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF5A00), foregroundColor: Colors.white), label: const Text('Add restaurant'))])),
      Expanded(child: GridView.builder(
        padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 300, mainAxisExtent: 224, crossAxisSpacing: 16, mainAxisSpacing: 16),
        itemCount: restaurants.length,
        itemBuilder: (_, index) {
          final restaurant = restaurants[index];
          return Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(height: 86, width: double.infinity, decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: Colors.orange.shade100, image: restaurant['image'] == null || restaurant['image'].toString().isEmpty ? null : DecorationImage(image: NetworkImage(restaurant['image']), fit: BoxFit.cover))),
            const SizedBox(height: 10),
            Text(restaurant['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.w800)),
            Text('${restaurant['rating']} â€¢ ${restaurant['deliveryTime']}', style: const TextStyle(color: Colors.black54, fontSize: 12)),
            const Spacer(),
            Row(children: [OutlinedButton.icon(onPressed: () => saveRestaurant(Map<String, dynamic>.from(restaurant)), icon: const Icon(Icons.edit, size: 16), label: const Text('Edit')), const Spacer(), IconButton(onPressed: () => deleteRestaurant(Map<String, dynamic>.from(restaurant)), icon: const Icon(Icons.delete_outline, color: Colors.red))]),
          ]));
        },
      )),
    ]);
  }

  Widget buildCustomers() => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      card(
        'Customer directory',
        DataTable(
          columns: [
            DataColumn(label: Text('Name')),
            DataColumn(label: Text('Email')),
            DataColumn(label: Text('Orders')),
            DataColumn(label: Text('Spent')),
          ],
          rows: [
            DataRow(cells: [
              DataCell(Text('Arjun Mehta')),
              DataCell(Text('arjun@email.com')),
              DataCell(Text('12')),
              DataCell(Text('â‚¹8,420')),
            ]),
            DataRow(cells: [
              DataCell(Text('Priya Shah')),
              DataCell(Text('priya@email.com')),
              DataCell(Text('8')),
              DataCell(Text('â‚¹5,210')),
            ]),
          ],
        ),
      ),
    ],
  );

  Widget buildPromotions() => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      card(
        'Active promotions',
        Column(
          children: [
            SwitchListTile(
              title: const Text('My Canteen Feast'),
              subtitle: const Text('20% OFF'),
              value: true,
              onChanged: (_) {},
            ),
            SwitchListTile(
              title: const Text('Free delivery'),
              subtitle: const Text('Orders above â‚¹299'),
              value: true,
              onChanged: (_) {},
            ),
          ],
        ),
      ),
    ],
  );

  Widget buildSettings() => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      card(
        'Platform settings',
        const Column(
          children: [
            SwitchListTile(
              title: Text('Accept new orders'),
              value: true,
              onChanged: null,
            ),
            SwitchListTile(
              title: Text('Maintenance mode'),
              value: false,
              onChanged: null,
            ),
            SwitchListTile(
              title: Text('Email notifications'),
              value: true,
              onChanged: null,
            ),
          ],
        ),
      ),
    ],
  );
}

class StatusRow extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  const StatusRow(this.label, this.value, this.color, {super.key});
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text('$value%', style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
      const SizedBox(height: 6),
      LinearProgressIndicator(
        value: value / 100,
        minHeight: 8,
        color: color,
        backgroundColor: const Color(0xFFF0F2F4),
        borderRadius: BorderRadius.circular(8),
      ),
    ],
  );
}

class ChartPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = const Color(0xFFE8EAED)
      ..strokeWidth = 1;
    for (var i = 0; i < 5; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final line = Paint()
      ..color = const Color(0xFFFF5A00)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    final points = [0.35, 0.48, 0.42, 0.62, 0.55, 0.75, 0.68, 0.88];
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final x = size.width * i / (points.length - 1);
      final y = size.height - points[i] * size.height;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, line);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class ProviderDashboard extends StatefulWidget {
  const ProviderDashboard({super.key});
  @override
  State<ProviderDashboard> createState() => _ProviderDashboardState();
}

class _ProviderDashboardState extends State<ProviderDashboard> {
  int selected = 0;
  bool online = true;
  final List<Map<String, dynamic>> menu = [
    {'name': 'Hyderabadi Chicken Biryani', 'price': 299, 'available': true},
    {'name': 'Paneer 65', 'price': 249, 'available': true},
  ];

  @override
  Widget build(BuildContext context) {
    const labels = ['Overview', 'Orders', 'Menu', 'Analytics', 'Profile'];
    return PortalShell(
      title: labels[selected],
      labels: labels,
      selected: selected,
      onChanged: (value) => setState(() => selected = value),
      actions: [
        Switch(
          value: online,
          onChanged: (value) => setState(() => online = value),
        ),
        Text(
          online ? 'Open' : 'Closed',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: online ? const Color(0xFF16A34A) : Colors.red,
          ),
        ),
      ],
      body: buildBody(),
    );
  }

  Widget buildBody() {
    if (selected == 1) return buildOrders();
    if (selected == 2) return buildMenu();
    if (selected == 3) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text(
            'Sales analytics',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 16),
          Container(
            height: 300,
            color: Colors.white,
            padding: const EdgeInsets.all(16),
            child: CustomPaint(painter: ChartPainter()),
          ),
        ],
      );
    }
    if (selected == 4) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text(
            'Restaurant profile',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(20),
            color: Colors.white,
            child: const Column(
              children: [
                TextField(
                  decoration: InputDecoration(
                    labelText: 'Restaurant name',
                    border: OutlineInputBorder(),
                    hintText: 'Meghana Foods',
                  ),
                ),
                SizedBox(height: 16),
                TextField(
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'Description',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            providerMetric(
              'Todayâ€™s sales',
              'â‚¹12,840',
              Icons.currency_rupee,
              const Color(0xFF16A34A),
            ),
            providerMetric(
              'Orders',
              '42',
              Icons.receipt_long,
              const Color(0xFFFF5A00),
            ),
            providerMetric(
              'Avg. preparation',
              '24 min',
              Icons.timer,
              const Color(0xFF2563EB),
            ),
            providerMetric(
              'Rating',
              '4.6 â˜…',
              Icons.star,
              const Color(0xFFF59E0B),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(18),
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Live orders',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              for (var i = 0; i < 3; i++)
                Card(
                  child: ListTile(
                    title: Text('Order #ZK${10021 + i}'),
                    subtitle: Text(
                      [
                        'Chicken Biryani Ã— 1',
                        'Paneer 65 Ã— 2',
                        'Family combo Ã— 1',
                      ][i],
                    ),
                    trailing: ElevatedButton(
                      onPressed: () {},
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF5A00),
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Accept'),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget providerMetric(
    String label,
    String value,
    IconData icon,
    Color color,
  ) => SizedBox(
    width: 220,
    child: Container(
      padding: const EdgeInsets.all(18),
      color: Colors.white,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  label,
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  };

  Widget buildOrders() => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      Container(
        padding: const EdgeInsets.all(18),
        color: Colors.white,
        child: Column(
          children: List.generate(
            5,
            (i) => ListTile(
              leading: CircleAvatar(child: Text('${i + 1}')),
              title: Text('Order #ZK${10021 + i}'),
              subtitle: const Text('Preparing â€¢ ETA 18 min'),
              trailing: PopupMenuButton<String>(
                onSelected: (status) async {
                  await http.patch(Uri.parse('$apiBase/provider/orders/order_${10021 + i}/status'), headers: {'Content-Type':'application/json','x-portal-role':'provider'}, body: jsonEncode({'status': status == 'Completed' ? 'Delivered' : status}));
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Status updated: $status')));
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
                  children: [
                    Text('Update', style: TextStyle(color: Color(0xFFFF5A00))),
                    Icon(Icons.arrow_drop_down),
                  ],
                ),
              ),
            ),
          ),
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
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          ElevatedButton.icon(
            onPressed: () {
              final nameController = TextEditingController();
              final priceController = TextEditingController(text: '199');
              showDialog<void>(context: context, builder: (_) => AlertDialog(title: const Text('Add menu item'), content: Column(mainAxisSize: MainAxisSize.min, children: [TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Item name', border: OutlineInputBorder())), const SizedBox(height: 12), TextField(controller: priceController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price', border: OutlineInputBorder()))]), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')), ElevatedButton(onPressed: () {if (nameController.text.trim().isEmpty) return;setState(() => menu.add({'id':'m${DateTime.now().millisecondsSinceEpoch}','name':nameController.text.trim(),'price':num.tryParse(priceController.text)??199,'available':true,'veg':true,'description':''}));Navigator.pop(context);}, child: const Text('Add'))])).then((_) {});
            },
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
      Container(
        color: Colors.white,
        child: Column(
          children: [
            for (var i = 0; i < menu.length; i++)
              ListTile(
                title: Text(menu[i]['name']),
                subtitle: Text('â‚¹${menu[i]['price']}'),
                leading: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.restaurant),
                ),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Switch(value: menu[i]['available'], onChanged: (value) => setState(() => menu[i]['available'] = value)),
                  IconButton(tooltip: 'Edit item', onPressed: () {final nameController=TextEditingController(text:menu[i]['name']);final priceController=TextEditingController(text:'${menu[i]['price']}');showDialog<void>(context:context,builder:(_)=>AlertDialog(title:const Text('Edit menu item'),content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:nameController,decoration:const InputDecoration(labelText:'Item name',border:OutlineInputBorder())),const SizedBox(height:12),TextField(controller:priceController,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Price',border:OutlineInputBorder()))]),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Cancel')),ElevatedButton(onPressed:(){setState((){menu[i]['name']=nameController.text.trim();menu[i]['price']=num.tryParse(priceController.text)??menu[i]['price'];});Navigator.pop(context);},child:const Text('Save'))]));}, icon:const Icon(Icons.edit_outlined)),
                  IconButton(tooltip:'Delete item',onPressed:()async{final confirm=await showDialog<bool>(context:context,builder:(_)=>AlertDialog(title:const Text('Delete menu item'),content:Text('Delete ${menu[i]['name']}?'),actions:[TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('Cancel')),ElevatedButton(onPressed:()=>Navigator.pop(context,true),style:ElevatedButton.styleFrom(backgroundColor:Colors.red,foregroundColor:Colors.white),child:const Text('Delete'))]));if(confirm==true)setState(()=>menu.removeAt(i));},icon:const Icon(Icons.delete_outline,color:Colors.red)),
                ]),
              },
          ),
        ),
      ),
    ],
  );
}
