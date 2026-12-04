import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

const String apiBase = 'http://localhost:3000/api';

class ZiykaAppV2 extends StatelessWidget {
  const ZiykaAppV2({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'My Canteen',
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFFF5A00)),
          scaffoldBackgroundColor: const Color(0xFFF7F8FA),
        ),
        home: const CustomerShell(),
      );
}

class Store {
  static String? token;
  static Map<String, dynamic>? user;
  static final Map<String, CartItem> cart = {};
  static num get subtotal =>
      cart.values.fold(0, (sum, item) => sum + item.price * item.quantity);
}

class CartItem {
  final String id;
  final String name;
  final String restaurantId;
  final String restaurantName;
  final num price;
  int quantity;

  CartItem({required this.id, required this.name, required this.restaurantId,
      required this.restaurantName, required this.price, this.quantity = 1});
}

Future<dynamic> getApi(String path, {bool auth = false}) async {
  final response = await http.get(Uri.parse('$apiBase$path'), headers: {
    if (auth && Store.token != null) 'Authorization': 'Bearer ${Store.token}',
  });
  final data = jsonDecode(response.body);
  if (response.statusCode >= 400) throw Exception(data['message'] ?? 'Request failed');
  return data;
}

Future<dynamic> postApi(String path, Map<String, dynamic> body, {bool auth = false}) async {
  final response = await http.post(Uri.parse('$apiBase$path'),
      headers: {'Content-Type': 'application/json', if (auth && Store.token != null) 'Authorization': 'Bearer ${Store.token}'},
      body: jsonEncode(body));
  final data = jsonDecode(response.body);
  if (response.statusCode >= 400) throw Exception(data['message'] ?? 'Request failed');
  return data;
}

class CustomerShell extends StatefulWidget {
  const CustomerShell({super.key});
  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  int selected = 0;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final pages = [const HomePage(), const SearchPage(), const OrdersPage(), const ProfilePage()];
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 74,
        backgroundColor: Colors.white,
        elevation: 0,
        title: Row(children: [
          const Text('MY CANTEEN', style: TextStyle(color: Color(0xFFFF5A00), fontSize: 24, fontWeight: FontWeight.w900)),
          if (wide) const SizedBox(width: 24),
          if (wide) const Expanded(child: Row(children: [Icon(Icons.location_on, color: Color(0xFFFF5A00)), SizedBox(width: 6), Text('MG Road, Bengaluru', style: TextStyle(fontSize: 14))])),
          if (wide) TextButton(onPressed: () {}, child: const Text('Help')),
        ]),
      ),
      body: pages[selected],
      bottomNavigationBar: wide ? null : NavigationBar(
        selectedIndex: selected,
        onDestinationSelected: (value) => setState(() => selected = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'Orders'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
      floatingActionButton: Store.cart.isEmpty ? null : FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CartPage())).then((_) => setState(() {})),
        backgroundColor: const Color(0xFF1BA672),
        icon: const Icon(Icons.shopping_bag_outlined, color: Colors.white),
        label: Text('${Store.cart.length} items â€¢ â‚¹${Store.subtotal.toStringAsFixed(0)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
      ),
    );
  }
}

class HomePage extends StatefulWidget { const HomePage({super.key}); @override State<HomePage> createState() => _HomePageState(); }
class _HomePageState extends State<HomePage> {
  List restaurants = [];
  bool loading = true;
  @override void initState(){super.initState();load();}
  Future<void> load() async { try { restaurants = await getApi('/restaurants'); } catch (_) { restaurants = []; } if(mounted)setState(()=>loading=false); }

