require('dotenv').config();
const express = require('express');
const cors = require('cors');
const morgan = require('morgan');
const jwt = require('jsonwebtoken');
const bcrypt = require('bcryptjs');
const mongoose = require('mongoose');
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const restaurants = require('./seed');
const { User, Restaurant, Order } = require('./models');
const { coordinates, normalizeDeliverySettings, deliveryError } = require('./delivery');

const app = express();
app.use(cors()); app.use(express.json({ limit: '5mb' })); app.use(morgan('dev'));
app.use('/uploads',express.static(path.join(__dirname,'uploads'),{maxAge:'7d',immutable:true}));
const PORT = process.env.PORT || 3000;
const isProduction = process.env.NODE_ENV === 'production';
const JWT_SECRET = process.env.JWT_SECRET || (isProduction ? '' : 'ziyka-dev-secret');
const ADMIN_EMAIL = isProduction ? (process.env.ADMIN_EMAIL || '').trim().toLowerCase() : 'admin@ziyka.com';
const ADMIN_PASSWORD = isProduction ? (process.env.ADMIN_PASSWORD || '') : 'admin123';
if (isProduction && (!process.env.MONGO_URI || JWT_SECRET.length < 32 || new Set(JWT_SECRET).size < 12 || !ADMIN_EMAIL || ADMIN_PASSWORD.length < 12 || ADMIN_PASSWORD === 'admin123')) {
  console.error('Production requires MONGO_URI, a strong JWT_SECRET of at least 32 characters, ADMIN_EMAIL, and an ADMIN_PASSWORD of at least 12 characters.');
  process.exit(1);
}
const adminPasswordHash = bcrypt.hashSync(ADMIN_PASSWORD, 10);
let dbReady = false;

const mongoReady = mongoose.connect(process.env.MONGO_URI || 'mongodb://127.0.0.1:27017/ziyka')
  .then(async () => { if (await Restaurant.countDocuments() === 0) await Restaurant.insertMany(restaurants); dbReady = true; console.log('MongoDB connected'); return true; })
  .catch(async () => { if (isProduction) { console.error('MongoDB connection failed; the production API will not start.'); await mongoose.disconnect().catch(() => {}); return false; } console.log('MongoDB unavailable — using demo in-memory data'); return false; });

const users = [{ id:'u1', name:'Demo User', email:'demo@ziyka.com', password:bcrypt.hashSync('123456', 8), phone:'9876543210', addresses:[{label:'Home',line1:'MG Road, Bengaluru',city:'Bengaluru',pincode:'560001'}] }];
let memoryOrders = [];

function auth(req,res,next){ const token=(req.headers.authorization||'').replace('Bearer ',''); if(!token)return res.status(401).json({message:'Login required'}); try{req.user=jwt.verify(token,JWT_SECRET);next();}catch{return res.status(401).json({message:'Invalid or expired session'});} }

