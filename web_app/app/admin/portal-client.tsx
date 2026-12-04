"use client";

import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import type { FormEvent, ReactNode } from "react";
import orderDetailsStyles from "./order-details.module.css";

const API = process.env.NEXT_PUBLIC_API_URL || (process.env.NODE_ENV === "production" ? "/api" : "http://localhost:3000/api");
const DEMO_LOGIN_ENABLED = process.env.NODE_ENV !== "production";
type Role = "admin" | "provider";
type MenuItem = { id: string; name: string; description: string; price: number; veg: boolean; available?: boolean; image?: string; category?: string; subcategory?: string; active?:boolean };
type Restaurant = { id: string; name: string; cuisine: string[]; categories?:string[]; categoryImages?:Record<string,string>; rating: number; deliveryTime: string; costForTwo: number; offer?: string; image?: string; distance?: string; menu: MenuItem[]; isOpen?: boolean; providerEmail?: string; providerPassword?: string; latitude?: number | string | null; longitude?: number | string | null; deliveryRadiusKm?: number | string | null };
type Order = { id: string; restaurantId?: string; restaurantName: string; items: (MenuItem & {quantity?:number})[]; subtotal?:number; taxAmount?:number; platformFee?:number; deliveryFee?:number; couponDiscount?:number; commissionAmount?:number; settlementAmount?:number; paymentMethod?:string; paymentStatus?:string; customer?:{name?:string;phone?:string;email?:string}; total: number; status: string; createdAt: string; userId?: string; address?: { label?:string; line1?: string; city?: string; pincode?:string; latitude?:number|string|null; longitude?:number|string|null } };
type Coupon = { code: string; title: string; discountPercent?: number; flat?: number; maxDiscount?: number; minOrder?: number; freeDelivery?: boolean };
type User = { id: string; name: string; email: string; phone?: string; status?: string };
type Tab = "Overview" | "Orders" | "Restaurants" | "Customers" | "Promotions" | "Settings" | "Partner overview" | "Partner orders" | "Menu";

const adminTabs: Tab[] = ["Overview", "Orders", "Restaurants", "Customers", "Promotions", "Settings"];
const partnerTabs: Tab[] = ["Partner overview", "Partner orders", "Menu"];
const statusOptions = ["Confirmed", "Preparing", "Out for delivery", "Delivered", "Cancelled"];
const emptyRestaurant = (): Restaurant => ({ id: "", name: "", cuisine: [], rating: 4.5, deliveryTime: "25-30 min", costForTwo: 400, offer: "", image: "", distance: "2 km", menu: [], categoryImages: {} });
const menuHeadingNames = ["Burgers","Wraps","Fries","Singles","Shake","Shakes","Mocktail","Mocktails","Salad","Salads","Pastas","Pasta","Sandwiches","Sandwich","Maggi","Hot Coffee","Coffee","Beverages","Starters","Main Course","Desserts","Pizza","Biryani","Rolls","Momos","Combos","Vada Pav"];
const newMenuItemId=()=>`m${Date.now()}_${Math.random().toString(36).slice(2,10)}`;

function parseMenuPhotoText(text:string):MenuItem[]{
  const known=new Map(menuHeadingNames.map(name=>[name.toLowerCase().replace(/[^a-z]/g,""),name]));
  const lines=text.split(/\r?\n/).map(line=>line.replace(/[|_]/g," ").replace(/\s+/g," ").replace(/^[^a-z0-9]+|[^a-z0-9]+$/gi,"").trim()).filter(Boolean);
  const items:MenuItem[]=[];let category="Uncategorized";let pendingName="";
  const addItem=(name:string,price:number)=>{const clean=name.replace(/\s+/g," ").replace(/^[\W_]+|[\W_]+$/g,"").trim();if(clean.length<2||!Number.isFinite(price))return;const nonVeg=/\b(chicken|mutton|fish|prawn|egg|bacon|meat|non\s?veg)\b/i.test(clean);items.push({id:newMenuItemId(),name:clean,description:"",price,veg:!nonVeg,available:true,category,subcategory:nonVeg?"Non-veg":/\b(veg|paneer|aloo|potato|corn|cheese|mushroom)\b/i.test(clean)?"Veg":""});};
  for(let i=0;i<lines.length;i++){
    const line=lines[i];const normalized=line.toLowerCase().replace(/[^a-z]/g,"");
    if(known.has(normalized)){category=known.get(normalized)!;pendingName="";continue;}
    if(/^(sizzling grill|menu|pay here|order here|contact|phone|address|tricity trade tower|nabha sahib|zirakpur)/i.test(line))continue;
    const priceOnly=line.match(/^(?:₹|rs\.?\s*)?(\d{1,4})(?:\.\d{1,2})?$/i);
    if(priceOnly&&pendingName){addItem(pendingName,Number(priceOnly[1]));pendingName="";continue;}
    const withPrice=line.match(/^(.+?)\s+(?:₹|rs\.?\s*)?(\d{1,4})(?:\.\d{1,2})?$/i);
    if(withPrice){const name=pendingName?`${pendingName} ${withPrice[1]}`:withPrice[1];addItem(name,Number(withPrice[2]));pendingName="";continue;}
    if(!/\d/.test(line)&&line.length<35){pendingName=pendingName?`${pendingName} ${line}`:line;continue;}
    pendingName="";
  }
  return items;
}

function parsePositionedMenu(blocks: Tesseract.Block[]|null):MenuItem[]{
  const headings=new Map(menuHeadingNames.map(name=>[name.toLowerCase().replace(/[^a-z]/g,""),name]));
  const lines=(blocks||[]).flatMap(block=>block.paragraphs.flatMap(paragraph=>paragraph.lines));
  const normalize=(value:string)=>value.toLowerCase().replace(/[^a-z]/g,"");
  const distance=(a:string,b:string)=>{const row=Array.from({length:b.length+1},(_,i)=>i);for(let i=1;i<=a.length;i++){let previous=row[0];row[0]=i;for(let j=1;j<=b.length;j++){const old=row[j];row[j]=Math.min(row[j]+1,row[j-1]+1,previous+(a[i-1]===b[j-1]?0:1));previous=old;}}return row[b.length];};
  const headingFor=(value:string)=>{const key=normalize(value);if(headings.has(key))return headings.get(key);let best="",score=Infinity;for(const [candidate,name] of headings){const next=distance(key,candidate);if(next<score){score=next;best=name;}}return score<=Math.max(1,Math.floor(key.length*.14))?best:undefined;};
  const allWords=lines.flatMap(line=>line.words).filter(word=>word.confidence>5&&word.text.trim());
  const wordHeights=allWords.map(word=>word.bbox.y1-word.bbox.y0).sort((a,b)=>a-b),medianWordHeight=wordHeights[Math.floor(wordHeights.length/2)]||0;
  const anchors:{name:string;x:number;y:number}[]=[];
  for(const line of lines){const words=[...line.words].filter(word=>word.confidence>5&&word.text.trim()).sort((a,b)=>a.bbox.x0-b.bbox.x0);for(let i=0;i<words.length;i++)for(let length=1;length<=3&&i+length<=words.length;length++){const run=words.slice(i,i+length);if(run.some((word,index)=>index>0&&Math.abs((word.bbox.y0+word.bbox.y1)/2-(run[index-1].bbox.y0+run[index-1].bbox.y1)/2)>12))continue;const name=headingFor(run.map(word=>word.text).join(" "));if(name){const x0=Math.min(...run.map(word=>word.bbox.x0)),x1=Math.max(...run.map(word=>word.bbox.x1)),y0=Math.min(...run.map(word=>word.bbox.y0)),y1=Math.max(...run.map(word=>word.bbox.y1));if(y1-y0<medianWordHeight*1.14)continue;if(!anchors.some(anchor=>anchor.name===name&&Math.abs(anchor.x-(x0+x1)/2)<35&&Math.abs(anchor.y-(y0+y1)/2)<22))anchors.push({name,x:(x0+x1)/2,y:(y0+y1)/2});}}}
  for(const line of lines){const name=headingFor(line.text);if(name&&!anchors.some(anchor=>anchor.name===name&&Math.abs(anchor.y-(line.bbox.y0+line.bbox.y1)/2)<22))anchors.push({name,x:(line.bbox.x0+line.bbox.x1)/2,y:(line.bbox.y0+line.bbox.y1)/2});}
  if(!anchors.length)return [];
  const rowGroups:{y:number;anchors:{name:string;x:number;y:number}[]}[]=[];
  for(const anchor of [...anchors].sort((a,b)=>a.y-b.y)){let row=rowGroups.find(item=>Math.abs(item.y-anchor.y)<55);if(!row){row={y:anchor.y,anchors:[]};rowGroups.push(row);}row.anchors.push(anchor);row.y=row.anchors.reduce((sum,item)=>sum+item.y,0)/row.anchors.length;}
  rowGroups.sort((a,b)=>a.y-b.y);rowGroups.forEach(row=>row.anchors.sort((a,b)=>a.x-b.x));
  const buckets=new Map<string,{category:string;y:number;words:{text:string;x:number}[]}[]>();
  for(const word of allWords){const x=(word.bbox.x0+word.bbox.x1)/2,y=(word.bbox.y0+word.bbox.y1)/2;let rowIndex=-1;for(let i=0;i<rowGroups.length;i++)if(y>rowGroups[i].y+12)rowIndex=i;if(rowIndex<0)continue;const row=rowGroups[rowIndex],nextRow=rowGroups[rowIndex+1];if(nextRow&&y>=nextRow.y-10)continue;const anchor=row.anchors.reduce((best,item)=>Math.abs(item.x-x)<Math.abs(best.x-x)?item:best,row.anchors[0]);if(!anchor)continue;const key=anchor.name;const categoryBuckets=buckets.get(key)||[];let bucket=categoryBuckets.find(item=>Math.abs(item.y-y)<14);if(!bucket){bucket={category:key,y,words:[]};categoryBuckets.push(bucket);categoryBuckets.sort((a,b)=>a.y-b.y);buckets.set(key,categoryBuckets);}bucket.words.push({text:word.text,x});}
  const products:MenuItem[]=[];
  for(const row of rowGroups)for(const anchor of row.anchors){const categoryLines=buckets.get(anchor.name)||[];const text=[anchor.name,...categoryLines.map(line=>line.words.sort((a,b)=>a.x-b.x).map(word=>word.text).join(" "))].join("\n");products.push(...parseMenuPhotoText(text));}
  return products;
}