  @override Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return RefreshIndicator(onRefresh: load, child: ListView(padding: EdgeInsets.symmetric(horizontal: wide ? 48 : 16, vertical: 20), children: [
      Container(height: 180,padding: const EdgeInsets.all(28),decoration: BoxDecoration(gradient: const LinearGradient(colors:[Color(0xFFFF5A00),Color(0xFFFF922B)]),borderRadius: BorderRadius.circular(18)),child: const Row(children:[Expanded(child:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Cravings deserve speed.',style:TextStyle(color:Colors.white,fontSize:30,fontWeight:FontWeight.w900)),SizedBox(height:8),Text('Extra 20% OFF on your favourite meals',style:TextStyle(color:Colors.white))])),Icon(Icons.delivery_dining,color:Colors.white,size:90)])),
      const SizedBox(height:24),
      const Text('Whatâ€™s on your mind?',style:TextStyle(fontSize:21,fontWeight:FontWeight.w900)),
      const SizedBox(height:12),
      SizedBox(height:110,child:ListView(scrollDirection:Axis.horizontal,children:[for(final name in ['Biryani','Pizza','Burger','Healthy','Chinese','Dessert'])Cuisine(name)])),
      const SizedBox(height:24),
      const Text('Top restaurants near you',style:TextStyle(fontSize:21,fontWeight:FontWeight.w900)),
      const SizedBox(height:12),
      if(loading)const Padding(padding:EdgeInsets.all(40),child:Center(child:CircularProgressIndicator())) else if(restaurants.isEmpty)const Padding(padding:EdgeInsets.all(40),child:Center(child:Text('Could not load restaurants'))) else LayoutBuilder(builder:(context,constraints){final columns=constraints.maxWidth>=1000?3:constraints.maxWidth>=650?2:1;return GridView.builder(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),gridDelegate:SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:columns,mainAxisExtent:290,crossAxisSpacing:16,mainAxisSpacing:16),itemCount:restaurants.length,itemBuilder:(context,index)=>RestaurantCard(restaurants[index]));}),
    ]));
  }
}

class Cuisine extends StatelessWidget { final String name; const Cuisine(this.name,{super.key}); @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.only(right:16),child:SizedBox(width:78,child:Column(children:[CircleAvatar(radius:39,backgroundColor:Colors.orange.shade100,child:Icon([Icons.rice_bowl,Icons.local_pizza,Icons.lunch_dining,Icons.eco,Icons.ramen_dining,Icons.cake][['Biryani','Pizza','Burger','Healthy','Chinese','Dessert'].indexOf(name)],color:const Color(0xFFFF5A00),size:36)),const SizedBox(height:8),Text(name,style:const TextStyle(fontWeight:FontWeight.w700))]))); }

class RestaurantCard extends StatelessWidget { final Map restaurant; const RestaurantCard(this.restaurant,{super.key}); @override Widget build(BuildContext context)=>Card(clipBehavior:Clip.antiAlias,child:InkWell(onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>RestaurantPage(restaurant))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[SizedBox(height:170,width:double.infinity,child:Image.network(restaurant['image']??'',fit:BoxFit.cover,errorBuilder:(_,_,_)=>Container(color:Colors.orange.shade50,child:const Icon(Icons.restaurant,size:64,color:Color(0xFFFF5A00))))),Expanded(child:Padding(padding:const EdgeInsets.all12,child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(restaurant['name'],style:const TextStyle(fontSize:17,fontWeight:FontWeight.w900)),const SizedBox(height:3),Text((restaurant['cuisine'] as List).join(', '),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.black54,fontSize:12))])),Container(padding:const EdgeInsets.symmetric(horizontal:7,vertical:4),decoration:BoxDecoration(color:Colors.green,borderRadius:BorderRadius.circular(10)),child:Text('â˜… ${restaurant['rating']}',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w800))),const SizedBox(width:8),Text('${restaurant['deliveryTime']}\nâ‚¹${restaurant['costForTwo']} for two',textAlign:TextAlign.right,style:const TextStyle(fontSize:11,color:Colors.black54))])))]))); }