app.get('/api/health', (_,res)=>res.json({status:'ok', database:dbReady?'mongodb':'memory'}));
app.get('/api/checkout/config',(_,res)=>res.json({taxPercent:platformSettings.taxPercent,platformFee:platformSettings.platformFee,minOrder:platformSettings.minOrder,deliveryFee:platformSettings.deliveryFee,freeDeliveryAbove:platformSettings.freeDeliveryAbove,acceptingOrders:platformSettings.acceptingOrders}));
app.post('/api/checkout/orders',async(req,res)=>{
  const {customer,address,restaurants:vendorCarts,paymentMethod='COD',couponCode}=req.body;
  let accountId='';const bearer=(req.headers.authorization||'').replace('Bearer ','');if(bearer){try{accountId=String(jwt.verify(bearer,JWT_SECRET).id||'');}catch{}}
  if(!platformSettings.acceptingOrders)return res.status(503).json({message:'Ordering is temporarily paused'});
  if(!customer?.name||!customer?.phone||!address?.line1||!address?.city)return res.status(400).json({message:'Name, phone and delivery address are required'});
  if(paymentMethod!=='COD')return res.status(400).json({message:'Cash on delivery is the only available payment method'});
  if(!Array.isArray(vendorCarts)||!vendorCarts.length)return res.status(400).json({message:'Your cart is empty'});
  try{
    const coupon=couponCode?coupons[String(couponCode).trim().toUpperCase()]:null;
    if(couponCode&&!coupon)return res.status(404).json({message:'Invalid coupon'});
    const prepared=[];
    for(const group of vendorCarts){
      const restaurant=dbReady?await Restaurant.findOne({id:group.restaurantId}).lean():restaurants.find(r=>r.id===group.restaurantId);
      if(!restaurant)return res.status(404).json({message:'A restaurant in your cart is no longer available'});
      if(restaurant.isOpen===false)return res.status(409).json({message:`${restaurant.name} is not accepting orders right now`});
      const rangeError=deliveryError(restaurant,address);if(rangeError)return res.status(rangeError.status).json({message:rangeError.message});
      const items=[];
      for(const requested of group.items||[]){
        const menuItem=(restaurant.menu||[]).find(item=>item.id===requested.id);
        const quantity=Math.floor(Number(requested.quantity));
        if(!menuItem||menuItem.available===false||quantity<1||quantity>50)return res.status(400).json({message:`${requested.name||'An item'} is currently unavailable`});
        items.push({id:menuItem.id,name:menuItem.name,price:Number(menuItem.price),quantity,description:menuItem.description,veg:Boolean(menuItem.veg)});
      }
      if(!items.length)return res.status(400).json({message:'One of the restaurant carts is empty'});
      const subtotal=items.reduce((sum,item)=>sum+item.price*item.quantity,0);
      if(subtotal<Number(platformSettings.minOrder||0))return res.status(400).json({message:`Each restaurant order must be at least ₹${platformSettings.minOrder}`});
      prepared.push({restaurant,items,subtotal});
    }
    const cartSubtotal=prepared.reduce((sum,entry)=>sum+entry.subtotal,0);
    if(coupon&&cartSubtotal<Number(coupon.minOrder||0))return res.status(400).json({message:`Minimum order ₹${coupon.minOrder}`});
    let couponDiscount=0;
    if(coupon?.flat)couponDiscount=Math.min(Number(coupon.flat),cartSubtotal);
    else if(coupon?.discountPercent)couponDiscount=Math.min(Math.round(cartSubtotal*Number(coupon.discountPercent)/100),Number(coupon.maxDiscount)||Infinity);
    const created=[];let allocatedDiscount=0;
    for(let index=0;index<prepared.length;index++){
      const {restaurant,items,subtotal}=prepared[index];
      const discount=index===prepared.length-1?couponDiscount-allocatedDiscount:Math.round(couponDiscount*subtotal/cartSubtotal);
      allocatedDiscount+=discount;
      const taxRate=Number(platformSettings.taxPercent)||0;
      const taxAmount=Math.round(subtotal*taxRate/100);
      const platformFee=Number(platformSettings.platformFee)||0;
      const freeAbove=Number(platformSettings.freeDeliveryAbove)||0;
      const deliveryFee=coupon?.freeDelivery||subtotal>=freeAbove?0:Number(platformSettings.deliveryFee)||0;
      const commissionRate=Number(platformSettings.commission)||0;
      const commissionAmount=Math.round(subtotal*commissionRate/100);
      const order={id:`order_${Date.now()}_${Math.random().toString(36).slice(2,7)}`,userId:accountId||`guest:${String(customer.phone)}`,customer:{name:String(customer.name).trim(),phone:String(customer.phone).trim(),email:String(customer.email||'').trim()},restaurantId:restaurant.id,restaurantName:restaurant.name,items,address:{label:address.label||'Delivery',line1:String(address.line1).trim(),city:String(address.city).trim(),pincode:String(address.pincode||'').trim(),...(coordinates(address)||{})},subtotal,taxRate,taxAmount,platformFee,deliveryFee,couponCode:coupon?String(couponCode).trim().toUpperCase():'',couponDiscount:discount,total:subtotal+taxAmount+platformFee+deliveryFee-discount,commissionRate,commissionAmount,settlementAmount:subtotal-commissionAmount,paymentMethod:'COD',paymentStatus:'Pending',status:'Confirmed',createdAt:new Date().toISOString()};
      if(dbReady){const saved=await Order.create(order);created.push(saved.toObject());}
      else{memoryOrders.unshift(order);created.push(order);}
    }
    saveDemoStore();
    res.status(201).json({orders:created,summary:{orderCount:created.length,total:created.reduce((sum,o)=>sum+o.total,0),paymentMethod:'COD'}});
  }catch(error){console.error('Checkout failed:',error);res.status(500).json({message:'Could not place your order'});}
});
app.post('/api/auth/signup', async(req,res)=>{
  const {name,email,password,phone}=req.body;
  if(!name||!email||!password) return res.status(400).json({message:'Name, email and password are required'});
  const exists=dbReady?await User.findOne({email}):users.find(u=>u.email===email);
  if(exists) return res.status(409).json({message:'Email already registered'});
  const passwordHash=await bcrypt.hash(password,8);
  const user=dbReady?await User.create({name,email,password:passwordHash,phone,addresses:[]}):{id:`u${Date.now()}`,name,email,password:passwordHash,phone,addresses:[]};
  if(!dbReady){users.push(user);saveDemoStore();}
  await attachGuestOrdersToAccount(user);
  const token=jwt.sign({id:String(user.id||user._id),name,email},JWT_SECRET,{expiresIn:'7d'});
  res.status(201).json({token,user:{id:String(user.id||user._id),name,email,phone,addresses:user.addresses||[]}});
});
app.post('/api/auth/login', async(req,res)=>{
  const {email,password}=req.body;
  const user=dbReady?await User.findOne({email}):users.find(u=>u.email===email);
  if(!user||!(await bcrypt.compare(password,user.password))) return res.status(401).json({message:'Invalid email or password'});
  await attachGuestOrdersToAccount(user);
  const token=jwt.sign({id:String(user.id||user._id),name:user.name,email:user.email},JWT_SECRET,{expiresIn:'7d'});
  res.json({token,user:{id:String(user.id||user._id),name:user.name,email:user.email,phone:user.phone,addresses:user.addresses||[]}});
});
app.get('/api/restaurants', async(req,res)=>{
  const q=(req.query.search||'').toLowerCase();
  const list=dbReady?await Restaurant.find().lean():restaurants;
  const filtered=!q?list:list.filter(r=>r.name.toLowerCase().includes(q)||r.cuisine.join(' ').toLowerCase().includes(q));
  res.json(filtered);
});
app.get('/api/restaurants/:id', async(req,res)=>{
  let r=null;
  if(dbReady) r=await Restaurant.findOne({id:req.params.id}).lean().catch(()=>null) || await Restaurant.findById(req.params.id).lean().catch(()=>null);
  else r=restaurants.find(x=>x.id===req.params.id);
  if(!r) return res.status(404).json({message:'Restaurant not found'});
  res.json(r);
});
app.post('/api/orders', auth, async(req,res)=>{ const {restaurantId,restaurantName,items,address}=req.body; if(!items?.length)return res.status(400).json({message:'Cart is empty'}); const restaurant=dbReady?await Restaurant.findOne({id:restaurantId}).lean():restaurants.find(r=>r.id===restaurantId);if(!restaurant)return res.status(404).json({message:'Restaurant not found'});const rangeError=deliveryError(restaurant,address);if(rangeError)return res.status(rangeError.status).json({message:rangeError.message}); const subtotal=items.reduce((sum,i)=>sum+Number(i.price)*Number(i.quantity||1),0); const deliveryFee=subtotal>=299?0:29; const order={id:`order_${Date.now()}`,userId:req.user.id,restaurantId,restaurantName,items,address,subtotal,deliveryFee,total:subtotal+deliveryFee,status:'Confirmed',createdAt:new Date().toISOString()}; if(dbReady){const saved=await Order.create(order);return res.status(201).json(saved);} memoryOrders.unshift(order);saveDemoStore(); res.status(201).json(order); });
app.get('/api/orders', auth, async(req,res)=>{const user=dbReady?await User.findById(req.user.id):users.find(u=>u.id===req.user.id);if(user)await attachGuestOrdersToAccount(user);if(dbReady){const list=await Order.find({userId:req.user.id}).sort({createdAt:-1}).lean();return res.json(list);}res.json(memoryOrders.filter(o=>o.userId===req.user.id));});
app.get('/api/orders/:id', auth, async(req,res)=>{ const order=dbReady?await Order.findOne({id:req.params.id,userId:req.user.id}).lean():memoryOrders.find(o=>o.id===req.params.id&&o.userId===req.user.id); if(!order)return res.status(404).json({message:'Order not found'}); res.json(order); });