const menuBoardColumns=[
  {category:"Burgers",x:[.07,.27],y:[.225,.39]},{category:"Wraps",x:[.27,.44],y:[.225,.37]},
  {category:"Fries",x:[.44,.56],y:[.225,.40]},{category:"Singles",x:[.56,.70],y:[.225,.49]},
  {category:"Shakes",x:[.70,.84],y:[.225,.49]},{category:"Mocktails",x:[.84,.99],y:[.225,.39]},
  {category:"Vada Pav",x:[.27,.44],y:[.425,.55]},
  {category:"Salad",x:[.07,.26],y:[.615,.81]},{category:"Pastas",x:[.26,.41],y:[.615,.81]},
  {category:"Sandwiches",x:[.41,.59],y:[.615,.81]},{category:"Maggi",x:[.59,.75],y:[.615,.81]},
  {category:"Hot Coffee",x:[.75,.90],y:[.615,.81]},
];

function parseMenuColumnText(text:string,category:string):MenuItem[]{
  const items:MenuItem[]=[];let pending="";
  const add=(name:string,price:number)=>{const clean=name.replace(/^[^a-z]+|[^a-z]+$/gi,"").replace(/\s+/g," ").trim();const letters=(clean.match(/[a-z]/gi)||[]).length;if(letters<4||clean.length>48||letters/Math.max(1,clean.length)<.68||price<10||price>999)return;const nonVeg=/\b(chicken|mutton|fish|prawn|egg|bacon|meat|non\s?veg)\b/i.test(clean);items.push({id:newMenuItemId(),name:clean,description:"",price,veg:!nonVeg,available:true,category,subcategory:nonVeg?"Non-veg":"Veg"});};
  for(const rawLine of text.split(/\r?\n/)){
    const line=rawLine.replace(/[|_]/g," ").replace(/\s+/g," ").trim();if(!line)continue;
    const normalized=line.toLowerCase().replace(/[^a-z]/g,"");if(normalized===category.toLowerCase().replace(/[^a-z]/g,""))continue;
    const priceOnly=line.match(/^(?:rs\.?\s*)?(\d{1,3})(?:\.\d{1,2})?$/i);
    if(priceOnly&&pending){add(pending,Number(priceOnly[1]));pending="";continue;}
    const priced=line.match(/^(.+?)\s+(?:rs\.?\s*)?(\d{1,3})(?:\.\d{1,2})?$/i);
    if(priced){add(`${pending} ${priced[1]}`,Number(priced[2]));pending="";continue;}
    if(!/\d/.test(line)&&/[a-z]{4}/i.test(line)&&line.length<45)pending=pending?`${pending} ${line}`:line;
    else pending="";
  }
  return items;
}

async function parseMenuBoardColumns(file:File,worker:Tesseract.Worker,onProgress:(message:string)=>void){
  const bitmap=await createImageBitmap(file);const result:MenuItem[]=[];
  try{for(let index=0;index<menuBoardColumns.length;index++){const column=menuBoardColumns[index];onProgress(`Reading ${column.category} · ${index+1}/${menuBoardColumns.length}`);const x=Math.round(bitmap.width*column.x[0]),y=Math.round(bitmap.height*column.y[0]),width=Math.round(bitmap.width*(column.x[1]-column.x[0])),height=Math.round(bitmap.height*(column.y[1]-column.y[0]));const canvas=document.createElement("canvas");canvas.width=width*2;canvas.height=height*2;const context=canvas.getContext("2d");if(!context)continue;context.imageSmoothingEnabled=true;context.imageSmoothingQuality="high";context.drawImage(bitmap,x,y,width,height,0,0,canvas.width,canvas.height);const pixels=context.getImageData(0,0,canvas.width,canvas.height);for(let i=0;i<pixels.data.length;i+=4){const gray=.299*pixels.data[i]+.587*pixels.data[i+1]+.114*pixels.data[i+2];const contrast=Math.max(0,Math.min(255,(gray-155)*1.8+155));pixels.data[i]=pixels.data[i+1]=pixels.data[i+2]=contrast;pixels.data[i+3]=255;}context.putImageData(pixels,0,0);const scan=await worker.recognize(canvas,{rotateAuto:false},{text:true});result.push(...parseMenuColumnText(scan.data.text||"",column.category));}return result;}
  finally{bitmap.close();}
}

async function compressMenuImage(file:File):Promise<string>{
  if(!file.type.startsWith("image/"))throw new Error("Choose an image file.");
  if(file.size>15*1024*1024)throw new Error("Choose an image smaller than 15 MB.");
  const bitmap=await createImageBitmap(file);
  const scale=Math.min(1,1200/Math.max(bitmap.width,bitmap.height));
  const canvas=document.createElement("canvas");canvas.width=Math.max(1,Math.round(bitmap.width*scale));canvas.height=Math.max(1,Math.round(bitmap.height*scale));
  const context=canvas.getContext("2d");if(!context)throw new Error("Your browser could not process this image.");
  context.fillStyle="#ffffff";context.fillRect(0,0,canvas.width,canvas.height);context.drawImage(bitmap,0,0,canvas.width,canvas.height);bitmap.close();
  const dataUrl=canvas.toDataURL("image/jpeg",0.8);
  if(dataUrl.length>4*1024*1024)throw new Error("This image is too detailed. Choose a smaller image.");
  return dataUrl;
}

function Icon({ name }: { name: string }) {
  const paths: Record<string, string> = { Overview: "M3 3h8v8H3zM14 3h7v5h-7zM14 11h7v10h-7zM3 14h8v7H3z", Orders: "M5 3h14v18H5zM8 7h8M8 11h8M8 15h5", Restaurants: "M3 10h18l-2-6H5zM5 10v10h14V10M9 20v-6h6v6", Customers: "M16 20v-2a4 4 0 0 0-4-4H8a4 4 0 0 0-4 4v2M10 10a4 4 0 1 0 0-8 4 4 0 0 0 0 8M16 3.2a4 4 0 0 1 0 7.6M17 14h1a4 4 0 0 1 4 4v2", Promotions: "m12 3 2.8 5.7 6.2.9-4.5 4.4 1.1 6.2-5.6-3-5.6 3 1.1-6.2L3 9.6l6.2-.9z", Settings: "M12 8a4 4 0 1 0 0 8 4 4 0 0 0 0-8M19.4 15a1.7 1.7 0 0 0 .3 1.9l.1.1-1.8 3.1-.2-.1a1.7 1.7 0 0 0-1.8.3l-.1.1h-3.6l-.1-.2a1.7 1.7 0 0 0-1.6-1l-.2.1-3.1-1.8.1-.2a1.7 1.7 0 0 0-.3-1.8l-.1-.1v-3.6l.2-.1a1.7 1.7 0 0 0 1-1.6l-.1-.2 1.8-3.1.2.1a1.7 1.7 0 0 0 1.8-.3l.1-.1h3.6l.1.2a1.7 1.7 0 0 0 1.6 1l.2-.1 3.1 1.8-.1.2a1.7 1.7 0 0 0 .3 1.8l.1.1v3.6z", Menu: "M4 5h16M4 12h16M4 19h16M7 5v.1M7 12v.1M7 19v.1" };
  const path = paths[name] || paths.Overview;
  return <svg viewBox="0 0 24 24" aria-hidden="true"><path d={path}/></svg>;
}