class RestaurantPage extends StatefulWidget { final Map restaurant; const RestaurantPage(this.restaurant,{super.key}); @override State<RestaurantPage> createState()=>_RestaurantPageState(); }
class _RestaurantPageState extends State<RestaurantPage>{bool vegOnly=false;@override Widget build(BuildContext context){final r=widget.restaurant;var menu=(r['menu'] as List<dynamic>? ?? []);if(vegOnly)menu=menu.where((item)=>item['veg']==true).toList();return Scaffold(appBar:AppBar(title:Text(r['name'])),body:ListView(padding:const EdgeInsets.all20,children:[Container(padding:const EdgeInsets.all18,decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(14)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(r['name'],style:const TextStyle(fontSize:25,fontWeight:FontWeight.w900)),Text((r['cuisine'] as List).join(' â€¢ ')),const SizedBox(height:10),Row(children:[Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:5),color:Colors.green,child:Text('â˜… ${r['rating']}',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w800))),const SizedBox(width:12),Text('${r['deliveryTime']} â€¢ â‚¹${r['costForTwo']} for two')])])),const SizedBox(height:16),Row(children:[const Text('Recommended',style:TextStyle(fontSize:20,fontWeight:FontWeight.w900)),const Spacer(),FilterChip(label:const Text('Pure veg'),selected:vegOnly,onSelected:(value)=>setState(()=>vegOnly=value))]),for(final item in menu)_menuItem(item,r)]));}
Widget _menuItem(Map item,Map r)=>Card(margin:const EdgeInsets.only(bottom:12),child:Padding(padding:const EdgeInsets.all14,child:Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(item['veg']==true?'â— VEG':'â— NON-VEG',style:TextStyle(color:item['veg']==true?Colors.green:Colors.red,fontSize:10,fontWeight:FontWeight.w900)),const SizedBox(height:7),Text(item['name'],style:const TextStyle(fontSize:17,fontWeight:FontWeight.w800)),Text('â‚¹${item['price']}'),Text(item['description']??'',style:const TextStyle(color:Colors.black54))])),const SizedBox(width:12),Column(children:[Container(width:110,height:88,decoration:BoxDecoration(color:Colors.orange.shade50,borderRadius:BorderRadius.circular(12)),child:const Icon(Icons.restaurant,color:Color(0xFFFF5A00),size:42)),const SizedBox(height:8),OutlinedButton(onPressed:(){setState(()=>Store.cart.containsKey(item['id'])?Store.cart[item['id']]!.quantity++:Store.cart[item['id']]=CartItem(id:item['id'],name:item['name'],restaurantId:r['id']??r['_id']??'',restaurantName:r['name'],price:item['price']));ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Added to cart'),duration:Duration(milliseconds:600)));},child:const Text('ADD',style:TextStyle(color:Colors.green,fontWeight:FontWeight.w900)))])])));}}

class SearchPage extends StatefulWidget{const SearchPage({super.key});@override State<SearchPage>createState()=>_SearchPageState();}
class _SearchPageState extends State<SearchPage>{String query='';List results=[];bool loading=false;Future<void>search(String value)async{setState(()=>query=value);if(value.isEmpty){setState(()=>results=[]);return;}setState(()=>loading=true);try{results=await getApi('/restaurants/search/dishes?q=${Uri.encodeComponent(value)}');}catch(_){results=[];}if(mounted)setState(()=>loading=false);}@override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all24,children:[TextField(onChanged:search,decoration:InputDecoration(hintText:'Search restaurants and dishes',prefixIcon:const Icon(Icons.search),filled:true,fillColor:Colors.white,border:OutlineInputBorder(borderRadius:BorderRadius.circular(12),borderSide:BorderSide.none))),const SizedBox(height:20),if(query.isEmpty)const Text('Popular: Biryani â€¢ Pizza â€¢ Burger â€¢ Healthy')else if(loading)const Center(child:CircularProgressIndicator())else if(results.isEmpty)const Center(child:Text('No dishes found'))else for(final item in results)Card(child:ListTile(title:Text(item['name']),subtitle:Text('${item['restaurantName']} â€¢ â‚¹${item['price']}'),trailing:const Icon(Icons.arrow_forward_ios,size:16))) ]);}

class CartPage extends StatefulWidget{const CartPage({super.key});@override State<CartPage>createState()=>_CartPageState();}
class _CartPageState extends State<CartPage>{String coupon='';num couponDiscount=0;bool freeDelivery=false;String payment='UPI';String address='MG Road, Bengaluru';Future<void>applyCoupon()async{try{final data=await postApi('/coupon/validate',{'code':coupon,'subtotal':Store.subtotal});setState(()=>couponDiscount=data['discount']??0);setState(()=>freeDelivery=data['freeDelivery']==true);if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Applied: ${data['title']}')));}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}}Future<void>place()async{if(Store.token==null){Navigator.push(context,MaterialPageRoute(builder:(_)=>const LoginPage()));return;}try{final subtotal=Store.subtotal;final fee=freeDelivery||subtotal>=299?0:29;final total=subtotal-couponDiscount+fee;final first=Store.cart.values.first;await postApi('/payment/create-order',{'amount':total,'method':payment},auth:true);final response=await http.post(Uri.parse('$apiBase/orders'),headers:{'Content-Type':'application/json','Authorization':'Bearer ${Store.token}'},body:jsonEncode({'restaurantId':first.restaurantId,'restaurantName':first.restaurantName,'items':Store.cart.values.map((item)=>{'id':item.id,'name':item.name,'price':item.price,'quantity':item.quantity}).toList(),'address':{'label':'Home','line1':address,'city':'Bengaluru','pincode':'560001'},'coupon':coupon,'discount':couponDiscount,'paymentMethod':payment}));if(response.statusCode>=400)throw Exception(jsonDecode(response.body)['message']);if(!mounted)return;Store.cart.clear();Navigator.pushReplacement(context,MaterialPageRoute(builder:(_)=>const OrderPlacedPage()));}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}}@override Widget build(BuildContext context){if(Store.cart.isEmpty)return const Scaffold(body:Center(child:Text('Your cart is empty')));final subtotal=Store.subtotal;final fee=freeDelivery||subtotal>=299?0:29;final total=subtotal-couponDiscount+fee;return Scaffold(appBar:AppBar(title:const Text('Secure checkout')),body:ListView(padding:const EdgeInsets.all20,children:[Card(child:ListTile(leading:const Icon(Icons.location_on,color:Color(0xFFFF5A00)),title:const Text('Delivery address'),subtitle:DropdownButtonHideUnderline(child:DropdownButton<String>(value:address,items:['MG Road, Bengaluru','Koramangala, Bengaluru','Indiranagar, Bengaluru'].map((value)=>DropdownMenuItem(value:value,child:Text(value))).toList(),onChanged:(value)=>setState(()=>address=value??address))))),Card(child:Padding(padding:const EdgeInsets.all16,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Apply coupon',style:TextStyle(fontWeight:FontWeight.w900,fontSize:17)),const SizedBox(height:10),Row(children:[Expanded(child:TextField(onChanged:(value)=>coupon=value,decoration:const InputDecoration(hintText:'MY CANTEENWELCOME',border:OutlineInputBorder()))),const SizedBox(width:10),ElevatedButton(onPressed:applyCoupon,child:const Text('Apply'))])])),Card(child:Padding(padding:const EdgeInsets.all16,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Payment',style:TextStyle(fontWeight:FontWeight.w900,fontSize:17)),RadioListTile(value:'UPI',groupValue:payment,onChanged:(value)=>setState(()=>payment=value??payment),title:const Text('UPI')),RadioListTile(value:'Card',groupValue:payment,onChanged:(value)=>setState(()=>payment=value??payment),title:const Text('Credit / debit card')),RadioListTile(value:'COD',groupValue:payment,onChanged:(value)=>setState(()=>payment=value??payment),title:const Text('Cash on delivery'))])),Card(child:Padding(padding:const EdgeInsets.all16,child:Column(children:[for(final item in Store.cart.values)ListTile(title:Text(item.name),subtitle:Text('â‚¹${item.price}'),trailing:Row(mainAxisSize:MainAxisSize.min,children:[IconButton(onPressed:()=>setState(()=>item.quantity>1?item.quantity--:Store.cart.remove(item.id)),icon:const Icon(Icons.remove)),Text('${item.quantity}'),IconButton(onPressed:()=>setState(()=>item.quantity++),icon:const Icon(Icons.add))])),const Divider(),bill('Item total',subtotal),if(couponDiscount>0)bill('Coupon discount',-couponDiscount),bill('Delivery fee',fee),bill('To pay',total,bold:true)]))),ElevatedButton(onPressed:place,style:ElevatedButton.styleFrom(backgroundColor:const Color(0xFFFF5A00),foregroundColor:Colors.white,minimumSize:const Size.fromHeight(54)),child:Text('Place order â€¢ â‚¹${total.toStringAsFixed(0)}',style:const TextStyle(fontWeight:FontWeight.w900,fontSize:16))) ]));}Widget bill(String label,num value,{bool bold=false})=>Padding(padding:const EdgeInsets.symmetric(vertical:5),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text(label,style:TextStyle(fontWeight:bold?FontWeight.w900:FontWeight.normal)),Text(value<0?'âˆ’â‚¹${(-value).toStringAsFixed(0)}':value==0?'FREE':'â‚¹${value.toStringAsFixed(0)}',style:TextStyle(fontWeight:bold?FontWeight.w900:FontWeight.normal))]));}

class LoginPage extends StatefulWidget{const LoginPage({super.key});@override State<LoginPage>createState()=>_LoginPageState();}
class _LoginPageState extends State<LoginPage>{final email=TextEditingController(text:'demo@ziyka.com');final password=TextEditingController(text:'123456');bool loading=false;Future<void>login()async{setState(()=>loading=true);try{final response=await http.post(Uri.parse('$apiBase/auth/login'),headers:{'Content-Type':'application/json'},body:jsonEncode({'email':email.text,'password':password.text}));final data=jsonDecode(response.body);if(response.statusCode>=400)throw Exception(data['message']);Store.token=data['token'];Store.user=data['user'];if(mounted)Navigator.pop(context);}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}finally{if(mounted)setState(()=>loading=false);}}@override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Login')),body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:420),child:Padding(padding:const EdgeInsets.all24,child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[const Icon(Icons.delivery_dining,color:Color(0xFFFF5A00),size:72),const SizedBox(height:16),const Text('Login to My Canteen',style:TextStyle(fontSize:27,fontWeight:FontWeight.w900)),const SizedBox(height:20),TextField(controller:email,decoration:const InputDecoration(labelText:'Email',border:OutlineInputBorder(),prefixIcon:Icon(Icons.email_outlined))),const SizedBox(height:12),TextField(controller:password,obscureText:true,decoration:const InputDecoration(labelText:'Password',border:OutlineInputBorder(),prefixIcon:Icon(Icons.lock_outline))),const SizedBox(height:18),SizedBox(width:double.infinity,height:52,child:ElevatedButton(onPressed:loading?null:login,style:ElevatedButton.styleFrom(backgroundColor:const Color(0xFFFF5A00),foregroundColor:Colors.white),child:loading?const CircularProgressIndicator(color:Colors.white):const Text('Continue',style:TextStyle(fontWeight:FontWeight.w900))))])))));}

class OrderPlacedPage extends StatelessWidget{const OrderPlacedPage({super.key});@override Widget build(BuildContext context)=>Scaffold(body:Center(child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.check_circle,color:Color(0xFF16A34A),size:92),const SizedBox(height:16),const Text('Order confirmed!',style:TextStyle(fontSize:28,fontWeight:FontWeight.w900)),const SizedBox(height:8),const Text('Your food is being prepared'),const SizedBox(height:24),ElevatedButton(onPressed:()=>Navigator.pop(context),child:const Text('Track order'))])));}

class OrdersPage extends StatefulWidget{const OrdersPage({super.key});@override State<OrdersPage>createState()=>_OrdersPageState();}
class _OrdersPageState extends State<OrdersPage>{@override Widget build(BuildContext context){if(Store.token==null)return const Center(child:Text('Login to view your orders'));return FutureBuilder<List>(future:getApi('/orders',auth:true).then((value)=>List<dynamic>.from(value)),builder:(context,snapshot){if(snapshot.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());if(snapshot.hasError)return Center(child:Text('${snapshot.error}'));if(snapshot.data?.isEmpty!=false)return const Center(child:Text('No orders yet'));return ListView(padding:const EdgeInsets.all20,children:[for(final order in snapshot.data!)Card(child:ExpansionTile(title:Text(order['restaurantName']??'Restaurant'),subtitle:Text('${order['status']} â€¢ â‚¹${order['total']}'),children:[for(final item in (order['items'] as List? ?? []))ListTile(title:Text(item['name']),trailing:Text('Ã—${item['quantity']}')),Padding(padding:const EdgeInsets.all12,child:Row(children:[Expanded(child:OutlinedButton(onPressed:()=>cancelOrder(order['id']),child:const Text('Cancel'))),const SizedBox(width:10),Expanded(child:ElevatedButton(onPressed:()=>reorder(order['id']),child:const Text('Reorder')))])),ListTile(title:const Text('Order tracking'),subtitle:Text('Live status: ${order['status']}'))]))]);});}Future<void>cancelOrder(String id)async{try{await postApi('/orders/$id/cancel',{},auth:true);if(mounted)setState((){});}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}}Future<void>reorder(String id)async{try{await postApi('/orders/$id/reorder',{},auth:true);if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Order placed again')));}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}}}

class ProfilePage extends StatelessWidget{const ProfilePage({super.key});@override Widget build(BuildContext context){if(Store.user==null)return Center(child:ElevatedButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const LoginPage())),child:const Text('Login / Signup')));return ListView(padding:const EdgeInsets.all20,children:[const CircleAvatar(radius:38,child:Icon(Icons.person,size:44)),const SizedBox(height:12),Text(Store.user!['name']??'',style:const TextStyle(fontSize:24,fontWeight:FontWeight.w900)),Text(Store.user!['email']??''),const Divider(height:30),const ListTile(leading:Icon(Icons.location_on),title:Text('Saved addresses'),subtitle:Text('MG Road, Bengaluru'),trailing:Icon(Icons.chevron_right)),const ListTile(leading:Icon(Icons.favorite),title:Text('Favorites'),trailing:Icon(Icons.chevron_right)),const ListTile(leading:Icon(Icons.payments),title:Text('Payment methods'),trailing:Icon(Icons.chevron_right)),ListTile(leading:const Icon(Icons.logout),title:const Text('Logout'),onTap:(){Store.token=null;Store.user=null;},trailing:const Icon(Icons.chevron_right))]);}}