const memoryAddresses = new Map([[ 'u1', [{id:'a1',label:'Home',line1:'MG Road, Bengaluru',city:'Bengaluru',pincode:'560001',isDefault:true}] ]]);
const memoryFavorites = new Set();
const coupons = {ZIYKAWELCOME:{title:'Welcome offer',discountPercent:20,maxDiscount:150,minOrder:299},FREESHIP:{title:'Free delivery',freeDelivery:true,minOrder:199},SAVE100:{title:'Flat â‚¹100 off',flat:100,minOrder:499}};
let platformSettings={platformName:'My Canteen',supportEmail:'support@mycanteen.in',commission:20,taxPercent:5,platformFee:5,minOrder:99,deliveryFee:29,freeDeliveryAbove:299,acceptingOrders:true};
const providerAccounts=isProduction?{}:{r1:{email:'provider@ziyka.com',passwordHash:bcrypt.hashSync('provider123',8)}};
const reviews = [];
const demoStorePath=path.join(__dirname,'.data','store.json');
function loadDemoStore(){
  try{
    const saved=JSON.parse(fs.readFileSync(demoStorePath,'utf8'));
    if(Array.isArray(saved.restaurants))restaurants.splice(0,restaurants.length,...saved.restaurants);
    if(Array.isArray(saved.users))users.splice(0,users.length,...saved.users);
    if(Array.isArray(saved.orders))memoryOrders.splice(0,memoryOrders.length,...saved.orders);
    if(Array.isArray(saved.addresses)){memoryAddresses.clear();for(const [id,list] of saved.addresses)memoryAddresses.set(id,list);}
    if(Array.isArray(saved.favorites)){memoryFavorites.clear();for(const id of saved.favorites)memoryFavorites.add(id);}
    if(saved.coupons){for(const key of Object.keys(coupons))delete coupons[key];Object.assign(coupons,saved.coupons);}
    if(saved.settings)platformSettings={...platformSettings,...saved.settings};
    if(saved.providers)Object.assign(providerAccounts,saved.providers);
    if(Array.isArray(saved.reviews))reviews.splice(0,reviews.length,...saved.reviews);
  }catch(error){if(error.code!=='ENOENT')console.error('Could not load local demo data:',error.message);}
}
function saveDemoStore(){
  try{
    fs.mkdirSync(path.dirname(demoStorePath),{recursive:true});
    if(dbReady){let saved={};try{saved=JSON.parse(fs.readFileSync(demoStorePath,'utf8'));}catch{}fs.writeFileSync(demoStorePath,JSON.stringify({...saved,settings:platformSettings,providers:providerAccounts},null,2));return;}
    fs.writeFileSync(demoStorePath,JSON.stringify({restaurants,users,orders:memoryOrders,addresses:[...memoryAddresses.entries()],favorites:[...memoryFavorites],coupons,settings:platformSettings,reviews,providers:providerAccounts},null,2));
  }catch(error){console.error('Could not save local demo data:',error.message);}
}
async function attachGuestOrdersToAccount(user){
  const phone=String(user.phone||'').trim();if(!phone)return;
  const guestId=`guest:${phone}`,accountId=String(user.id||user._id);
  if(dbReady){await Order.updateMany({userId:guestId},{userId:accountId});return;}
  let changed=false;for(const order of memoryOrders)if(order.userId===guestId){order.userId=accountId;changed=true;}
  if(changed)saveDemoStore();
}
function menuCategories(menu=[]){return [...new Set(menu.map(item=>String(item.category||'').trim()).filter(Boolean))];}
loadDemoStore();
if(isProduction){for(const [id,account] of Object.entries(providerAccounts))if(String(account.email).toLowerCase()==='provider@ziyka.com')delete providerAccounts[id];}