export default function AdminPortal() {
  const [role, setRole] = useState<Role>("admin");
  const [token, setToken] = useState("");
  const [email, setEmail] = useState(DEMO_LOGIN_ENABLED ? "admin@ziyka.com" : "");
  const [password, setPassword] = useState(DEMO_LOGIN_ENABLED ? "admin123" : "");
  const [tab, setTab] = useState<Tab>("Overview");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");
  const [stats, setStats] = useState({ orders: 0, revenue: 0, revenueByDay: [] as {label:string;value:number}[], commission: 0, tax: 0, platformFees: 0, settlements: 0, restaurants: 0, customers: 0 });
  const [restaurants, setRestaurants] = useState<Restaurant[]>([]);
  const [orders, setOrders] = useState<Order[]>([]);
  const [users, setUsers] = useState<User[]>([]);
  const [coupons, setCoupons] = useState<Coupon[]>([]);
  const [settings, setSettings] = useState({ platformName: "My Canteen", supportEmail: "support@mycanteen.in", commission: 20, taxPercent: 5, platformFee: 5, minOrder: 99, deliveryFee: 29, freeDeliveryAbove: 299, acceptingOrders: true });
  const [restaurantEditor, setRestaurantEditor] = useState<Restaurant | null>(null);
  const [restaurantFormError, setRestaurantFormError] = useState("");
  const [locatingRestaurant, setLocatingRestaurant] = useState(false);
  const [categoryImageUploading, setCategoryImageUploading] = useState("");
  const [couponEditor, setCouponEditor] = useState(false);
  const [couponDraft, setCouponDraft] = useState<Coupon>({ code: "", title: "", discountPercent: 10, maxDiscount: 100, minOrder: 299, freeDelivery: false });
  const [query, setQuery] = useState("");
  const [partnerRestaurant, setPartnerRestaurant] = useState("");
  const [partnerMenu, setPartnerMenu] = useState<MenuItem[]>([]);
  const [partnerCategoryImages, setPartnerCategoryImages] = useState<Record<string, string>>({});
  const [partnerMenuLoading, setPartnerMenuLoading] = useState(false);
  const [partnerMenuSaving, setPartnerMenuSaving] = useState(false);
  const [partnerMenuSaveError, setPartnerMenuSaveError] = useState("");
  const [menuDraft, setMenuDraft] = useState<MenuItem | null>(null);
  const [imageUploading, setImageUploading] = useState(false);
  const [ocrDrafts,setOcrDrafts]=useState<MenuItem[]|null>(null);
  const [ocrCategories,setOcrCategories]=useState<string[]>([]);
  const [ocrTarget,setOcrTarget]=useState<"partner"|"restaurant">("partner");
  const [ocrRawText,setOcrRawText]=useState("");
  const [ocrProgress,setOcrProgress]=useState("");
  const [ocrBusy,setOcrBusy]=useState(false);
  const [ocrQualityIssue,setOcrQualityIssue]=useState("");
  const [ocrCategoryInput,setOcrCategoryInput]=useState("");
  const partnerOcrInput=useRef<HTMLInputElement>(null);
  const restaurantOcrInput=useRef<HTMLInputElement>(null);

  const request = useCallback(async (path: string, init: RequestInit = {}) => {
    const headers = new Headers(init.headers);
    headers.set("Content-Type", "application/json"); headers.set("x-portal-role", role);
    if (token) headers.set("Authorization", `Bearer ${token}`);
    const response = await fetch(`${API}${path}`, { ...init, headers });
    const data = response.status === 204 ? null : await response.json().catch(() => null);
    if (!response.ok) throw new Error(data?.message || `Request failed (${response.status})`);
    return data;
  }, [role, token]);

  const refresh = useCallback(async () => {
    if (!token) return;
    setError("");
    try {
      const restaurantData = await request("/restaurants");
      if (role === "admin") {
        const [statsData, orderData, userData, couponData, settingsData, providersData] = await Promise.all([request("/admin/stats"), request("/admin/orders"), request("/admin/users"), request("/admin/coupons"), request("/admin/settings"), request("/admin/providers")]);
        setRestaurants(restaurantData.map((r:Restaurant)=>({...r,providerEmail:providersData.find((p:{restaurantId:string})=>p.restaurantId===r.id)?.email||""})));
        setStats(statsData); setOrders(orderData); setUsers(userData); setCoupons(couponData); setSettings(current => ({...current,...settingsData}));
      } else {
        setRestaurants(restaurantData.filter((r:Restaurant)=>r.id===partnerRestaurant));
        setOrders(await request("/provider/orders"));
      }
    } catch (e) { setError(e instanceof Error ? e.message : "Could not load dashboard data"); }
  }, [request, role, token, partnerRestaurant]);

  useEffect(() => { if (token) void refresh(); }, [token, refresh]);
  useEffect(() => { if(role!=="provider"||!token)return;const timer=window.setInterval(()=>void refresh(),10000);return()=>window.clearInterval(timer); }, [role,token,refresh]);
  useEffect(() => { if (!DEMO_LOGIN_ENABLED) { setEmail(""); setPassword(""); } else if (role === "provider") { setEmail("provider@ziyka.com"); setPassword("provider123"); } else { setEmail("admin@ziyka.com"); setPassword("admin123"); } }, [role]);
  useEffect(() => { if (restaurants.length && !partnerRestaurant) setPartnerRestaurant(restaurants[0].id); }, [restaurants, partnerRestaurant]);
  useEffect(() => {
    if (role !== "provider" || !partnerRestaurant || !token) return;
    let active=true;
    setPartnerMenuLoading(true);
    async function loadPartnerMenu(){
      try{
        const data=await request(`/provider/menu/${partnerRestaurant}`);
        const menu=Array.isArray(data)?data:data.menu;
        const restaurant=Array.isArray(data)||!menu?.length?await request(`/restaurants/${partnerRestaurant}`):null;
        if(!active)return;
        setPartnerMenu(menu?.length?menu:restaurant?.menu||[]);
        const responseImages=!Array.isArray(data)&&data.categoryImages&&Object.keys(data.categoryImages).length?data.categoryImages:null;
        setPartnerCategoryImages(responseImages||restaurant?.categoryImages||{});
      }catch(e){if(active)setError(e instanceof Error?e.message:"Could not load your menu");}
      finally{if(active)setPartnerMenuLoading(false);}
    }
    void loadPartnerMenu();
    return()=>{active=false;};
  }, [partnerRestaurant, request, role, token]);

  const filteredRestaurants = useMemo(() => restaurants.filter(r => `${r.name} ${r.cuisine.join(" ")}`.toLowerCase().includes(query.toLowerCase())), [restaurants, query]);
  const restaurantMenuCategories = [...new Set((restaurantEditor?.menu || []).map(item => item.category?.trim()).filter((category): category is string => Boolean(category)))];
  const partnerMenuCategories = [...new Set(partnerMenu.map(item => item.category?.trim()).filter((category): category is string => Boolean(category)))];
  const filteredOrders = useMemo(() => orders.filter(o => `${o.id} ${o.restaurantName} ${o.status}`.toLowerCase().includes(query.toLowerCase())), [orders, query]);
  const maxDailyRevenue=Math.max(1,...stats.revenueByDay.map(day=>day.value));

  async function login(event: FormEvent) {
    event.preventDefault(); setBusy(true); setError("");
    try { const data = await request("/portal/login", { method: "POST", body: JSON.stringify({ email, password, role }) }); if(data.user.restaurantId)setPartnerRestaurant(data.user.restaurantId); setTab(role==="admin"?"Overview":"Partner overview"); setToken(data.token); setNotice(`Welcome to My Canteen ${role === "admin" ? "admin" : "partner"} portal`); }
    catch (e) { setError(e instanceof Error ? e.message : "Login failed"); }
    finally { setBusy(false); }
  }

  function signOut() { setToken(""); setTab(role === "admin" ? "Overview" : "Partner overview"); setNotice(""); }
  function toast(message: string) { setNotice(message); window.setTimeout(() => setNotice(""), 3500); }

  function useRestaurantLocation() {
    if (!navigator.geolocation) { setRestaurantFormError("Location is not available in this browser. Enter the coordinates manually."); return; }
    const editingId = restaurantEditor?.id;
    setRestaurantFormError("");
    setLocatingRestaurant(true);
    navigator.geolocation.getCurrentPosition(position => {
      setRestaurantEditor(current => current && current.id === editingId ? {...current, latitude: position.coords.latitude.toFixed(6), longitude: position.coords.longitude.toFixed(6)} : current);
      setLocatingRestaurant(false);
    }, () => {
      setRestaurantFormError("Could not get your location. Allow location access or enter the coordinates manually.");
      setLocatingRestaurant(false);
    }, { enableHighAccuracy: true, timeout: 15000, maximumAge: 0 });
  }

  async function saveRestaurant(event: FormEvent) {
    event.preventDefault(); if (!restaurantEditor) return;
    setRestaurantFormError("");
    setBusy(true);
    const { _id, __v, providerEmail, providerPassword, ...fields } = restaurantEditor as Restaurant & { _id?: string; __v?: number };
    if(!restaurantEditor.id&&(!providerEmail||!providerPassword)){setBusy(false);setRestaurantFormError("Every new restaurant needs a partner email and password.");return;}
    if(providerPassword&&providerPassword.length<6){setBusy(false);setRestaurantFormError("Partner password must be at least 6 characters.");return;}
    const values = [restaurantEditor.latitude, restaurantEditor.longitude, restaurantEditor.deliveryRadiusKm];
    const present = values.map(value => value !== null && value !== undefined && value !== "");
    if (present.some(Boolean) && !present.every(Boolean)) { setBusy(false); setRestaurantFormError("Enter latitude, longitude and delivery radius together, or leave all three blank."); return; }
    const [latitude, longitude, deliveryRadiusKm] = present.every(Boolean) ? values.map(Number) : [null, null, null];
    if (latitude !== null && longitude !== null && deliveryRadiusKm !== null && (!Number.isFinite(latitude) || latitude < -90 || latitude > 90 || !Number.isFinite(longitude) || longitude < -180 || longitude > 180 || !Number.isFinite(deliveryRadiusKm) || deliveryRadiusKm <= 0)) { setBusy(false); setRestaurantFormError("Enter valid coordinates and a delivery radius greater than zero."); return; }
    const payload = { ...fields, latitude, longitude, deliveryRadiusKm, cuisine: Array.isArray(restaurantEditor.cuisine) ? restaurantEditor.cuisine : String(restaurantEditor.cuisine).split(",").map(s => s.trim()).filter(Boolean) };
    try {
      const saved = restaurantEditor.id ? await request(`/admin/restaurants/${restaurantEditor.id}`, { method: "PUT", body: JSON.stringify(payload) }) : await request("/admin/restaurants", { method: "POST", body: JSON.stringify(payload) });
      const restaurantId=restaurantEditor.id||saved.id;
      if(!restaurantEditor.id)setRestaurantEditor(current=>current?{...current,id:restaurantId}:current);
      if(providerEmail)await request(`/admin/providers/${restaurantId}`,{method:"PUT",body:JSON.stringify({email:providerEmail,password:providerPassword||undefined})});
      setRestaurantEditor(null); toast("Restaurant saved successfully"); await refresh();
    } catch (e) { setRestaurantFormError(e instanceof Error ? e.message : "Could not save restaurant"); }
    finally { setBusy(false); }
  }

  async function deleteRestaurant(restaurant: Restaurant) {
    if (!window.confirm(`Delete ${restaurant.name} and its menu?`)) return;
    try { await request(`/admin/restaurants/${restaurant.id}`, { method: "DELETE" }); toast("Restaurant deleted"); await refresh(); }
    catch (e) { setError(e instanceof Error ? e.message : "Could not delete restaurant"); }
  }

  async function toggleRestaurant(restaurant: Restaurant) {
    const { _id, __v, providerEmail, providerPassword, ...fields } = restaurant as Restaurant & { _id?: string; __v?: number };
    try { await request(`/admin/restaurants/${restaurant.id}`, { method: "PUT", body: JSON.stringify({ ...fields, isOpen: restaurant.isOpen === false }) }); toast(`${restaurant.name} is now ${restaurant.isOpen === false ? "open" : "closed"}`); await refresh(); }
    catch (e) { setError(e instanceof Error ? e.message : "Could not update restaurant status"); }
  }

  async function saveOrderStatus(order: Order, status: string) {
    try { await request(role === "provider" ? `/provider/orders/${order.id}/status` : `/orders/${order.id}/status`, { method: "PATCH", body: JSON.stringify({ status }) }); toast(`Order ${order.id} updated`); await refresh(); }
    catch (e) { setError(e instanceof Error ? e.message : "Could not update order"); }
  }

  async function saveCoupon(event: FormEvent) {
    event.preventDefault();
    try { await request("/admin/coupons", { method: "POST", body: JSON.stringify(couponDraft) }); setCouponEditor(false); setCouponDraft({ code: "", title: "", discountPercent: 10, maxDiscount: 100, minOrder: 299, freeDelivery: false }); toast("Offer is live"); await refresh(); }
    catch (e) { setError(e instanceof Error ? e.message : "Could not save offer"); }
  }

  async function deleteCoupon(code: string) {
    try { await request(`/admin/coupons/${encodeURIComponent(code)}`, { method: "DELETE" }); toast("Offer removed"); await refresh(); }
    catch (e) { setError(e instanceof Error ? e.message : "Could not remove offer"); }
  }

  async function savePartnerMenu() {
    setPartnerMenuSaving(true);
    setPartnerMenuSaveError("");
    try { await request(`/provider/menu/${partnerRestaurant}`, { method: "PUT", body: JSON.stringify({ menu: partnerMenu, categoryImages: partnerCategoryImages }) }); toast("Menu changes saved successfully"); }
    catch (e) { setPartnerMenuSaveError(e instanceof Error ? e.message : "Could not save menu"); }
    finally { setPartnerMenuSaving(false); }
  }

  async function uploadMenuImage(file:File){
    if(!menuDraft)return;setImageUploading(true);setError("");
    try{const image=await compressMenuImage(file);const uploaded=await request("/uploads/menu",{method:"POST",body:JSON.stringify({image})});setMenuDraft(current=>current?{...current,image:uploaded.url}:current);toast("Dish photo uploaded");}
    catch(e){setError(e instanceof Error?e.message:"Could not upload the dish photo");}
    finally{setImageUploading(false);}
  }

  async function uploadCategoryImage(category:string,file:File,target:"restaurant"|"partner"){
    setCategoryImageUploading(category);
    if(target==="restaurant")setRestaurantFormError("");
    else setError("");
    try{
      const image=await compressMenuImage(file);
      const uploaded=await request("/uploads/menu",{method:"POST",body:JSON.stringify({image})});
      if(target==="restaurant")setRestaurantEditor(current=>current?{...current,categoryImages:{...(current.categoryImages||{}),[category]:uploaded.url}}:current);
      else setPartnerCategoryImages(current=>({...current,[category]:uploaded.url}));
      toast("Category photo uploaded");
    }catch(e){
      const message=e instanceof Error?e.message:"Could not upload the category photo";
      if(target==="restaurant")setRestaurantFormError(message);
      else setError(message);
    }
    finally{setCategoryImageUploading("");}
  }

  function removeCategoryImage(category:string){
    if(!restaurantEditor)return;
    const categoryImages={...(restaurantEditor.categoryImages||{})};
    delete categoryImages[category];
    setRestaurantEditor({...restaurantEditor,categoryImages});
  }

  function removePartnerCategoryImage(category:string){
    setPartnerCategoryImages(current=>{
      const categoryImages={...current};
      delete categoryImages[category];
      return categoryImages;
    });
  }

  async function scanMenuPhoto(file:File,target:"partner"|"restaurant"){
    setOcrBusy(true);setOcrProgress("Starting menu reader…");setError("");setOcrTarget(target);setOcrRawText("");
    let terminateWorker:(()=>Promise<unknown>)|undefined;
    try{
      const {createWorker}=await import("tesseract.js");
      const worker=await createWorker("eng",1,{logger:message=>{if(message.status)setOcrProgress(`${message.status}${message.progress?` · ${Math.round(message.progress*100)}%`:""}`);}});terminateWorker=()=>worker.terminate();
      const bitmap=await createImageBitmap(file);const ratio=bitmap.width/bitmap.height;bitmap.close();
      let items:MenuItem[]=[];let raw="";
      if(ratio>1.18&&ratio<1.50){items=await parseMenuBoardColumns(file,worker,setOcrProgress);raw=items.map(item=>`${item.category}\n${item.name} ${item.price}`).join("\n");}
      else{const result=await worker.recognize(file,{rotateAuto:true},{text:true,blocks:true});raw=result.data.text||"";items=parsePositionedMenu(result.data.blocks);if(!items.length)items=parseMenuPhotoText(raw);}
      const groups=new Set(items.map(item=>item.category?.trim()).filter(Boolean));const qualityIssue=ratio>1.18&&ratio<1.50&&(items.length<15||groups.size<6)?"Only part of this menu was separated into columns. This scan is blocked from saving; use a clear, full menu photo or add/correct the missing categories and scan again.":"";
      setOcrQualityIssue(qualityIssue);
      const reviewText=items.length?items.map(item=>`${item.category}\n${item.name} ${item.price}`).join("\n"):raw;
      setOcrRawText(reviewText);setOcrDrafts(items);setOcrCategories([...new Set(items.map(item=>item.category||"").filter(Boolean))]);setOcrCategoryInput("");
    }catch(e){setError(e instanceof Error?e.message:"Could not read this menu photo. Try a clearer, front-facing image.");}
    finally{if(terminateWorker)await terminateWorker();setOcrBusy(false);setOcrProgress("");}
  }

  async function saveOcrDrafts(){
    if(!ocrDrafts?.length)return;
    if(ocrQualityIssue){setError(ocrQualityIssue);return;}
    const categories=[...new Set(ocrDrafts.map(item=>item.category?.trim()||"").filter(Boolean))];
    const merge=(existing:MenuItem[],incoming:MenuItem[])=>{const merged=[...existing];for(const item of incoming){const key=`${item.category?.trim().toLowerCase()}|${item.name.trim().toLowerCase().replace(/\s+/g," ")}`;const index=merged.findIndex(row=>`${row.category?.trim().toLowerCase()}|${row.name.trim().toLowerCase().replace(/\s+/g," ")}`===key);if(index>=0)merged[index]=item;else merged.push(item);}return merged;};
    if(ocrTarget==="restaurant"){
      if(!restaurantEditor)return;
      setRestaurantEditor({...restaurantEditor,menu:merge(restaurantEditor.menu,ocrDrafts),categories:[...new Set([...(restaurantEditor.categories||[]),...categories])]});
      setOcrDrafts(null);toast("Draft dishes added. Save the restaurant to publish them.");return;
    }
    try{const menu=merge(partnerMenu,ocrDrafts);await request(`/provider/menu/${partnerRestaurant}`,{method:"PUT",body:JSON.stringify({menu})});setPartnerMenu(menu);setOcrDrafts(null);toast(`${ocrDrafts.length} dishes added to your live menu`);}
    catch(e){setError(e instanceof Error?e.message:"Could not save the imported menu");}
  }

  function addOcrCategory(){
    const category=ocrCategoryInput.trim();if(!category)return;
    setOcrCategories(current=>current.includes(category)?current:[...current,category]);
    setOcrDrafts(current=>current?.map(item=>item.category?item:{...item,category})||null);setOcrCategoryInput("");
  }

  async function saveSettings(event: FormEvent) {
    event.preventDefault();
    try { await request("/admin/settings", { method: "PATCH", body: JSON.stringify(settings) }); toast("Platform settings saved"); }
    catch (e) { setError(e instanceof Error ? e.message : "Could not save settings"); }
  }

  if (!token) return <main className="admin-login-page"><div className="login-art"><a href="/" className="admin-brand"><span className="admin-brand-mark">M</span> my<span>canteen</span></a><div className="login-art-copy"><span className="admin-eyebrow">THE CONTROL ROOM</span><h1>Good food<br/>runs on <em>great teams.</em></h1><p>Run your restaurants, menus and orders from one clear workspace.</p><div className="login-benefits"><span>✓ &nbsp;Real-time operations</span><span>✓ &nbsp;One place for every outlet</span><span>✓ &nbsp;Built for growing food brands</span></div></div><span className="login-art-bottom">MY CANTEEN · PARTNER NETWORK</span></div><section className="login-panel"><div className="login-mobile-brand"><span className="admin-brand-mark">M</span> My Canteen</div><div className="login-form-wrap"><span className="admin-eyebrow">WELCOME BACK</span><h2>Sign in to your portal</h2><p className="login-helper">Choose how you want to manage your business.</p><div className="role-switch"><button className={role === "admin" ? "active" : ""} onClick={() => setRole("admin")}>Platform admin</button><button className={role === "provider" ? "active" : ""} onClick={() => setRole("provider")}>Restaurant partner</button></div><form onSubmit={login}><label>Email address<input type="email" value={email} onChange={e => setEmail(e.target.value)} required autoComplete="username"/></label><label>Password<input type="password" value={password} onChange={e => setPassword(e.target.value)} required autoComplete="current-password"/></label>{error && <div className="admin-error">{error}</div>}<button className="admin-primary login-submit" disabled={busy}>{busy ? "Signing in…" : "Continue to dashboard"}<span>→</span></button></form>{DEMO_LOGIN_ENABLED && <div className="demo-note"><span>DEMO ACCESS</span><b>{role === "admin" ? "admin@ziyka.com · admin123" : "provider@ziyka.com · provider123"}</b></div>}<a className="back-store" href="/">← Back to My Canteen</a></div><small className="login-legal">Secure operations portal · My Canteen</small></section></main>;

  const tabs = role === "admin" ? adminTabs : partnerTabs;
  return <main className="admin-shell">
    <input ref={partnerOcrInput} className="hidden-file-input" type="file" accept="image/*" onChange={e=>{const file=e.currentTarget.files?.[0];e.currentTarget.value="";if(file)void scanMenuPhoto(file,"partner");}}/>
    <input ref={restaurantOcrInput} className="hidden-file-input" type="file" accept="image/*" onChange={e=>{const file=e.currentTarget.files?.[0];e.currentTarget.value="";if(file)void scanMenuPhoto(file,"restaurant");}}/>
    <aside className="admin-sidebar"><a href="/" className="admin-brand sidebar-brand"><span className="admin-brand-mark">M</span><span>my<span>canteen</span><small>CONTROL CENTRE</small></span></a><div className="sidebar-label">WORKSPACE</div><nav>{tabs.map(item => <button key={item} className={tab === item ? "selected" : ""} onClick={() => { setTab(item); setQuery(""); }}><Icon name={item === "Partner orders" ? "Orders" : item}/><span>{item}</span>{item === "Orders" && orders.length > 0 && <i>{orders.length}</i>}</button>)}</nav><div className="sidebar-bottom"><div className="signed-user"><span className="user-avatar">{role === "admin" ? "A" : "P"}</span><div><b>{role === "admin" ? "Platform admin" : "Restaurant partner"}</b><small>{email}</small></div></div><button className="sign-out" onClick={signOut}>Sign out <span>↗</span></button><a href="/" className="store-link">← View customer website</a></div></aside>
    <section className="admin-main"><header className="admin-topbar"><div className="breadcrumb">My Canteen <span>/</span> <b>{tab}</b></div><div className="topbar-actions"><span className="service-status"><i/> All systems operational</span><button className="icon-button" onClick={() => void refresh()} title="Refresh data">↻</button><button className="top-avatar">{role === "admin" ? "A" : "P"}</button></div></header><div className="admin-content"><div className="page-heading"><div><span className="admin-eyebrow">{role === "admin" ? "PLATFORM MANAGEMENT" : "RESTAURANT OPERATIONS"}</span><h1>{tab}</h1><p>{tab === "Overview" ? "A live snapshot of how your food business is doing." : tab === "Partner overview" ? "Your restaurant's live orders, sales and payout summary." : tab === "Restaurants" ? "Manage restaurant listings, opening details and menus." : tab === "Menu" ? "Keep your menu accurate, appealing and up to date." : tab === "Orders" || tab === "Partner orders" ? "Track every order from kitchen to customer." : tab === "Promotions" ? "Create offers that bring customers back." : tab === "Customers" ? "Know your customers and keep service personal." : "Set the rules that keep your marketplace running."}</p></div>{tab === "Restaurants" && role === "admin" && <button className="admin-primary" onClick={() => { setRestaurantFormError(""); setRestaurantEditor(emptyRestaurant()); }}><span>＋</span> Add restaurant</button>}{tab === "Promotions" && <button className="admin-primary" onClick={() => setCouponEditor(true)}><span>＋</span> Create offer</button>}</div>
      {notice && <div className="admin-toast"><span>✓</span>{notice}<button onClick={() => setNotice("")}>×</button></div>}{error && <div className="admin-error admin-banner">{error}<button onClick={() => setError("")}>×</button></div>}

      {tab === "Overview" && <>
        <div className="metric-grid"><Metric label="Food sales (GMV)" value={`₹${Number(stats.revenue || 0).toLocaleString("en-IN")}`} delta="Before fees &amp; tax" tone="green" icon="₹"/><Metric label="Platform commission" value={`₹${Number(stats.commission || 0).toLocaleString("en-IN")}`} delta={`${settings.commission}% vendor commission`} tone="orange" icon="%"/><Metric label="Tax collected" value={`₹${Number(stats.tax || 0).toLocaleString("en-IN")}`} delta={`${settings.taxPercent}% customer tax`} tone="purple" icon="T"/><Metric label="Platform charges" value={`₹${Number(stats.platformFees || 0).toLocaleString("en-IN")}`} delta="Customer service fees" tone="blue" icon="＋"/><Metric label="Total orders" value={Number(stats.orders || 0).toLocaleString("en-IN")} delta={`${orders.filter(o => o.status === "Preparing").length} being prepared`} tone="orange" icon="↗"/><Metric label="Restaurants" value={String(stats.restaurants || restaurants.length)} delta={`${restaurants.filter(r => r.isOpen !== false).length} currently open`} tone="blue" icon="⌂"/><Metric label="Customers" value={Number(stats.customers || users.length).toLocaleString("en-IN")} delta="Registered on the platform" tone="purple" icon="♙"/><Metric label="Vendor payouts" value={`₹${Number(stats.settlements || 0).toLocaleString("en-IN")}`} delta="After commission" tone="green" icon="↙"/></div>
        <div className="overview-grid"><section className="panel revenue-panel"><PanelTitle title="Food sales trend" hint="Daily restaurant sales for the last 7 days"/><div className="chart-area"><div className="chart-y"><span>₹{Math.ceil(maxDailyRevenue/1000)}k</span><span>₹{Math.ceil(maxDailyRevenue*.66/1000)}k</span><span>₹{Math.ceil(maxDailyRevenue*.33/1000)}k</span><span>₹0</span></div><div className="chart-plot"><div className="chart-gridlines"><i/><i/><i/><i/></div><div className="chart-bars">{stats.revenueByDay.map((day,index)=><div className="chart-bar-column" key={`${day.label}-${index}`} title={`${day.label}: ₹${day.value.toLocaleString("en-IN")}`}><span className="chart-bar" style={{height:`${Math.max(day.value?5:0,day.value/maxDailyRevenue*100)}%`}}/><small>{day.label}</small></div>)}</div></div></div><div className="chart-total">7 day GMV <b>₹{stats.revenueByDay.reduce((sum,day)=>sum+day.value,0).toLocaleString("en-IN")}</b></div></section><section className="panel status-panel"><PanelTitle title="Order status" hint="Live order breakdown"/>{statusOptions.slice(0, 4).map((s, i) => {const amount = orders.filter(o => o.status === s).length;const pct = orders.length ? Math.round(amount / orders.length * 100) : 0;return <div className="status-row" key={s}><div><span>{s}</span><b>{pct}%</b></div><i><span className={`status-fill fill-${i}`} style={{width:`${pct}%`}}/></i></div>})}</section></div>
        <section className="panel table-panel"><div className="panel-heading-row"><PanelTitle title="Recent orders" hint="Latest activity across your restaurants"/><button className="text-link" onClick={() => setTab("Orders")}>View all →</button></div><OrderTable orders={orders.slice(0, 5)} onStatus={saveOrderStatus} compact/></section>
      </>}

      {tab === "Partner overview" && <><div className="metric-grid partner-metrics"><Metric label="Restaurant orders" value={String(orders.length)} delta="All order statuses" tone="orange" icon="↗"/><Metric label="Food sales" value={`₹${orders.reduce((sum,o)=>sum+Number(o.subtotal||0),0).toLocaleString("en-IN")}`} delta="Before commission" tone="green" icon="₹"/><Metric label="Your settlement" value={`₹${orders.reduce((sum,o)=>sum+Number(o.settlementAmount??o.subtotal??0),0).toLocaleString("en-IN")}`} delta="After platform commission" tone="blue" icon="↙"/><Metric label="Needs attention" value={String(orders.filter(o=>["Confirmed","Preparing"].includes(o.status)).length)} delta="New or in preparation" tone="purple" icon="!"/></div><section className="panel table-panel"><div className="panel-heading-row"><PanelTitle title="Latest restaurant orders" hint="Accept, prepare and complete customer orders"/><button className="text-link" onClick={()=>setTab("Partner orders")}>Manage orders →</button></div><OrderTable orders={orders.slice(0,5)} onStatus={saveOrderStatus}/></section></>}

      {(tab === "Orders" || tab === "Partner orders") && <section className="panel table-panel"><div className="panel-heading-row"><PanelTitle title="Order management" hint={`${orders.length} order records`}/><SearchBox value={query} onChange={setQuery} placeholder="Search order or restaurant"/></div><OrderTable orders={filteredOrders} onStatus={saveOrderStatus}/></section>}

      {tab === "Restaurants" && <section className="panel table-panel"><div className="panel-heading-row"><PanelTitle title="Your restaurants" hint={`${restaurants.length} locations on the platform`}/><SearchBox value={query} onChange={setQuery} placeholder="Search restaurants"/></div><div className="restaurant-admin-list">{filteredRestaurants.map(r => <article className="restaurant-admin-card" key={r.id}><div className="restaurant-thumb" style={r.image ? {backgroundImage:`url(${r.image})`} : undefined}><span>{r.name.slice(0,1)}</span></div><div className="restaurant-admin-info"><div className="restaurant-name-line"><h3>{r.name}</h3><span className={`open-pill ${r.isOpen === false ? "closed" : ""}`}><i/>{r.isOpen === false ? "Closed" : "Open"}</span></div><p>{r.cuisine.join(" · ")}</p><small>★ {r.rating} <i/> {r.deliveryTime} <i/> ₹{r.costForTwo} for two</small></div><div className="restaurant-actions"><button className="secondary-button" onClick={() => { setRestaurantFormError(""); setRestaurantEditor({...r, cuisine: [...r.cuisine], menu: [...(r.menu || [])]}); }}>Edit details &amp; menu</button><button className="secondary-button store-toggle" onClick={() => void toggleRestaurant(r)}>{r.isOpen === false ? "Open store" : "Close store"}</button><button className="danger-icon" title="Delete restaurant" onClick={() => void deleteRestaurant(r)}>×</button></div></article>)}{filteredRestaurants.length === 0 && <Empty title="No restaurants found" detail="Try another search or add your first restaurant."/>}</div></section>}

      {tab === "Customers" && <section className="panel table-panel"><div className="panel-heading-row"><PanelTitle title="Customer directory" hint={`${users.length} registered accounts`}/><SearchBox value={query} onChange={setQuery} placeholder="Search customers"/></div><div className="data-table-wrap"><table className="data-table"><thead><tr><th>CUSTOMER</th><th>CONTACT</th><th>ORDERS</th><th>ACCOUNT</th><th/></tr></thead><tbody>{users.filter(u => `${u.name} ${u.email} ${u.phone}`.toLowerCase().includes(query.toLowerCase())).map(u => <tr key={u.id}><td><div className="table-person"><span className="person-avatar">{u.name?.slice(0,1).toUpperCase()}</span><span><b>{u.name}</b><small>Joined customer</small></span></div></td><td><span>{u.email}</span><small className="cell-sub">{u.phone || "Phone not provided"}</small></td><td>{orders.filter(o => o.userId === u.id).length}</td><td><span className={`account-pill ${(u.status || "Active") === "Active" ? "active" : "paused"}`}><i/>{u.status || "Active"}</span></td><td><button className="secondary-button small-action" onClick={() => request(`/admin/users/${u.id}/status`, { method: "PATCH", body: JSON.stringify({ status: u.status === "Suspended" ? "Active" : "Suspended" }) }).then(refresh).then(() => toast("Customer account updated")).catch(e => setError(e.message))}>{u.status === "Suspended" ? "Reactivate" : "Suspend"}</button></td></tr>)}</tbody></table></div>{users.length === 0 && <Empty title="No customers yet" detail="New customer accounts will appear here."/>}</section>}

      {tab === "Promotions" && <section className="panel table-panel"><div className="panel-heading-row"><PanelTitle title="Offers & coupons" hint="Create discounts and delivery offers"/><button className="admin-primary" onClick={() => setCouponEditor(true)}>＋ Create offer</button></div><div className="coupon-grid">{coupons.map(c => <article className="coupon-card" key={c.code}><span className="coupon-icon">%</span><div className="coupon-card-top"><b>{c.code}</b><button className="danger-icon" onClick={() => void deleteCoupon(c.code)} title="Delete offer">×</button></div><h3>{c.title}</h3><p>{c.freeDelivery ? "Free delivery" : c.discountPercent ? `${c.discountPercent}% off · up to ₹${c.maxDiscount || "—"}` : `₹${c.flat || 0} off`} on orders over ₹{c.minOrder || 0}</p><span className="coupon-live"><i/> LIVE</span></article>)}{coupons.length === 0 && <Empty title="No active offers" detail="Create your first offer to bring customers back."/>}</div></section>}

      {tab === "Settings" && <form className="settings-layout" onSubmit={saveSettings}><section className="panel settings-panel"><PanelTitle title="Marketplace settings" hint="Configure the customer experience and delivery rules"/><div className="settings-fields"><Field label="Marketplace name"><input value={settings.platformName} onChange={e => setSettings({...settings, platformName:e.target.value})}/></Field><Field label="Customer support email"><input type="email" value={settings.supportEmail} onChange={e => setSettings({...settings, supportEmail:e.target.value})}/></Field><Field label="Restaurant commission (%)"><input type="number" min="0" max="100" value={settings.commission} onChange={e => setSettings({...settings, commission:Number(e.target.value)})}/></Field><Field label="Customer tax / GST (%)"><input type="number" min="0" max="100" step="0.1" value={settings.taxPercent} onChange={e => setSettings({...settings,taxPercent:Number(e.target.value)})}/></Field><Field label="Platform charge per vendor order (₹)"><input type="number" min="0" value={settings.platformFee} onChange={e => setSettings({...settings,platformFee:Number(e.target.value)})}/></Field><Field label="Minimum order (₹)"><input type="number" min="0" value={settings.minOrder} onChange={e => setSettings({...settings, minOrder:Number(e.target.value)})}/></Field><Field label="Delivery fee (₹)"><input type="number" min="0" value={settings.deliveryFee} onChange={e => setSettings({...settings, deliveryFee:Number(e.target.value)})}/></Field><Field label="Free delivery above (₹)"><input type="number" min="0" value={settings.freeDeliveryAbove} onChange={e => setSettings({...settings, freeDeliveryAbove:Number(e.target.value)})}/></Field></div><div className="settings-toggle"><div><b>Accepting orders</b><small>Customers can place new orders on the platform</small></div><button type="button" className={`toggle ${settings.acceptingOrders ? "on" : ""}`} onClick={() => setSettings({...settings, acceptingOrders:!settings.acceptingOrders})}><i/></button></div><button className="admin-primary settings-save">Save settings <span>→</span></button></section><aside className="panel settings-note"><span className="settings-note-icon">✦</span><h3>Transparent fees, healthy marketplace.</h3><p>Commission is deducted from the restaurant payout. Tax, platform fee and delivery fee are shown clearly to customers before COD checkout.</p><div><span>Platform health</span><b><i/> Operational</b></div></aside></form>}

      {tab === "Menu" && (
        <>
          <section className="menu-toolbar panel">
            <div><PanelTitle title="Menu catalogue" hint="Changes sync to your live restaurant listing"/></div>
            <label className="restaurant-select">Restaurant<select value={partnerRestaurant} onChange={e => setPartnerRestaurant(e.target.value)}>{restaurants.map(r => <option key={r.id} value={r.id}>{r.name}</option>)}</select></label>
          </section>
          <section className="panel menu-admin-panel">
            <div className="panel-heading-row">
              <div><h2 className="menu-section-heading">Menu items <span>{partnerMenu.length}</span></h2><p className="section-hint">Manage dishes, photos, pricing and availability.</p></div>
              <div className="menu-header-actions">
                <button className="secondary-button import-menu-button" onClick={()=>partnerOcrInput.current?.click()}>Import menu photo</button>
                <button className="admin-primary" onClick={() => setMenuDraft({id:`m${Date.now()}`,name:"",description:"",price:0,veg:true,available:true,category:partnerMenu[0]?.category||""})}>＋ Add menu item</button>
              </div>
            </div>
            <section className="category-photo-section partner-category-photo-section" aria-label="Menu category photos">
              <div className="category-photo-heading"><h3>Category photos</h3><p>Upload or change the photo customers see for each category. Save changes below to publish.</p></div>
              {partnerMenuLoading ? <p className="category-photo-empty">Loading categories…</p> : partnerMenuCategories.length > 0 ? (
                <div className="category-photo-grid">
                  {partnerMenuCategories.map((category,index) => {
                    const image=partnerCategoryImages[category];
                    const fallbackImage=partnerMenu.find(item=>item.category?.trim()===category&&item.image)?.image;
                    const inputId=`partner-category-photo-${index}`;
                    return (
                      <article className="category-photo-card" key={category}>
                        <div className="category-photo-preview">{image||fallbackImage?<img src={image||fallbackImage} alt={`${category} category`}/>:<span>＋</span>}</div>
                        <div className="category-photo-details">
                          <b>{category}</b>
                          <input id={inputId} className="hidden-file-input" type="file" accept="image/jpeg,image/png,image/webp" disabled={Boolean(categoryImageUploading)} onChange={e=>{const file=e.currentTarget.files?.[0];e.currentTarget.value="";if(file)void uploadCategoryImage(category,file,"partner");}}/>
                          <div className="category-photo-actions">
                            <label htmlFor={inputId} className={`secondary-button ${categoryImageUploading?"disabled":""}`}>{categoryImageUploading===category?"Uploading…":image?"Change photo":"Upload photo"}</label>
                            {image&&<button type="button" className="category-photo-reset" disabled={Boolean(categoryImageUploading)} onClick={()=>removePartnerCategoryImage(category)}>Use automatic image</button>}
                          </div>
                        </div>
                      </article>
                    );
                  })}
                </div>
              ) : <p className="category-photo-empty">Add a dish with a category to set category photos.</p>}
            </section>
            <div className="menu-admin-list">
              {partnerMenuLoading ? <p className="no-menu-yet">Loading your menu…</p> : partnerMenu.map((m,i) => <article key={m.id} className="menu-admin-row">{m.image?<img className="menu-row-thumb" src={m.image} alt=""/>:<span className={`food-type ${m.veg ? "veg-type" : "nonveg-type"}`}>●</span>}<div className="menu-admin-info"><b>{m.name}</b><p>{m.category?`${m.category}${m.subcategory?` · ${m.subcategory}`:""} · `:""}{m.description || "No description added"}</p></div><strong>₹{m.price}</strong><span className={`availability ${m.available === false ? "unavailable" : ""}`}><i/>{m.available === false ? "Unavailable" : "Available"}</span><button className="secondary-button small-action" onClick={() => setMenuDraft({...m, _index:i} as MenuItem & {_index:number})}>Edit</button><button className="danger-icon" onClick={() => setPartnerMenu(partnerMenu.filter((_,j) => j !== i))}>×</button></article>)}
              {!partnerMenuLoading && partnerMenu.length === 0 && <Empty title="Your menu is empty" detail="Import a menu photo or add your first dish."/>}
            </div>
            <div className="menu-save-row">
              <div className="menu-save-copy"><span>Remember to save after making changes.</span>{partnerMenuSaveError&&<small className="menu-save-error" role="alert">{partnerMenuSaveError}</small>}</div>
              <button className="admin-primary" disabled={Boolean(categoryImageUploading)||partnerMenuSaving} onClick={() => void savePartnerMenu()}>{partnerMenuSaving?"Saving…":categoryImageUploading?"Uploading photo…":"Save menu changes"}</button>
            </div>
          </section>
        </>
      )}
    </div></section>

    {restaurantEditor && (
      <div className="admin-modal-backdrop" onMouseDown={e => e.target === e.currentTarget && !categoryImageUploading && setRestaurantEditor(null)}>
        <form className="admin-modal restaurant-modal" onSubmit={saveRestaurant}>
          <div className="modal-heading">
            <div><span className="admin-eyebrow">RESTAURANT PROFILE</span><h2>{restaurantEditor.id ? "Edit restaurant" : "Add a restaurant"}</h2><p>Set up the listing customers will see.</p></div>
            <button type="button" className="modal-close" disabled={Boolean(categoryImageUploading)} onClick={() => setRestaurantEditor(null)}>×</button>
          </div>
          <div className="restaurant-form-grid">
            <Field label="Restaurant name"><input required placeholder="e.g. The Curry House" value={restaurantEditor.name} onChange={e => setRestaurantEditor({...restaurantEditor,name:e.target.value})}/></Field>
            <Field label="Cuisine (comma separated)"><input required placeholder="Indian, Biryani, Chinese" value={restaurantEditor.cuisine.join(", ")} onChange={e => setRestaurantEditor({...restaurantEditor,cuisine:e.target.value.split(",").map(s=>s.trim())})}/></Field>
            <Field label="Delivery time"><input placeholder="25-30 min" value={restaurantEditor.deliveryTime} onChange={e => setRestaurantEditor({...restaurantEditor,deliveryTime:e.target.value})}/></Field>
            <Field label="Cost for two (₹)"><input type="number" min="0" value={restaurantEditor.costForTwo} onChange={e => setRestaurantEditor({...restaurantEditor,costForTwo:Number(e.target.value)})}/></Field>
            <Field label="Rating"><input type="number" min="0" max="5" step="0.1" value={restaurantEditor.rating} onChange={e => setRestaurantEditor({...restaurantEditor,rating:Number(e.target.value)})}/></Field>
            <Field label="Distance"><input placeholder="2 km" value={restaurantEditor.distance || ""} onChange={e => setRestaurantEditor({...restaurantEditor,distance:e.target.value})}/></Field>
            <Field label="Offer badge"><input placeholder="20% off" value={restaurantEditor.offer || ""} onChange={e => setRestaurantEditor({...restaurantEditor,offer:e.target.value})}/></Field>
            <Field label="Cover image URL"><input placeholder="https://…" value={restaurantEditor.image || ""} onChange={e => setRestaurantEditor({...restaurantEditor,image:e.target.value})}/></Field>
            <Field label="Partner login email"><input type="email" placeholder="owner@restaurant.in" value={restaurantEditor.providerEmail || ""} onChange={e => setRestaurantEditor({...restaurantEditor,providerEmail:e.target.value})}/></Field>
            <Field label={restaurantEditor.id ? "Reset partner password (optional)" : "Partner password"}><input type="password" autoComplete="new-password" placeholder={restaurantEditor.id ? "Leave blank to keep current" : "At least 6 characters"} value={restaurantEditor.providerPassword || ""} onChange={e => setRestaurantEditor({...restaurantEditor,providerPassword:e.target.value})}/></Field>
          </div>
          <section aria-label="Delivery area">
            <div className="editor-menu-heading">
              <div><h3>Delivery area</h3><p>Enter the canteen location and maximum straight-line delivery distance in kilometres.</p></div>
              <button type="button" className="secondary-button" onClick={useRestaurantLocation} disabled={locatingRestaurant}>{locatingRestaurant ? "Finding location…" : "Use current location"}</button>
            </div>
            <p className="section-hint">Use current location only when you are at the canteen. Leave all three fields blank if its location is not set yet; delivery range will not be enforced.</p>
            <div className="restaurant-form-grid" style={{marginTop:12}}>
              <Field label="Canteen latitude"><input type="number" min="-90" max="90" step="any" placeholder="e.g. 30.7333" value={restaurantEditor.latitude ?? ""} onChange={e => setRestaurantEditor({...restaurantEditor,latitude:e.target.value})}/></Field>
              <Field label="Canteen longitude"><input type="number" min="-180" max="180" step="any" placeholder="e.g. 76.7794" value={restaurantEditor.longitude ?? ""} onChange={e => setRestaurantEditor({...restaurantEditor,longitude:e.target.value})}/></Field>
              <Field label="Delivery radius (km)"><input type="number" min="0" step="any" placeholder="e.g. 5" value={restaurantEditor.deliveryRadiusKm ?? ""} onChange={e => setRestaurantEditor({...restaurantEditor,deliveryRadiusKm:e.target.value})}/></Field>
            </div>
          </section>
          <label className="restaurant-open-switch">
            <input type="checkbox" checked={restaurantEditor.isOpen !== false} onChange={e => setRestaurantEditor({...restaurantEditor,isOpen:e.target.checked})}/>
            <span><b>Accepting orders</b><small>Customers can order from this restaurant</small></span>
          </label>
          <div className="editor-menu-heading">
            <div><h3>Menu items <span>{restaurantEditor.menu.length}</span></h3><p>Import your board photo or add and verify dishes by hand.</p></div>
            <div className="menu-header-actions">
              <button type="button" className="secondary-button import-menu-button" onClick={()=>restaurantOcrInput.current?.click()}>Import menu photo</button>
              <button type="button" className="secondary-button" onClick={() => setMenuDraft({id:`m${Date.now()}`,name:"",description:"",price:0,veg:true,available:true,category:restaurantEditor.menu[0]?.category||"",_editor:"restaurant"} as MenuItem & {_editor:string})}>＋ Add dish</button>
            </div>
          </div>
          <div className="editor-menu-list">
            {restaurantEditor.menu.map((m,i) => <div key={m.id} className="editor-menu-row">{m.image?<img className="menu-row-thumb" src={m.image} alt=""/>:<span className={`food-type ${m.veg ? "veg-type" : "nonveg-type"}`}>●</span>}<div><b>{m.name}</b><small>{m.category?`${m.category}${m.subcategory?` · ${m.subcategory}`:""} · `:""}{m.description}</small></div><strong>₹{m.price}</strong><button type="button" className="secondary-button small-action" onClick={() => setMenuDraft({...m,_index:i,_editor:"restaurant"} as MenuItem & {_index:number;_editor:string})}>Edit</button><button type="button" className="danger-icon" onClick={() => setRestaurantEditor({...restaurantEditor,menu:restaurantEditor.menu.filter((_,j)=>j!==i)})}>×</button></div>)}
            {restaurantEditor.menu.length === 0 && <p className="no-menu-yet">No dishes added yet. Add your first menu item above.</p>}
          </div>
          <section className="category-photo-section" aria-label="Menu category photos">
            <div className="category-photo-heading"><h3>Category photos</h3><p>Choose the photo customers see for each menu category.</p></div>
            {restaurantMenuCategories.length > 0 ? (
              <div className="category-photo-grid">
                {restaurantMenuCategories.map((category,index) => {
                  const image = restaurantEditor.categoryImages?.[category];
                  const fallbackImage = restaurantEditor.menu.find(item => item.category?.trim() === category && item.image)?.image;
                  const inputId = `category-photo-${index}`;
                  return (
                    <article className="category-photo-card" key={category}>
                      <div className="category-photo-preview">
                        {image || fallbackImage ? <img src={image || fallbackImage} alt={`${category} category`}/> : <span>＋</span>}
                      </div>
                      <div className="category-photo-details">
                        <b>{category}</b>
                        <input id={inputId} className="hidden-file-input" type="file" accept="image/jpeg,image/png,image/webp" disabled={Boolean(categoryImageUploading)} onChange={e=>{const file=e.currentTarget.files?.[0];e.currentTarget.value="";if(file)void uploadCategoryImage(category,file,"restaurant");}}/>
                        <div className="category-photo-actions">
                          <label htmlFor={inputId} className={`secondary-button ${categoryImageUploading ? "disabled" : ""}`}>{categoryImageUploading === category ? "Uploading…" : image ? "Change photo" : "Upload photo"}</label>
                          {image && <button type="button" className="category-photo-reset" disabled={Boolean(categoryImageUploading)} onClick={()=>removeCategoryImage(category)}>Use automatic image</button>}
                        </div>
                      </div>
                    </article>
                  );
                })}
              </div>
            ) : <p className="category-photo-empty">Add a dish with a category to set category photos.</p>}
          </section>
          {restaurantFormError && <div className="admin-error" role="alert" style={{marginTop:12}}>{restaurantFormError}</div>}
          <div className="modal-actions"><button type="button" className="secondary-button" disabled={Boolean(categoryImageUploading)} onClick={() => setRestaurantEditor(null)}>Cancel</button><button className="admin-primary" disabled={busy || Boolean(categoryImageUploading)}>{busy ? "Saving…" : categoryImageUploading ? "Uploading photo…" : "Save restaurant"}</button></div>
        </form>
      </div>
    )}

    {couponEditor && <div className="admin-modal-backdrop" onMouseDown={e=>e.target===e.currentTarget&&setCouponEditor(false)}><form className="admin-modal coupon-modal" onSubmit={saveCoupon}><div className="modal-heading"><div><span className="admin-eyebrow">CUSTOMER PROMOTION</span><h2>Create an offer</h2><p>Set a clear discount and minimum order.</p></div><button type="button" className="modal-close" onClick={()=>setCouponEditor(false)}>×</button></div><div className="coupon-form-grid"><Field label="Coupon code"><input required value={couponDraft.code} onChange={e=>setCouponDraft({...couponDraft,code:e.target.value.toUpperCase()})} placeholder="WEEKEND20"/></Field><Field label="Offer title"><input required value={couponDraft.title} onChange={e=>setCouponDraft({...couponDraft,title:e.target.value})} placeholder="Weekend treat"/></Field><Field label="Discount (%)"><input type="number" min="0" max="100" value={couponDraft.discountPercent || 0} onChange={e=>setCouponDraft({...couponDraft,discountPercent:Number(e.target.value),freeDelivery:false})}/></Field><Field label="Maximum discount (₹)"><input type="number" min="0" value={couponDraft.maxDiscount || 0} onChange={e=>setCouponDraft({...couponDraft,maxDiscount:Number(e.target.value)})}/></Field><Field label="Minimum order (₹)"><input type="number" min="0" value={couponDraft.minOrder || 0} onChange={e=>setCouponDraft({...couponDraft,minOrder:Number(e.target.value)})}/></Field><label className="check-field"><input type="checkbox" checked={Boolean(couponDraft.freeDelivery)} onChange={e=>setCouponDraft({...couponDraft,freeDelivery:e.target.checked,discountPercent:e.target.checked?0:10})}/> Free delivery offer</label></div><div className="modal-actions"><button type="button" className="secondary-button" onClick={()=>setCouponEditor(false)}>Cancel</button><button className="admin-primary">Publish offer</button></div></form></div>}

    {ocrBusy&&<div className="admin-modal-backdrop"><section className="ocr-progress-modal"><span className="ocr-spinner"/><span className="admin-eyebrow">MENU PHOTO IMPORT</span><h2>Reading your menu…</h2><p>{ocrProgress||"Preparing OCR"}</p><small>First scan may take a little longer while the English text model loads.</small></section></div>}
    {ocrDrafts!==null&&<div className="admin-modal-backdrop" onMouseDown={e=>e.target===e.currentTarget&&setOcrDrafts(null)}><section className="admin-modal ocr-review-modal"><div className="modal-heading"><div><span className="admin-eyebrow">PHOTO TO MENU</span><h2>Review detected dishes</h2><p>{ocrDrafts.length} products found · fix any OCR mistakes before publishing.</p></div><button type="button" className="modal-close" onClick={()=>setOcrDrafts(null)}>×</button></div><div className="ocr-review-note"><b>Check names and prices carefully.</b> Handwritten marks, glare and tilted photos can affect recognition. You can edit every field below.</div>{ocrQualityIssue&&<div className="admin-error ocr-quality-error">{ocrQualityIssue}</div>}<div className="ocr-category-tools"><label className="admin-field"><span>Detected categories</span><div className="category-chips">{ocrCategories.map(category=><span key={category}>{category}</span>)}{!ocrCategories.length&&<small>No headings detected yet</small>}</div></label><div className="ocr-add-category"><input value={ocrCategoryInput} onChange={e=>setOcrCategoryInput(e.target.value)} placeholder="Add a category"/><button type="button" className="secondary-button" onClick={addOcrCategory}>＋ Add</button></div></div><div className="ocr-product-list">{ocrDrafts.map((item,index)=><article className="ocr-product-row" key={item.id}><span className="ocr-row-number">{index+1}</span><label className="admin-field"><span>Product name</span><input value={item.name} onChange={e=>setOcrDrafts(current=>current?.map((row,i)=>i===index?{...row,name:e.target.value}:row)||null)}/></label><label className="admin-field"><span>Category</span><select value={item.category||""} onChange={e=>setOcrDrafts(current=>current?.map((row,i)=>i===index?{...row,category:e.target.value}:row)||null)}><option value="">Choose category</option>{ocrCategories.map(category=><option key={category}>{category}</option>)}</select></label><label className="admin-field"><span>Subcategory</span><input value={item.subcategory||""} onChange={e=>setOcrDrafts(current=>current?.map((row,i)=>i===index?{...row,subcategory:e.target.value}:row)||null)} placeholder="Veg, Non-veg…"/></label><label className="admin-field price-field"><span>Price ₹</span><input type="number" min="0" value={item.price} onChange={e=>setOcrDrafts(current=>current?.map((row,i)=>i===index?{...row,price:Number(e.target.value)}:row)||null)}/></label><label className="ocr-veg-check"><input type="checkbox" checked={item.veg} onChange={e=>setOcrDrafts(current=>current?.map((row,i)=>i===index?{...row,veg:e.target.checked,subcategory:e.target.checked?"Veg":"Non-veg"}:row)||null)}/> Veg</label><button type="button" className="danger-icon" aria-label={`Remove ${item.name}`} onClick={()=>setOcrDrafts(current=>current?.filter((_,i)=>i!==index)||null)}>×</button></article>)}{!ocrDrafts.length&&<Empty title="No products detected" detail="Add items manually below or edit the recognized text."/>}</div><div className="ocr-footer-actions"><button type="button" className="secondary-button" onClick={()=>setOcrDrafts(current=>[...(current||[]),{id:`m${Date.now()}`,name:"",description:"",price:0,veg:true,available:true,category:ocrCategories[0]||""}])}>＋ Add product manually</button><details className="ocr-raw-details"><summary>Review recognized text</summary><textarea rows={5} value={ocrRawText} onChange={e=>setOcrRawText(e.target.value)}/><button type="button" className="secondary-button" onClick={()=>{const items=parseMenuPhotoText(ocrRawText);setOcrDrafts(items);setOcrCategories([...new Set(items.map(item=>item.category||"").filter(Boolean))]);}}>Rebuild product drafts</button></details></div><div className="modal-actions"><button type="button" className="secondary-button" onClick={()=>setOcrDrafts(null)}>Cancel</button><button type="button" className="admin-primary" disabled={!ocrDrafts.length||Boolean(ocrQualityIssue)} onClick={()=>void saveOcrDrafts()}>{ocrTarget==="partner"?"Add products to live menu":"Add products to restaurant draft"} <span>→</span></button></div></section></div>}
    {menuDraft && <div className="admin-modal-backdrop" onMouseDown={e=>e.target===e.currentTarget&&setMenuDraft(null)}><form className="admin-modal menu-item-modal" onSubmit={e=>{e.preventDefault();const draft=menuDraft as MenuItem & {_index?:number;_editor?:string};const item={id:draft.id,name:draft.name,description:draft.description,price:Number(draft.price),veg:draft.veg,available:draft.available,image:draft.image,category:draft.category,subcategory:draft.subcategory};if(draft._editor==="restaurant"&&restaurantEditor){const updated=[...restaurantEditor.menu];if(draft._index!==undefined)updated[draft._index]=item;else updated.push(item);setRestaurantEditor({...restaurantEditor,menu:updated,categories:[...new Set([...(restaurantEditor.categories||[]),item.category||""])].filter(Boolean)});}else if(draft._index!==undefined){const updated=[...partnerMenu];updated[draft._index]=item;setPartnerMenu(updated);}else setPartnerMenu([...partnerMenu,item]);setMenuDraft(null);}}><div className="modal-heading"><div><span className="admin-eyebrow">MENU CATALOGUE</span><h2>{menuDraft.name ? "Edit menu item" : "Add a menu item"}</h2><p>Give customers the details they need to order.</p></div><button type="button" className="modal-close" onClick={()=>setMenuDraft(null)}>×</button></div><Field label="Dish name"><input required autoFocus value={menuDraft.name} onChange={e=>setMenuDraft({...menuDraft,name:e.target.value})} placeholder="e.g. Paneer butter masala"/></Field><div className="menu-photo-uploader"><label className="admin-field"><span>Dish photo</span><input className="file-input" type="file" accept="image/jpeg,image/png,image/webp" onChange={e=>{const file=e.currentTarget.files?.[0];e.currentTarget.value="";if(file)void uploadMenuImage(file)}}/><small>{imageUploading?"Uploading photo…":"JPG, PNG or WebP · compressed before upload"}</small></label>{menuDraft.image?<div className="photo-preview"><img src={menuDraft.image} alt="Menu item preview"/><button type="button" className="secondary-button" onClick={()=>setMenuDraft({...menuDraft,image:""})}>Remove photo</button></div>:<div className="photo-placeholder"><span>＋</span><small>Dish image preview</small></div>}</div><div className="menu-item-fields category-fields"><Field label="Category"><input value={menuDraft.category||""} onChange={e=>setMenuDraft({...menuDraft,category:e.target.value})} placeholder="e.g. Burgers"/></Field><Field label="Subcategory"><input value={menuDraft.subcategory||""} onChange={e=>setMenuDraft({...menuDraft,subcategory:e.target.value})} placeholder="e.g. Veg"/></Field></div><Field label="Description"><textarea rows={3} value={menuDraft.description} onChange={e=>setMenuDraft({...menuDraft,description:e.target.value})} placeholder="A short, appetising description"/></Field><div className="menu-item-fields"><Field label="Price (₹)"><input required type="number" min="0" value={menuDraft.price || ""} onChange={e=>setMenuDraft({...menuDraft,price:Number(e.target.value)})}/></Field><label className="check-field"><input type="checkbox" checked={menuDraft.veg} onChange={e=>setMenuDraft({...menuDraft,veg:e.target.checked,subcategory:e.target.checked?"Veg":"Non-veg"})}/> Vegetarian</label><label className="check-field"><input type="checkbox" checked={menuDraft.available!==false} onChange={e=>setMenuDraft({...menuDraft,available:e.target.checked})}/> Available to order</label></div><div className="modal-actions"><button type="button" className="secondary-button" onClick={()=>setMenuDraft(null)}>Cancel</button><button className="admin-primary" disabled={imageUploading}>{imageUploading?"Uploading photo…":"Save menu item"}</button></div></form></div>}
  </main>;
}

