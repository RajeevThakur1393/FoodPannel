import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

const apiBase = 'http://localhost:3000/api';

class PortalTheme {
  static const navy = Color(0xFF111827);
  static const orange = Color(0xFFFF5A00);
  static const green = Color(0xFF16A34A);
  static const canvas = Color(0xFFF4F6F8);
}

class Api {
  static Future<dynamic> get(String path) async {
    final response = await http.get(Uri.parse('$apiBase$path'));
    return _decode(response);
  }

  static Future<dynamic> post(String path, Map<String, dynamic> body, {String? token}) async {
    final response = await http.post(Uri.parse('$apiBase$path'),
        headers: {'Content-Type': 'application/json', if (token != null) 'Authorization': 'Bearer $token'}, body: jsonEncode(body));
    return _decode(response);
  }

  static dynamic _decode(http.Response response) {
    final data = jsonDecode(response.body);
    if (response.statusCode >= 400) throw Exception(data['message'] ?? 'Request failed');
    return data;
  }
}

class ShellScaffold extends StatelessWidget {
  final String title;
  final List<String> items;
  final int selected;
  final ValueChanged<int> onSelected;
  final Widget body;
  final List<Widget>? actions;

  const ShellScaffold({super.key, required this.title, required this.items, required this.selected, required this.onSelected, required this.body, this.actions});

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 900;
    final nav = NavigationRail(
      backgroundColor: Colors.white,
      selectedIndex: selected,
      extended: !compact,
      minExtendedWidth: 210,
      leading: Padding(padding: const EdgeInsets.symmetric(vertical: 18), child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.restaurant_menu, color: PortalTheme.orange, size: 30), if (!compact) const SizedBox(width: 8), if (!compact) const Text('MY CANTEEN', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1))])),
      destinations: [for (var i = 0; i < items.length; i++) NavigationRailDestination(icon: Icon([Icons.dashboard_outlined, Icons.receipt_long_outlined, Icons.storefront_outlined, Icons.people_outline, Icons.campaign_outlined, Icons.settings_outlined][i % 6]), selectedIcon: Icon([Icons.dashboard, Icons.receipt_long, Icons.storefront, Icons.people, Icons.campaign, Icons.settings][i % 6]), label: Text(items[i]))],
      onDestinationSelected: onSelected,
    );
    return Scaffold(backgroundColor: PortalTheme.canvas, body: Row(children: [
      nav,
      const VerticalDivider(width: 1),
      Expanded(child: Column(children: [
        Container(height: 72, color: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 28), child: Row(children: [
          Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const Spacer(),
          ...actions ?? const <Widget>[],
          const SizedBox(width: 12),
          const CircleAvatar(backgroundColor: Color(0xFFFFE7D6), child: Icon(Icons.person, color: PortalTheme.orange)),
        ])),
        Expanded(child: body),
      ])),
    ]));
  }
}

class AdminDashboard extends StatefulWidget { const AdminDashboard({super.key}); @override State<AdminDashboard> createState() => _AdminDashboardState(); }
class _AdminDashboardState extends State<AdminDashboard> {
  int selected = 0;
  bool loading = true;
  dynamic stats;
  List orders = [];
  List restaurants = [];

  @override void initState(){super.initState(); _load();}
  Future<void> _load() async { setState(()=>loading=true); try { stats=await Api.get('/admin/stats'); orders=await Api.get('/admin/orders'); restaurants=await Api.get('/restaurants'); } catch (_) { stats={'orders':128,'revenue':48690,'restaurants':4,'customers':842}; orders=[]; restaurants=[]; } setState(()=>loading=false); }

  @override Widget build(BuildContext context) {
    final titles=['Overview','Orders','Restaurants','Customers','Promotions','Settings'];
    return ShellScaffold(title: titles[selected], items: titles, selected:selected, onSelected:(i)=>setState(()=>selected=i), actions:[IconButton(onPressed:_load,icon:const Icon(Icons.refresh)),Container(padding:const EdgeInsets.symmetric(horizontal:12,vertical:8),decoration:BoxDecoration(color:const Color(0xFFEFFAF3),borderRadius:BorderRadius.circular(20)),child:const Row(mainAxisSize:MainAxisSize.min,children:[CircleAvatar(radius:4,backgroundColor:PortalTheme.green),SizedBox(width:7),Text('Live',style:TextStyle(color:PortalTheme.green,fontWeight:FontWeight.w700))]))],body:loading?const Center(child:CircularProgressIndicator()):_buildBody());
  }