app.get('/api/user/addresses',auth,(req,res)=>res.json(memoryAddresses.get(req.user.id)||[]));
app.post('/api/user/addresses',auth,(req,res)=>{const {label,line1,city,pincode,isDefault}=req.body;if(!line1||!city||!pincode)return res.status(400).json({message:'Address details are required'});const list=memoryAddresses.get(req.user.id)||[];if(isDefault)list.forEach(a=>a.isDefault=false);const address={id:`a${Date.now()}`,label:label||'Other',line1,city,pincode,isDefault:Boolean(isDefault)};list.push(address);memoryAddresses.set(req.user.id,list);saveDemoStore();res.status(201).json(address);});
app.put('/api/user/addresses/:id',auth,(req,res)=>{const list=memoryAddresses.get(req.user.id)||[];const i=list.findIndex(a=>a.id===req.params.id);if(i<0)return res.status(404).json({message:'Address not found'});list[i]={...list[i],...req.body};if(req.body.isDefault)list.forEach((a,j)=>{if(j!==i)a.isDefault=false});saveDemoStore();res.json(list[i]);});
app.delete('/api/user/addresses/:id',auth,(req,res)=>{const list=memoryAddresses.get(req.user.id)||[];memoryAddresses.set(req.user.id,list.filter(a=>a.id!==req.params.id));saveDemoStore();res.json({success:true});});

app.get('/api/favorites',auth,(req,res)=>res.json([...memoryFavorites].filter(id=>restaurants.some(r=>r.id===id))));
app.post('/api/favorites/:restaurantId',auth,(req,res)=>{memoryFavorites.add(req.params.restaurantId);saveDemoStore();res.json({favorite:true});});
app.delete('/api/favorites/:restaurantId',auth,(req,res)=>{memoryFavorites.delete(req.params.restaurantId);saveDemoStore();res.json({favorite:false});});

app.post('/api/coupon/validate',(req,res)=>{const code=(req.body.code||'').trim().toUpperCase();const subtotal=Number(req.body.subtotal||0);const coupon=coupons[code];if(!coupon)return res.status(404).json({message:'Invalid coupon'});if(subtotal<coupon.minOrder)return res.status(400).json({message:`Minimum order â‚¹${coupon.minOrder}`});let discount=0;if(coupon.flat)discount=coupon.flat;if(coupon.discountPercent)discount=Math.min(Math.round(subtotal*coupon.discountPercent/100),coupon.maxDiscount||Infinity);res.json({code,discount,freeDelivery:Boolean(coupon.freeDelivery),title:coupon.title});});