function Metric({label,value,delta,tone,icon}:{label:string;value:string;delta:string;tone:string;icon:string}){return <article className="metric-card"><span className={`metric-icon ${tone}`}>{icon}</span><div><small>{label}</small><h2>{value}</h2><p>{delta}</p></div><span className="metric-spark">↗</span></article>}
function PanelTitle({title,hint}:{title:string;hint:string}){return <div className="panel-title"><h2>{title}</h2><p>{hint}</p></div>}
function SearchBox({value,onChange,placeholder}:{value:string;onChange:(v:string)=>void;placeholder:string}){return <label className="admin-search"><span>⌕</span><input value={value} onChange={e=>onChange(e.target.value)} placeholder={placeholder}/></label>}
function Field({label,children}:{label:string;children:ReactNode}){return <label className="admin-field"><span>{label}</span>{children}</label>}
function Empty({title,detail}:{title:string;detail:string}){return <div className="admin-empty"><span>⌕</span><b>{title}</b><p>{detail}</p></div>}
function OrderTable({orders,onStatus,compact=false}:{orders:Order[];onStatus:(o:Order,s:string)=>void;compact?:boolean}){
  const [selectedOrder,setSelectedOrder]=useState<Order|null>(null);
  return <>
    <div className="data-table-wrap"><table className="data-table"><thead><tr><th>ORDER</th><th>RESTAURANT</th><th>PLACED</th><th>COD TOTAL / PAYOUT</th><th>STATUS</th>{!compact&&<th>UPDATE</th>}</tr></thead><tbody>{orders.map((o,i)=><tr key={o.id}><td><button type="button" className={orderDetailsStyles.orderDetailsTrigger} onClick={()=>setSelectedOrder(o)} aria-label={`View details and delivery address for order ${o.id}`}><b className="order-id">#{o.id?.slice(-7).toUpperCase() || `MC${10021+i}`}</b><small className="cell-sub">{o.items?.length || 0} items · {o.customer?.name||"Customer"}</small><small className={orderDetailsStyles.viewOrderDetails}>View order details →</small></button></td><td>{o.restaurantName || "My Canteen"}</td><td>{o.createdAt?new Date(o.createdAt).toLocaleString("en-IN",{day:"numeric",month:"short",hour:"2-digit",minute:"2-digit"}):"Today"}</td><td><b>₹{Number(o.total||0).toLocaleString("en-IN")}</b><small className="cell-sub">Vendor payout ₹{Number(o.settlementAmount??o.subtotal??o.total??0).toLocaleString("en-IN")} · COD</small></td><td><span className={`order-status ${String(o.status).toLowerCase().replaceAll(" ","-")}`}><i/>{o.status}</span></td>{!compact&&<td><select className="status-select" value={o.status} onChange={e=>onStatus(o,e.target.value)}>{statusOptions.map(s=><option key={s}>{s}</option>)}</select></td>}</tr>)}</tbody></table>{orders.length===0&&<Empty title="No orders yet" detail="New orders will appear here as customers check out."/>}</div>
    {selectedOrder&&<OrderDetailsDialog order={selectedOrder} onClose={()=>setSelectedOrder(null)}/>}
  </>;
}

function OrderDetailsDialog({order,onClose}:{order:Order;onClose:()=>void}){
  const addressParts=[order.address?.label,order.address?.line1,order.address?.city,order.address?.pincode].filter(Boolean);
  const addressText=addressParts.join(", ");
  const hasCoordinates=[order.address?.latitude,order.address?.longitude].every(value=>value!==undefined&&value!==null&&value!==""&&Number.isFinite(Number(value)));
  const mapQuery=hasCoordinates?`${order.address?.latitude},${order.address?.longitude}`:addressText;
  const itemCount=order.items.reduce((total,item)=>total+Number(item.quantity||1),0);
  return <div className="admin-modal-backdrop" onMouseDown={event=>event.target===event.currentTarget&&onClose()}>
    <section className={`admin-modal ${orderDetailsStyles.dialog}`} role="dialog" aria-modal="true" aria-labelledby="order-details-title">
      <div className="modal-heading"><div><span className="admin-eyebrow">ORDER DETAILS · {itemCount} ITEMS</span><h2 id="order-details-title">#{order.id.slice(-7).toUpperCase()}</h2><p>{order.restaurantName} · {order.createdAt?new Date(order.createdAt).toLocaleString("en-IN",{dateStyle:"medium",timeStyle:"short"}):"Order time unavailable"}</p></div><button type="button" className="modal-close" onClick={onClose} aria-label="Close order details">×</button></div>
      <div className={orderDetailsStyles.addressCard}>
        <div className={orderDetailsStyles.cardHeading}><span className={orderDetailsStyles.addressIcon}>⌖</span><div><b>Deliver this order to</b><small>Customer delivery address</small></div></div>
        <p className={orderDetailsStyles.addressText}>{addressText||"Delivery address was not included with this order."}</p>
        {order.customer?.name&&<p className={orderDetailsStyles.customerName}>{order.customer.name}</p>}
        {order.customer?.phone&&<a className={orderDetailsStyles.phoneLink} href={`tel:${order.customer.phone}`}>Call customer · {order.customer.phone}</a>}
        {mapQuery&&<a className={orderDetailsStyles.mapLink} href={`https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(mapQuery)}`} target="_blank" rel="noopener noreferrer">Open delivery location in Maps <span>↗</span></a>}
      </div>
      <div className={orderDetailsStyles.infoGrid}>
        <div className={orderDetailsStyles.infoCard}><small>ORDER STATUS</small><b>{order.status}</b></div>
        <div className={orderDetailsStyles.infoCard}><small>PAYMENT</small><b>{order.paymentMethod||"COD"} · {order.paymentStatus||"Pending"}</b></div>
      </div>
      <div className={orderDetailsStyles.sectionHeading}><b>Items in this order</b><span>{itemCount} items</span></div>
      <div className={orderDetailsStyles.itemList}>{order.items.map((item,index)=><div className={orderDetailsStyles.itemRow} key={`${item.id||item.name}-${index}`}><div><b>{item.name}</b><small>₹{Number(item.price).toLocaleString("en-IN")} × {Number(item.quantity||1)}</small></div><strong>₹{(Number(item.price)*Number(item.quantity||1)).toLocaleString("en-IN")}</strong></div>)}</div>
      <div className={orderDetailsStyles.bill}>
        {order.subtotal!==undefined&&<p><span>Food subtotal</span><b>₹{Number(order.subtotal).toLocaleString("en-IN")}</b></p>}
        {order.taxAmount!==undefined&&<p><span>Tax</span><b>₹{Number(order.taxAmount).toLocaleString("en-IN")}</b></p>}
        {order.platformFee!==undefined&&<p><span>Platform fee</span><b>₹{Number(order.platformFee).toLocaleString("en-IN")}</b></p>}
        {order.deliveryFee!==undefined&&<p><span>Delivery</span><b>{Number(order.deliveryFee)===0?"FREE":`₹${Number(order.deliveryFee).toLocaleString("en-IN")}`}</b></p>}
        <div className={orderDetailsStyles.total}><span>COD total</span><strong>₹{Number(order.total||0).toLocaleString("en-IN")}</strong></div>
      </div>
    </section>
  </div>;
}