  Widget _buildBody(){
    if(selected==1)return _ordersTable();
    if(selected==2)return _restaurantGrid();
    if(selected==3)return _simpleTable('Customer directory',['Name','Email','Orders','Spent'],[['Arjun Mehta','arjun@email.com','12','â‚¹8,420'],['Priya Shah','priya@email.com','8','â‚¹5,210'],['Kabir Khan','kabir@email.com','5','â‚¹3,180']]);
    if(selected==4)return _promotions();
    if(selected==5)return _settings();
    return RefreshIndicator(onRefresh:_load,child:ListView(padding:const EdgeInsets.all(24),children:[Row(children:[Expanded(child:_metric('Total revenue','â‚¹${stats['revenue']}',Icons.currency_rupee,const Color(0xFFEFFAF3),PortalTheme.green)),const SizedBox(width:16),Expanded(child:_metric('Orders',stats['orders'].toString(),Icons.receipt_long,const Color(0xFFFFEDE6),PortalTheme.orange)),const SizedBox(width:16),Expanded(child:_metric('Restaurants',stats['restaurants'].toString(),Icons.storefront,const Color(0xFFE8F0FF),const Color(0xFF2563EB)),const SizedBox(width:16),Expanded(child:_metric('Customers',stats['customers'].toString(),Icons.people,const Color(0xFFF1E8FF),const Color(0xFF7C3AED)))]),const SizedBox(height:20),Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(flex:3,child:_card('Revenue overview',SizedBox(height:260,child:_chart()))),const SizedBox(width:16),Expanded(child:_card('Order status',SizedBox(height:260,child:_statusBreakdown())))]) ,const SizedBox(height:16),_card('Recent orders',SizedBox(height:260,child:_orderList(orders.take(8).toList()))) ]));
  }

  Widget _metric(String label,String value,IconData icon,Color bg,Color color)=>Container(padding:const EdgeInsets.all18,decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(14)),child:Row(children:[Container(width:48,height:48,decoration:BoxDecoration(color:bg,borderRadius:BorderRadius.circular(12)),child:Icon(icon,color:color)),const SizedBox(width:14),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(value,style:const TextStyle(fontSize:24,fontWeight:FontWeight.w800)),Text(label,style:const TextStyle(color:Colors.black54))]))]));
  Widget _card(String title,Widget child)=>Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(14)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:const TextStyle(fontSize:16,fontWeight:FontWeight.w800)),const SizedBox(height:14),child]));
  Widget _chart()=>CustomPaint(painter:_ChartPainter());
  Widget _statusBreakdown()=>Column(mainAxisAlignment:MainAxisAlignment.spaceEvenly,children:[_progress('Delivered',78,PortalTheme.green),_progress('Preparing',14,const Color(0xFFF59E0B)),_progress('On the way',8,const Color(0xFF2563EB))]);
  Widget _progress(String label,int value,Color color)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text(label),Text('$value%',style:const TextStyle(fontWeight:FontWeight.bold))]),const SizedBox(height:6),LinearProgressIndicator(value:value/100,minHeight:8,color:color,borderRadius:BorderRadius.circular(8),backgroundColor:const Color(0xFFF0F2F4))]);
  Widget _ordersTable()=>ListView(padding:const EdgeInsets.all24,children:[_card('All orders',SizedBox(height:520,child:_orderList(orders)))]);
  Widget _orderList(List list){if(list.isEmpty)return const Center(child:Text('No orders yet'));return ListView.separated(itemCount:list.length,separatorBuilder:(_,_)=>const Divider(height:1),itemBuilder:(context,i){final o=list[i];return ListTile(leading:CircleAvatar(backgroundColor:const Color(0xFFFFE8DA),child:Text('#${i+1}',style:const TextStyle(color:PortalTheme.orange,fontSize:11))),title:Text(o['restaurantName']??'Restaurant'),subtitle:Text('${o['items']?.length??1} items â€¢ ${o['status']??'Confirmed'}'),trailing:Text('â‚¹${o['total']??o['subtotal']??0}',style:const TextStyle(fontWeight:FontWeight.w800)));});}
  Widget _restaurantGrid()=>GridView.builder(padding:const EdgeInsets.all24,gridDelegate:const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent:280,mainAxisExtent:190,crossAxisSpacing:16,mainAxisSpacing:16),itemCount:restaurants.length,itemBuilder:(context,i){final r=restaurants[i];return Container(decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular14),padding:const EdgeInsets.all14,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Container(height:86,decoration:BoxDecoration(borderRadius:BorderRadius.circular10,color:Colors.orange.shade50,image:DecorationImage(image:NetworkImage(r['image']??''),fit:BoxFit.cover)),),const SizedBox(height:10),Text(r['name']??'',style:const TextStyle(fontWeight:FontWeight.w800)),Text('${r['rating']} â€¢ ${r['deliveryTime']}',style:const TextStyle(color:Colors.black54,fontSize:12))]));});}
  Widget _simpleTable(String title,List<String> headers,List<List<String>> rows)=>ListView(padding:const EdgeInsets.all24,children:[_card(title,SingleChildScrollView(scrollDirection:Axis.horizontal,child:DataTable(columns:headers.map((h)=>DataColumn(label:Text(h))).toList(),rows:rows.map((r)=>DataRow(cells:r.map((c)=>DataCell(Text(c))).toList())).toList())))]);
  Widget _promotions()=>ListView(padding:const EdgeInsets.all24,children:[_card('Active promotions',Column(children:[ListTile(title:const Text('My Canteen Feast'),subtitle:const Text('20% OFF â€¢ Valid until 31 Dec'),trailing:Switch(value:true,onChanged:(v)=>setState((){}))),ListTile(title:const Text('FREE DELIVERY'),subtitle:const Text('Orders above â‚¹299'),trailing:Switch(value:true,onChanged:(v)=>setState((){})))]))]);
  Widget _settings()=>ListView(padding:const EdgeInsets.all24,children:[_card('Platform settings',const Column(children:[SwitchListTile(title:Text('Accept new orders'),value:true,onChanged:null),SwitchListTile(title:Text('Maintenance mode'),value:false,onChanged:null),SwitchListTile(title:Text('Email notifications'),value:true,onChanged:null)]))]);
}