app.get('/api/restaurants/search/dishes',(req,res)=>{const q=(req.query.q||'').toLowerCase();const matches=[];for(const r of restaurants)for(const m of r.menu||[])if(!q||m.name.toLowerCase().includes(q)||m.description?.toLowerCase().includes(q))matches.push({...m,restaurantId:r.id,restaurantName:r.name,rating:r.rating});res.json(matches);});
app.post('/api/payment/create-order',auth,(req,res)=>res.json({id:`pay_${Date.now()}`,amount:Number(req.body.amount||0)*100,currency:'INR',method:req.body.method||'COD',status:'created'}));
app.post('/api/payment/verify',auth,(req,res)=>res.json({success:true,paymentId:req.body.paymentId||`pay_${Date.now()}`,status:'paid'}));

app.post('/api/orders/:id/cancel',auth,(req,res)=>{const order=memoryOrders.find(o=>o.id===req.params.id&&o.userId===req.user.id);if(order){if(['Delivered','Cancelled'].includes(order.status))return res.status(400).json({message:'Order cannot be cancelled'});order.status='Cancelled';saveDemoStore();return res.json(order);}return res.status(404).json({message:'Order not found'});});
app.post('/api/orders/:id/reorder',auth,async(req,res)=>{const old=memoryOrders.find(o=>o.id===req.params.id&&o.userId===req.user.id);if(!old)return res.status(404).json({message:'Order not found'});const restaurant=dbReady?await Restaurant.findOne({id:old.restaurantId}).lean():restaurants.find(r=>r.id===old.restaurantId);if(!restaurant)return res.status(404).json({message:'Restaurant not found'});const rangeError=deliveryError(restaurant,old.address);if(rangeError)return res.status(rangeError.status).json({message:rangeError.message});const subtotal=old.items.reduce((s,i)=>s+Number(i.price)*Number(i.quantity||1),0);const order={id:`order_${Date.now()}`,userId:req.user.id,restaurantId:old.restaurantId,restaurantName:old.restaurantName,items:old.items,address:old.address,subtotal,deliveryFee:subtotal>=299?0:29,total:subtotal+(subtotal>=299?0:29),status:'Confirmed',createdAt:new Date().toISOString()};memoryOrders.unshift(order);saveDemoStore();res.status(201).json(order);});
app.post('/api/orders/:id/review',auth,(req,res)=>{const {rating,comment}=req.body;if(!rating||rating<1||rating>5)return res.status(400).json({message:'Rating must be between 1 and 5'});const review={id:`rev_${Date.now()}`,orderId:req.params.id,userId:req.user.id,rating:Number(rating),comment:comment||'',createdAt:new Date().toISOString()};reviews.push(review);saveDemoStore();res.status(201).json(review);});
app.get('/api/orders/:id/tracking',auth,(req,res)=>{const steps=['Confirmed','Preparing','Out for delivery','Delivered'];const order=memoryOrders.find(o=>o.id===req.params.id&&o.userId===req.user.id);if(!order)return res.status(404).json({message:'Order not found'});const current=order.status==='Cancelled'?0:Math.max(0,steps.indexOf(order.status));res.json({status:order.status,steps:steps.map((step,index)=>({step,status:index<=current?'completed':index===current+1?'current':'pending',eta:index===0?'Immediately':index===1?'20-25 min':index===2?'10-15 min':'Delivered'}))});});

function portalAuth(req,res,next){
  const token=(req.headers.authorization||'').replace('Bearer ','')
  if(!token)return res.status(401).json({message:'Portal login required'});
  try{req.user=jwt.verify(token,JWT_SECRET);if(!['admin','provider'].includes(req.user.role))return res.status(403).json({message:'Portal role required'});return next();}
  catch{return res.status(401).json({message:'Invalid or expired portal session'});}
}
function adminOnly(req,res,next){if(req.user?.role!=='admin')return res.status(403).json({message:'Admin access required'});next();}
app.post('/api/uploads/menu',portalAuth,async(req,res)=>{
  const match=String(req.body.image||'').match(/^data:(image\/(?:jpeg|png|webp));base64,([A-Za-z0-9+/]+=*)$/);
  if(!match)return res.status(400).json({message:'Upload a JPEG, PNG or WebP image'});
  const mime=match[1],buffer=Buffer.from(match[2],'base64');
  if(!buffer.length||buffer.length>3*1024*1024)return res.status(413).json({message:'Image must be smaller than 3 MB after compression'});
  const isJpeg=mime==='image/jpeg'&&buffer[0]===0xff&&buffer[1]===0xd8&&buffer[2]===0xff;
  const isPng=mime==='image/png'&&buffer.subarray(0,8).equals(Buffer.from([137,80,78,71,13,10,26,10]));
  const isWebp=mime==='image/webp'&&buffer.toString('ascii',0,4)==='RIFF'&&buffer.toString('ascii',8,12)==='WEBP';
  if(!isJpeg&&!isPng&&!isWebp)return res.status(400).json({message:'The selected file is not a valid image'});
  const extension=mime==='image/jpeg'?'jpg':mime.split('/')[1];
  const filename=`${crypto.randomUUID()}.${extension}`;
  const directory=path.join(__dirname,'uploads','menu');
  try{await fs.promises.mkdir(directory,{recursive:true});await fs.promises.writeFile(path.join(directory,filename),buffer);const origin=process.env.PUBLIC_API_ORIGIN||(isProduction?'':`${req.protocol}://${req.get('host')}`);res.status(201).json({url:`${origin}/uploads/menu/${filename}`});}
  catch(error){console.error('Menu image upload failed:',error);res.status(500).json({message:'Could not save the menu image'});}
});
app.post('/api/portal/login', async(req,res)=>{
  const {email,password,role='admin'}=req.body;
  if(role==='admin'&&typeof email==='string'&&typeof password==='string'&&email.trim().toLowerCase()===ADMIN_EMAIL&&await bcrypt.compare(password,adminPasswordHash)){
    const token=jwt.sign({id:'admin-1',name:'My Canteen Admin',role},JWT_SECRET,{expiresIn:'7d'});
    return res.json({token,user:{name:'My Canteen Admin',email,role}});
  }
  if(role==='provider'){
    const account=Object.entries(providerAccounts).find(([,entry])=>entry.email.toLowerCase()===String(email).toLowerCase());
    if(account&&await bcrypt.compare(password,account[1].passwordHash)){
      const [restaurantId]=account;
      const restaurant=dbReady?await Restaurant.findOne({id:restaurantId}).lean():restaurants.find(r=>r.id===restaurantId);
      if(!restaurant)return res.status(401).json({message:'This restaurant account is not active'});
      const name=`${restaurant.name} Partner`;
      const token=jwt.sign({id:`provider-${restaurantId}`,name,role,restaurantId},JWT_SECRET,{expiresIn:'7d'});
      return res.json({token,user:{name,email,role,restaurantId}});
    }
  }
  return res.status(401).json({message:'Invalid portal credentials'});
});
app.get('/api/admin/stats', portalAuth, adminOnly, async(req,res)=>{
  const orders=dbReady?await Order.find().lean():memoryOrders;
  const revenue=orders.reduce((sum,o)=>sum+Number(o.subtotal??o.total??0),0);
  const list=dbReady?await Restaurant.find().lean():restaurants;
  const revenueByDay=Array.from({length:7},(_,index)=>{const day=new Date();day.setDate(day.getDate()-(6-index));const dayOrders=orders.filter(o=>new Date(o.createdAt).toDateString()===day.toDateString());return{label:day.toLocaleDateString('en-IN',{weekday:'short'}),value:dayOrders.reduce((sum,o)=>sum+Number(o.subtotal??o.total??0),0)};});
  res.json({orders:orders.length,revenue,revenueByDay,commission:orders.reduce((sum,o)=>sum+Number(o.commissionAmount||0),0),tax:orders.reduce((sum,o)=>sum+Number(o.taxAmount||0),0),platformFees:orders.reduce((sum,o)=>sum+Number(o.platformFee||0),0),settlements:orders.reduce((sum,o)=>sum+Number(o.settlementAmount||0),0),restaurants:list.length,customers:dbReady?await User.countDocuments():users.length});
});
app.get('/api/admin/orders', portalAuth, adminOnly, async(req,res)=>{const list=dbReady?await Order.find().sort({createdAt:-1}).lean():memoryOrders;res.json(list);});
app.patch('/api/orders/:id/status', portalAuth, adminOnly, async(req,res)=>{
  const {status}=req.body;if(!status)return res.status(400).json({message:'Status required'});
  if(dbReady){const order=await Order.findOneAndUpdate({id:req.params.id},{status},{new:true}).lean();if(!order)return res.status(404).json({message:'Order not found'});return res.json(order);}
  const order=memoryOrders.find(o=>o.id===req.params.id);if(!order)return res.status(404).json({message:'Order not found'});order.status=status;saveDemoStore();res.json(order);
});
app.patch('/api/restaurants/:id/menu', portalAuth, adminOnly, async(req,res)=>{
  const menu=req.body.menu||[];const categories=menuCategories(menu);
  if(!dbReady){const restaurant=restaurants.find(r=>r.id===req.params.id);if(!restaurant)return res.status(404).json({message:'Restaurant not found'});restaurant.menu=menu;restaurant.categories=categories;saveDemoStore();return res.json(restaurant);}
  const restaurant=await Restaurant.findOneAndUpdate({id:req.params.id},{menu,categories},{new:true}).lean();if(!restaurant)return res.status(404).json({message:'Restaurant not found'});res.json(restaurant);
});
app.post('/api/admin/restaurants', portalAuth, adminOnly, async(req,res)=>{
  const payload={...req.body,id:req.body.id||`r${Date.now()}`,menu:req.body.menu||[],categories:menuCategories(req.body.menu||[]),rating:req.body.rating||4.5,deliveryTime:req.body.deliveryTime||'25-30 min',costForTwo:req.body.costForTwo||400,offer:req.body.offer||'',distance:req.body.distance||'2 km'};
  const settings=normalizeDeliverySettings(payload);if(!settings)return res.status(400).json({message:'Provide a valid latitude, longitude and positive delivery radius together'});Object.assign(payload,settings);
  if(dbReady){const created=await Restaurant.create(payload);return res.status(201).json(created);}restaurants.unshift(payload);saveDemoStore();res.status(201).json(payload);
});
app.put('/api/admin/restaurants/:id', portalAuth, adminOnly, async(req,res)=>{
  const payload={...req.body};if(Array.isArray(payload.menu))payload.categories=menuCategories(payload.menu);
  if(['latitude','longitude','deliveryRadiusKm'].some(key=>Object.hasOwn(payload,key))){const current=dbReady?await Restaurant.findOne({id:req.params.id}).lean():restaurants.find(r=>r.id===req.params.id);if(!current)return res.status(404).json({message:'Restaurant not found'});const settings=normalizeDeliverySettings({...current,...payload});if(!settings)return res.status(400).json({message:'Provide a valid latitude, longitude and positive delivery radius together'});Object.assign(payload,settings);}
  if(dbReady){const updated=await Restaurant.findOneAndUpdate({id:req.params.id},payload,{new:true}).lean();if(!updated)return res.status(404).json({message:'Restaurant not found'});return res.json(updated);}
  const index=restaurants.findIndex(r=>r.id===req.params.id);if(index<0)return res.status(404).json({message:'Restaurant not found'});restaurants[index]={...restaurants[index],...payload};saveDemoStore();res.json(restaurants[index]);
});
app.delete('/api/admin/restaurants/:id', portalAuth, adminOnly, async(req,res)=>{
  if(dbReady){await Restaurant.deleteOne({id:req.params.id});delete providerAccounts[req.params.id];saveDemoStore();return res.json({success:true});}const index=restaurants.findIndex(r=>r.id===req.params.id);if(index>=0)restaurants.splice(index,1);delete providerAccounts[req.params.id];saveDemoStore();res.json({success:true});
});
app.get('/api/admin/users', portalAuth, adminOnly, async(req,res)=>{
  if(dbReady){const list=await User.find().select('-password').lean();return res.json(list.map(({_id,...user})=>({...user,id:String(_id)})));}res.json(users.map(({password,...user})=>user));
});
app.get('/api/admin/providers', portalAuth, adminOnly, (req,res)=>res.json(Object.entries(providerAccounts).map(([restaurantId,account])=>({restaurantId,email:account.email}))));
app.put('/api/admin/providers/:restaurantId', portalAuth, adminOnly, async(req,res)=>{
  const {email,password}=req.body;
  const restaurant=dbReady?await Restaurant.findOne({id:req.params.restaurantId}).lean():restaurants.find(r=>r.id===req.params.restaurantId);
  if(!restaurant)return res.status(404).json({message:'Restaurant not found'});
  if(!email)return res.status(400).json({message:'Partner email is required'});
  if(password&&String(password).length<6)return res.status(400).json({message:'Partner password must be at least 6 characters'});
  const previous=providerAccounts[req.params.restaurantId];
  if(!previous&&!password)return res.status(400).json({message:'Set an initial partner password'});
  providerAccounts[req.params.restaurantId]={email:String(email).trim(),passwordHash:password?await bcrypt.hash(password,8):previous.passwordHash};
  saveDemoStore();res.json({restaurantId:req.params.restaurantId,email:providerAccounts[req.params.restaurantId].email});
});
app.delete('/api/admin/providers/:restaurantId', portalAuth, adminOnly, (req,res)=>{delete providerAccounts[req.params.restaurantId];saveDemoStore();res.json({success:true});});
app.patch('/api/admin/users/:id/status', portalAuth, adminOnly, async(req,res)=>{
  const status=req.body.status||'Active';
  if(dbReady){const user=await User.findByIdAndUpdate(req.params.id,{status},{new:true}).select('-password').lean();if(!user)return res.status(404).json({message:'Customer not found'});return res.json(user);}
  const user=users.find(u=>u.id===req.params.id);if(!user)return res.status(404).json({message:'Customer not found'});user.status=status;saveDemoStore();const {password,...safeUser}=user;res.json(safeUser);
});
app.get('/api/admin/coupons', portalAuth, adminOnly, (req,res)=>res.json(Object.entries(coupons).map(([code,data])=>({code,...data}))));
app.post('/api/admin/coupons', portalAuth, adminOnly, (req,res)=>{const {code,...data}=req.body;if(!code)return res.status(400).json({message:'Coupon code required'});coupons[code.toUpperCase()]={...data,title:data.title||code};saveDemoStore();res.status(201).json({code:code.toUpperCase(),...coupons[code.toUpperCase()]});});
app.delete('/api/admin/coupons/:code', portalAuth, adminOnly, (req,res)=>{delete coupons[req.params.code.toUpperCase()];saveDemoStore();res.json({success:true});});
app.get('/api/admin/settings', portalAuth, adminOnly, (_,res)=>res.json(platformSettings));
app.patch('/api/admin/settings', portalAuth, adminOnly, (req,res)=>{platformSettings={...platformSettings,...req.body};saveDemoStore();res.json({success:true,...platformSettings});});