class _ChartPainter extends CustomPainter { @override void paint(Canvas canvas,Size size){final grid=Paint()..color=const Color(0xFFE8EAED)..strokeWidth=1;for(var i=0;i<5;i++){final y=size.height*i/4;canvas.drawLine(Offset(0,y),Offset(size.width,y),grid);}final paint=Paint()..color=PortalTheme.orange..strokeWidth=3..style=PaintingStyle.stroke..strokeCap=StrokeCap.round;final points=[.35,.48,.42,.62,.55,.75,.68,.88];final path=Path();for(var i=0;i<points.length;i++){final x=size.width*i/(points.length-1);final y=size.height-(points[i]*size.height);if(i==0) {
  path.moveTo(x,y);
} else {
  path.lineTo(x,y);
}}canvas.drawPath(path,paint);} @override bool shouldRepaint(covariant CustomPainter oldDelegate)=>false; }

class ProviderDashboard extends StatefulWidget { const ProviderDashboard({super.key}); @override State<ProviderDashboard> createState()=>_ProviderDashboardState(); }
class _ProviderDashboardState extends State<ProviderDashboard>{int selected=0; bool online=true; List menu=[{'name':'Hyderabadi Chicken Biryani','price':299,'available':true,'veg':false},{'name':'Paneer 65','price':249,'available':true,'veg':true}];final titles=['Overview','Orders','Menu','Analytics','Restaurant profile'];
  @override Widget build(BuildContext context)=>ShellScaffold(title:titles[selected],items:titles,selected:selected,onSelected:(i)=>setState(()=>selected=i),actions:[Switch(value:online,onChanged:(v)=>setState(()=>online=v)),Text(online?'Open':'Closed',style:TextStyle(fontWeight:FontWeight.w800,color:online?PortalTheme.green:Colors.red))],body:_body());
  Widget _body(){if(selected==1)return _providerOrders();if(selected==2)return _menu();if(selected==3)return ListView(padding:const EdgeInsets.all24,children:[const Text('Sales analytics',style:TextStyle(fontSize:22,fontWeight:FontWeight.w800)),const SizedBox(height:16),Container(height:300,color:Colors.white,child:CustomPaint(painter:_ChartPainter()))]);if(selected==4)return ListView(padding:const EdgeInsets.all24,children:[const Text('Restaurant profile',style:TextStyle(fontSize:22,fontWeight:FontWeight.w800)),const SizedBox(height:16),Container(padding:const EdgeInsets.all20,color:Colors.white,child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[TextField(decoration:InputDecoration(labelText:'Restaurant name',border:OutlineInputBorder(),hintText:'Meghana Foods')),SizedBox(height:16),TextField(maxLines:3,decoration:InputDecoration(labelText:'Description',border:OutlineInputBorder()))]))]);return RefreshIndicator(onRefresh:()async{await Future<void>.delayed(const Duration(milliseconds:300));},child:ListView(padding:const EdgeInsets.all24,children:[Wrap(spacing:16,runSpacing:16,children:[_providerMetric('Todayâ€™s sales','â‚¹12,840',Icons.currency_rupee,PortalTheme.green),_providerMetric('Orders','42',Icons.receipt_long,PortalTheme.orange),_providerMetric('Avg. preparation','24 min',Icons.timer,const Color(0xFF2563EB)),_providerMetric('Rating','4.6 â˜…',Icons.star,const Color(0xFFF59E0B))]),const SizedBox(height:20),Container(padding:const EdgeInsets.all18,color:Colors.white,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Live orders',style:TextStyle(fontSize:18,fontWeight:FontWeight.w800)),const SizedBox(height:12),...List.generate(3,(i)=>Card(child:ListTile(title:Text('Order #ZK${10021+i}'),subtitle:Text(['Chicken Biryani Ã— 1','Paneer 65 Ã— 2','Family combo Ã— 1'][i]),trailing:ElevatedButton(onPressed:(){},style:ElevatedButton.styleFrom(backgroundColor:PortalTheme.orange),child:const Text('Accept',style:TextStyle(color:Colors.white)))))]))]));}
  Widget _providerMetric(String label,String value,IconData icon,Color color)=>SizedBox(width:220,child:Container(padding:const EdgeInsets.all18,color:Colors.white,child:Row(children:[Container(width:42,height:42,decoration:BoxDecoration(color:color.withValues(alpha:.12),borderRadius:BorderRadius.circular10),child:Icon(icon,color:color)),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(value,style:const TextStyle(fontSize:20,fontWeight:FontWeight.w800)),Text(label,style:const TextStyle(fontSize:12,color:Colors.black54))]))])));
  Widget _providerOrders()=>ListView(padding:const EdgeInsets.all24,children:[Container(padding:const EdgeInsets.all18,color:Colors.white,child:Column(children:List.generate(5,(i)=>ListTile(leading:CircleAvatar(child:Text('${i+1}')),title:Text('Order #ZK${10021+i}'),subtitle:const Text('Preparing â€¢ ETA 18 min'),trailing:PopupMenuButton<String>(itemBuilder:(context)=>const[PopupMenuItem(value:'Preparing',child:Text('Preparing')),PopupMenuItem(value:'Ready',child:Text('Ready for pickup')),PopupMenuItem(value:'Completed',child:Text('Completed'))],child:const Row(mainAxisSize:MainAxisSize.min,children:[Text('Update',style:TextStyle(color:PortalTheme.orange)),Icon(Icons.arrow_drop_down)])))))]))]);
  Widget _menu()=>ListView(padding:const EdgeInsets.all24,children:[Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('Menu items',style:TextStyle(fontSize:22,fontWeight:FontWeight.w800)),ElevatedButton.icon(onPressed:(){},icon:const Icon(Icons.add),style:ElevatedButton.styleFrom(backgroundColor:PortalTheme.orange),label:const Text('Add item',style:TextStyle(color:Colors.white)))]),const SizedBox(height:16),Container(color:Colors.white,child:Column(children:[for(var i=0;i<menu.length;i++)ListTile(title:Text(menu[i]['name']),subtitle:Text('â‚¹${menu[i]['price']}'),leading:Container(width:48,height:48,decoration:BoxDecoration(color:Colors.orange.shade50,borderRadius:BorderRadius.circular10),child:const Icon(Icons.restaurant)),trailing:Switch(value:menu[i]['available'],onChanged:(v)=>setState(()=>menu[i]['available']=v)))]))]);
}