app.get('/api/provider/orders', portalAuth, async(req,res)=>{const restaurantId=req.user.role==='provider'?req.user.restaurantId:req.query.restaurantId;const filter=restaurantId?{restaurantId}:{};const list=dbReady?await Order.find(filter).sort({createdAt:-1}).lean():memoryOrders.filter(o=>!restaurantId||o.restaurantId===restaurantId);res.json(list);});
app.get('/api/provider/menu/:restaurantId', portalAuth, async(req,res)=>{
  if(req.user.role==='provider'&&req.user.restaurantId!==req.params.restaurantId)return res.status(403).json({message:'This restaurant is not assigned to your account'});
  if(dbReady){const restaurant=await Restaurant.findOne({id:req.params.restaurantId}).lean();if(!restaurant)return res.status(404).json({message:'Restaurant not found'});return res.json({menu:restaurant.menu||[],categoryImages:restaurant.categoryImages||{}});}
  const restaurant=restaurants.find(r=>r.id===req.params.restaurantId);if(!restaurant)return res.status(404).json({message:'Restaurant not found'});
  res.json({menu:restaurant.menu||[],categoryImages:restaurant.categoryImages||{}});
});
app.put('/api/provider/menu/:restaurantId', portalAuth, async(req,res)=>{
  if(req.user.role==='provider'&&req.user.restaurantId!==req.params.restaurantId)return res.status(403).json({message:'This restaurant is not assigned to your account'});
  const menu=req.body.menu||[];
  const categories=menuCategories(menu);
  const categoryImages=req.body.categoryImages;
  if(categoryImages!==undefined&&(!categoryImages||typeof categoryImages!=='object'||Array.isArray(categoryImages)||Object.values(categoryImages).some(image=>typeof image!=='string'||!image)))return res.status(400).json({message:'Category photos must be a map of category names to image URLs'});
  const update={menu,categories,...(categoryImages===undefined?{}:{categoryImages})};
  if(dbReady){const restaurant=await Restaurant.findOneAndUpdate({id:req.params.restaurantId},update,{new:true}).lean();if(!restaurant)return res.status(404).json({message:'Restaurant not found'});return res.json(restaurant);}
  const restaurant=restaurants.find(r=>r.id===req.params.restaurantId);if(!restaurant)return res.status(404).json({message:'Restaurant not found'});
  restaurant.menu=menu;restaurant.categories=categories;if(categoryImages!==undefined)restaurant.categoryImages=categoryImages;saveDemoStore();res.json(restaurant);
});
app.patch('/api/provider/orders/:id/status', portalAuth, async(req,res)=>{const status=req.body.status;if(!status)return res.status(400).json({message:'Status required'});const filter={id:req.params.id,...(req.user.role==='provider'?{restaurantId:req.user.restaurantId}:{})};if(dbReady){const order=await Order.findOneAndUpdate(filter,{status},{new:true}).lean();if(!order)return res.status(404).json({message:'Order not found'});return res.json(order);}const order=memoryOrders.find(o=>o.id===req.params.id&&(req.user.role!=='provider'||o.restaurantId===req.user.restaurantId));if(!order)return res.status(404).json({message:'Order not found'});order.status=status;saveDemoStore();res.json(order);});

function listen(){app.listen(PORT,()=>console.log(`My Canteen API running on port ${PORT}`));}
if(require.main===module){
  if(isProduction)mongoReady.then(ready=>{if(ready)listen();else process.exitCode=1;});
  else listen();
}
module.exports={app,mongoReady,mongoose,isProduction};
