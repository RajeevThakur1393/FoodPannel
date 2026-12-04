"use client";

import { useCallback, useEffect, useMemo, useState } from "react";
import type { FormEvent } from "react";

type MenuItem = { id: string; name: string; price: number; description?: string; veg?: boolean; available?: boolean; image?: string; category?: string; subcategory?: string };
type Restaurant = { id?: string; _id?: string; name: string; cuisine: string[]; rating: number; deliveryTime: string; costForTwo: number; offer?: string; image?: string; isOpen?: boolean; menu?: MenuItem[]; categoryImages?: Record<string, string>; latitude?: number | null; longitude?: number | null; deliveryRadiusKm?: number | null };
type CartItem = MenuItem & { restaurantId: string; restaurantName: string; quantity: number };
type Charges = { taxPercent: number; platformFee: number; minOrder: number; deliveryFee: number; freeDeliveryAbove: number; acceptingOrders: boolean };
type CustomerAccount = { id:string; name:string; email:string; phone?:string };
type CustomerOrder = { id:string; restaurantName:string; items:{name:string;quantity:number;price:number}[]; total:number; status:string; paymentMethod?:string; createdAt:string };

const API = process.env.NEXT_PUBLIC_API_URL || (process.env.NODE_ENV === "production" ? "/api" : "http://localhost:3000/api");
const cuisineList = [
  { name: "Biryani", icon: String.fromCodePoint(0x1f35b) },
  { name: "Pizza", icon: String.fromCodePoint(0x1f355) },
  { name: "Burger", icon: String.fromCodePoint(0x1f354) },
  { name: "Healthy", icon: String.fromCodePoint(0x1f957) },
  { name: "Momos", icon: String.fromCodePoint(0x1f95f) },
  { name: "Dessert", icon: String.fromCodePoint(0x1f370) },
];

function SearchIcon() {
  return <svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="10.8" cy="10.8" r="6.8"/><path d="m16 16 4.3 4.3"/></svg>;
}

function distanceKm(latitude: number, longitude: number, destinationLatitude: number, destinationLongitude: number) {
  const radians = (degrees: number) => degrees * Math.PI / 180;
  const dLat = radians(destinationLatitude - latitude);
  const dLng = radians(destinationLongitude - longitude);
  const a = Math.sin(dLat / 2) ** 2 + Math.cos(radians(latitude)) * Math.cos(radians(destinationLatitude)) * Math.sin(dLng / 2) ** 2;
  return 6371.0088 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(Math.max(0, 1 - a)));
}

const menuPhotos = {
  biryani: "https://images.unsplash.com/photo-1563379926898-05f4575a45d8?auto=format&fit=crop&w=480&q=80",
  pizza: "https://images.unsplash.com/photo-1579751626657-72bc17010498?auto=format&fit=crop&w=480&q=80",
  salad: "https://images.unsplash.com/photo-1547592180-85f173990554?auto=format&fit=crop&w=480&q=80",
  burger: "https://images.unsplash.com/photo-1568901346375-23c9450c58cd?auto=format&fit=crop&w=480&q=80",
};

function menuPhotoFor(name: string, category = "", fallback = "") {
  const search = `${category} ${name}`.toLowerCase();
  if (/\b(biryani|pulao|rice)\b/.test(search)) return menuPhotos.biryani;
  if (/\b(pizza|pasta|noodle|maggi)\b/.test(search)) return menuPhotos.pizza;
  if (/\b(burger|sandwich|wrap|roll|nugget|fries|vada|snack|starter|pop)\b/.test(search)) return menuPhotos.burger;
  if (/\b(salad|bowl|healthy|paneer|vegetable|veggie)\b/.test(search)) return menuPhotos.salad;
  return fallback || menuPhotos.salad;
}

function getBrowserLocation(): Promise<{latitude:string;longitude:string}> {
  return new Promise((resolve, reject) => {
    if (!navigator.geolocation) {
      reject(new Error("Location is not available in this browser. Enter your coordinates below."));
      return;
    }
    navigator.geolocation.getCurrentPosition(
      position => resolve({latitude:String(position.coords.latitude),longitude:String(position.coords.longitude)}),
      error => reject(new Error(error.code === error.PERMISSION_DENIED ? "Location access was denied. Allow it in your browser or enter coordinates below." : "Could not find your location. Try again or enter coordinates below.")),
      {enableHighAccuracy:true, timeout:15000, maximumAge:0},
    );
  });
}

export default function Storefront() {
  const [restaurants, setRestaurants] = useState<Restaurant[]>([]);
  const [loading, setLoading] = useState(true);
  const [cart, setCart] = useState<Record<string, CartItem>>({});
  const [cartNotice, setCartNotice] = useState("");
  const [search, setSearch] = useState("");
  const [selected, setSelected] = useState<Restaurant | null>(null);
  const [selectedCategory, setSelectedCategory] = useState("All");
  const [checkout, setCheckout] = useState(false);
  const [charges, setCharges] = useState<Charges>({taxPercent:5,platformFee:5,minOrder:99,deliveryFee:29,freeDeliveryAbove:299,acceptingOrders:true});
  const [customer, setCustomer] = useState({name:"",phone:"",email:""});
  const [address, setAddress] = useState({line1:"",city:"Bengaluru",pincode:""});
  const [deliveryLocation, setDeliveryLocation] = useState({latitude:"", longitude:""});
  const [locationError, setLocationError] = useState("");
  const [locating, setLocating] = useState(true);
  const [couponCode, setCouponCode] = useState("");
  const [coupon, setCoupon] = useState<{code:string;discount:number;freeDelivery:boolean;title:string}|null>(null);
  const [checkoutError, setCheckoutError] = useState("");
  const [placingOrder, setPlacingOrder] = useState(false);
  const [orderSuccess, setOrderSuccess] = useState<string[]>([]);
  const [accountToken,setAccountToken]=useState("");
  const [accountUser,setAccountUser]=useState<CustomerAccount|null>(null);
  const [accountOpen,setAccountOpen]=useState(false);
  const [accountMode,setAccountMode]=useState<"login"|"signup"|"orders">("login");
  const [accountForm,setAccountForm]=useState({name:"",email:"",phone:"",password:""});
  const [accountError,setAccountError]=useState("");
  const [accountBusy,setAccountBusy]=useState(false);
  const [customerOrders,setCustomerOrders]=useState<CustomerOrder[]>([]);
  const [ordersLoading,setOrdersLoading]=useState(false);

  const requestCurrentLocation = useCallback(() => {
    setLocationError("");
    setLocating(true);
    void getBrowserLocation()
      .then(setDeliveryLocation)
      .catch(error => setLocationError(error instanceof Error ? error.message : "Could not find your location. Try again or enter coordinates below."))
      .finally(() => setLocating(false));
  }, []);
  const useCurrentLocation = requestCurrentLocation;

  useEffect(() => {
    let active = true;
    void getBrowserLocation()
      .then(location => { if (active) setDeliveryLocation(location); })
      .catch(error => { if (active) setLocationError(error instanceof Error ? error.message : "Could not find your location."); })
      .finally(() => { if (active) setLocating(false); });
    return () => { active = false; };
  }, []);

  useEffect(() => {
    Promise.all([fetch(`${API}/restaurants`).then(r=>r.json()),fetch(`${API}/checkout/config`).then(r=>r.json())]).then(([data,config])=>{setRestaurants(data);setCharges(config);}).catch(() => setRestaurants([])).finally(() => setLoading(false));
  }, []);

  useEffect(() => {
    if (!cartNotice) return;
    const timeout = window.setTimeout(() => setCartNotice(""), 2200);
    return () => window.clearTimeout(timeout);
  }, [cartNotice]);

  useEffect(()=>{const token=localStorage.getItem("mycanteen.customerToken"),rawUser=localStorage.getItem("mycanteen.customer");if(token&&rawUser){try{setAccountToken(token);setAccountUser(JSON.parse(rawUser));}catch{localStorage.removeItem("mycanteen.customerToken");localStorage.removeItem("mycanteen.customer");}}},[]);

  async function loadCustomerOrders(token=accountToken){
    if(!token)return;setOrdersLoading(true);setAccountError("");
    try{const response=await fetch(`${API}/orders`,{headers:{Authorization:`Bearer ${token}`}});const data=await response.json();if(!response.ok)throw new Error(data.message||"Could not load order history");setCustomerOrders(data);}
    catch(e){setAccountError(e instanceof Error?e.message:"Could not load order history");}
    finally{setOrdersLoading(false);}
  }

  async function submitCustomerAuth(event:FormEvent<HTMLFormElement>){
    event.preventDefault();setAccountBusy(true);setAccountError("");
    try{const signup=accountMode==="signup";const response=await fetch(`${API}/auth/${signup?"signup":"login"}`,{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify(signup?accountForm:{email:accountForm.email,password:accountForm.password})});const data=await response.json();if(!response.ok)throw new Error(data.message||"Could not sign in");localStorage.setItem("mycanteen.customerToken",data.token);localStorage.setItem("mycanteen.customer",JSON.stringify(data.user));setAccountToken(data.token);setAccountUser(data.user);setCustomer(current=>({...current,name:data.user.name||current.name,phone:data.user.phone||current.phone,email:data.user.email||current.email}));setAccountMode("orders");await loadCustomerOrders(data.token);}
    catch(e){setAccountError(e instanceof Error?e.message:"Could not sign in");}
    finally{setAccountBusy(false);}
  }

  function openCustomerAccount(){setAccountOpen(true);setAccountError("");if(accountToken&&accountUser){setAccountMode("orders");void loadCustomerOrders(accountToken);}else setAccountMode("login");}
  function logoutCustomer(){localStorage.removeItem("mycanteen.customerToken");localStorage.removeItem("mycanteen.customer");setAccountToken("");setAccountUser(null);setCustomerOrders([]);setAccountMode("login");setAccountError("");}

  const visible = useMemo(() => {
    const q = search.toLowerCase();
    return restaurants.filter(r => r.isOpen !== false && (r.name.toLowerCase().includes(q) || r.cuisine.join(" ").toLowerCase().includes(q)));
  }, [restaurants, search]);
  const subtotal = Object.values(cart).reduce((sum, item) => sum + item.price * item.quantity, 0);
  const count = Object.values(cart).reduce((sum, item) => sum + item.quantity, 0);
  const vendorCarts = Object.values(cart).reduce<Record<string,{restaurantId:string;items:{id:string;quantity:number}[];subtotal:number}>>((groups,item)=>{const group=groups[item.restaurantId]||{restaurantId:item.restaurantId,items:[],subtotal:0};group.items.push({id:item.id,quantity:item.quantity});group.subtotal+=item.price*item.quantity;groups[item.restaurantId]=group;return groups;},{});
  const vendorGroups=Object.values(vendorCarts);
  const minimumNotMet=vendorGroups.some(group=>group.subtotal<charges.minOrder);
  const rangedRestaurants = vendorGroups.flatMap(group => {
    const restaurant = restaurants.find(r => (r.id || r._id) === group.restaurantId);
    return restaurant && typeof restaurant.latitude === "number" && typeof restaurant.longitude === "number" && typeof restaurant.deliveryRadiusKm === "number" && restaurant.deliveryRadiusKm > 0 ? [restaurant] : [];
  });
  const latitude = Number(deliveryLocation.latitude);
  const longitude = Number(deliveryLocation.longitude);
  const hasDeliveryLocation = deliveryLocation.latitude.trim() !== "" && deliveryLocation.longitude.trim() !== "" && Number.isFinite(latitude) && Number.isFinite(longitude) && Math.abs(latitude) <= 90 && Math.abs(longitude) <= 180;
  const outsideRange = hasDeliveryLocation ? rangedRestaurants.filter(restaurant => distanceKm(restaurant.latitude!, restaurant.longitude!, latitude, longitude) > restaurant.deliveryRadiusKm!) : [];
  const locationRequired = rangedRestaurants.length > 0;
  const taxTotal=vendorGroups.reduce((sum,g)=>sum+Math.round(g.subtotal*charges.taxPercent/100),0);
  const deliveryTotal=vendorGroups.reduce((sum,g)=>sum+(coupon?.freeDelivery||g.subtotal>=charges.freeDeliveryAbove?0:charges.deliveryFee),0);
  const platformTotal=vendorGroups.length*charges.platformFee;
  const estimatedTotal=subtotal+taxTotal+deliveryTotal+platformTotal-(coupon?.discount||0);
  const selectedMenuGroups: [string, MenuItem[]][] = selected ? Object.entries((selected.menu||[]).filter(item=>item.available!==false).reduce<Record<string,MenuItem[]>>((groups,item)=>{const category=item.category?.trim()||"Menu";(groups[category] ||= []).push(item);return groups;},{})) : [];
  const visibleMenuGroups = selectedCategory === "All" ? selectedMenuGroups : selectedMenuGroups.filter(([category]) => category === selectedCategory);
  const menuItemCount = selectedMenuGroups.reduce((total, [, items]) => total + items.length, 0);

  async function validateCoupon(){
    setCheckoutError("");
    try{const response=await fetch(`${API}/coupon/validate`,{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify({code:couponCode,subtotal})});const data=await response.json();if(!response.ok)throw new Error(data.message||"Coupon could not be applied");setCoupon({...data,code:data.code});}
    catch(e){setCoupon(null);setCheckoutError(e instanceof Error?e.message:"Invalid coupon");}
  }

  async function placeOrder(){
    setCheckoutError("");setPlacingOrder(true);
    try{const response=await fetch(`${API}/checkout/orders`,{method:"POST",headers:{"Content-Type":"application/json",...(accountToken?{Authorization:`Bearer ${accountToken}`}:{})},body:JSON.stringify({customer,address:{...address,...(hasDeliveryLocation?{latitude,longitude}:{})},restaurants:vendorGroups.map(({restaurantId,items})=>({restaurantId,items})),paymentMethod:"COD",couponCode:coupon?.code})});const data=await response.json();if(!response.ok)throw new Error(data.message||"Could not place the order");setOrderSuccess(data.orders.map((order:{id:string})=>order.id));if(accountToken)void loadCustomerOrders(accountToken);setCart({});setCheckout(false);setCoupon(null);setCouponCode("");}
    catch(e){setCheckoutError(e instanceof Error?e.message:"Could not place the order");}
    finally{setPlacingOrder(false);}
  }

  function add(item: MenuItem, restaurant: Restaurant) {
    const key = `${restaurant.id || restaurant._id}-${item.id}`;
    setCart(current => current[key] ? { ...current, [key]: { ...current[key], quantity: current[key].quantity + 1 } } : {
      ...current, [key]: { ...item, restaurantId: restaurant.id || restaurant._id || "", restaurantName: restaurant.name, quantity: 1 }
    });
    setCartNotice(`${item.name} added to cart`);
  }

  function changeQuantity(key: string, amount: number) {
    setCart(current => {
      const item = current[key];
      if (!item) return current;
      if (item.quantity + amount <= 0) { const copy = { ...current }; delete copy[key]; return copy; }
      return { ...current, [key]: { ...item, quantity: item.quantity + amount } };
    });
  }

  return <main className="storefront">
    <header className="nav">
      <a className="brand" href="#top" aria-label="My Canteen home"><span className="brand-mark">M</span><span>my<span className="brand-light">canteen</span></span></a>
      <button className="location" type="button" onClick={requestCurrentLocation} disabled={locating} aria-label="Get current delivery location" title={locationError || "Refresh delivery location"}><span className="pin">⌖</span><span><small>DELIVERING TO</small><strong>{locating ? "Finding location…" : hasDeliveryLocation ? "Current location" : locationError ? "Location unavailable" : "Get delivery location"}</strong>{hasDeliveryLocation && <small>{latitude.toFixed(5)}, {longitude.toFixed(5)}</small>}</span><b>⌄</b></button>
      <label className="search"><SearchIcon/><input value={search} onChange={e => setSearch(e.target.value)} placeholder="Search restaurants or dishes" /></label>
      <button className="login" onClick={openCustomerAccount}>{accountUser?`Hi, ${accountUser.name.split(" ")[0]}`:"Login / Sign up"}</button>
    </header>
    {cartNotice && <div className="cart-add-toast" role="status" aria-live="polite"><span>✓</span>{cartNotice}</div>}

    <div className="page" id="top">
      <section className="content">
        <section className="hero">
          <div className="hero-copy"><span className="eyebrow hero-eyebrow"><i/> GOOD FOOD, GOOD MOOD</span><h1>Your next favourite<br/>meal is <em>just a tap away.</em></h1><p>Fresh picks from the best kitchens around you.</p><a className="hero-cta" href="#restaurants">Explore restaurants <span>→</span></a><div className="hero-note"><span>✦</span> Free delivery on orders over ₹299</div></div>
          <div className="hero-photo" role="img" aria-label="A delicious freshly prepared meal"><div className="hero-photo-tag"><strong>20% OFF</strong><small>your first 3 orders</small></div><span className="hero-spark">✳</span></div>
          <div className="hero-orb"/>
        </section>

        <section className="browse-section">
          <div className="section-title"><div><span className="eyebrow">MADE FOR YOUR CRAVINGS</span><h2>What are you in the mood for?</h2></div><div className="arrows"><button aria-label="Previous categories">‹</button><button aria-label="Next categories">›</button></div></div>
          <div className="cuisines">{cuisineList.map(({ icon, name }) => <button key={name} onClick={() => setSearch(name)}><span className="cuisine-icon">{icon}</span><b>{name}</b></button>)}</div>
        </section>

        <section id="restaurants" className="restaurant-section">
          <div className="section-title restaurant-title"><div><span className="eyebrow">HANDPICKED NEAR YOU</span><h2>Popular restaurants</h2><p className="section-subtitle">The local favourites everyone is talking about.</p></div><button className="filter">☷ <span>Filters</span></button></div>
          {loading ? <div className="loading"><span className="loader"/>Finding the best food near you…</div> : visible.length === 0 ? <div className="no-results">{restaurants.length ? "No restaurants match that search yet." : "Restaurants are taking a little longer to load. Please refresh in a moment."}</div> : <div className="restaurant-grid">{visible.map(r => {
            const id = r.id || r._id;
            return <button className="restaurant-card" key={id} onClick={() => { setSelected(r); setSelectedCategory("All"); }}>
              <div className="food-image" style={r.image ? { backgroundImage: `url(${r.image})` } : undefined}>{!r.image && <span>{String.fromCodePoint(0x1f37d)}</span>}{r.offer && <span className="offer">{r.offer}</span>}<span className="image-open">View menu <b>→</b></span></div>
              <div className="restaurant-info"><div className="restaurant-main"><h3>{r.name}</h3><p>{r.cuisine.join(" · ")}</p></div><div className="rating"><span>★</span> {r.rating}</div><div className="meta"><span className="time-icon">◷</span> {r.deliveryTime}<i/> ₹{r.costForTwo} for two</div></div>
            </button>;
          })}</div>}
        </section>
      </section>

      <aside className="cart">
        <div className="cart-head"><div><span className="eyebrow">YOUR ORDER</span><h2>Your cart</h2></div><span className="cart-count">{count}</span></div>
        {count === 0 ? <div className="empty"><div className="empty-art"><span>{String.fromCodePoint(0x1f6d2)}</span><i>✦</i></div><h3>Your next meal awaits</h3><p>Pick a restaurant and add something delicious.</p><a href="#restaurants">Browse restaurants <span>→</span></a></div> : <>
          <div className="cart-items">{Object.entries(cart).map(([key, item]) => <div className="cart-item" key={key}>
            <div className="qty"><button aria-label={`Remove one ${item.name}`} onClick={() => changeQuantity(key, -1)}>−</button><b>{item.quantity}</b><button aria-label={`Add one ${item.name}`} onClick={() => changeQuantity(key, 1)}>+</button></div>
            <div className="cart-item-name"><strong>{item.name}</strong><small>{item.restaurantName}</small></div><b className="item-total">₹{item.price * item.quantity}</b>
          </div>)}</div>
          <div className="bill"><p><span>Food subtotal</span><b>₹{subtotal}</b></p><p><span>Tax</span><b>₹{taxTotal}</b></p><p><span>Platform fees</span><b>₹{platformTotal}</b></p><p><span>Delivery</span><b>{deliveryTotal ? `₹${deliveryTotal}` : "FREE"}</b></p>{coupon&&<p className="discount-line"><span>Coupon · {coupon.code}</span><b>−₹{coupon.discount}</b></p>}<div><span>Total</span><strong>₹{estimatedTotal}</strong></div></div>
          <button className="checkout" onClick={() => setCheckout(true)}>Continue to checkout <span>→</span></button>
        </>}
        <div className="cart-assurance"><span>✓</span> Safe, secure &amp; contactless delivery</div>
      </aside>
    </div>

    <footer className="store-footer"><span>My Canteen · Good food, delivered.</span><a href="/admin">Restaurant / business login</a></footer>

    {accountOpen&&<div className="modal-backdrop" onMouseDown={e=>e.target===e.currentTarget&&setAccountOpen(false)}><section className="checkout-modal customer-account-modal"><button className="close" aria-label="Close account" onClick={()=>setAccountOpen(false)}>×</button>{accountUser?<><span className="eyebrow">MY ACCOUNT</span><h2>Hello, {accountUser.name}</h2><p className="account-email">{accountUser.email}</p><div className="account-actions"><button className="secondary-button" onClick={()=>{setAccountMode("orders");void loadCustomerOrders();}}>Order history</button><button className="secondary-button" onClick={logoutCustomer}>Sign out</button></div><h3 className="account-section-title">Your orders</h3>{ordersLoading?<p className="account-empty">Loading your orders…</p>:customerOrders.length===0?<p className="account-empty">No orders on this account yet. Orders placed while signed in will appear here.</p>:<div className="customer-order-list">{customerOrders.map(order=><article className="customer-order-card" key={order.id}><div className="customer-order-head"><b>{order.restaurantName}</b><span className="customer-order-status">{order.status}</span></div><small>#{order.id.slice(-7).toUpperCase()} · {new Date(order.createdAt).toLocaleString("en-IN",{dateStyle:"medium",timeStyle:"short"})}</small><p>{order.items.map(item=>`${item.quantity}× ${item.name}`).join(", ")}</p><div><span>{order.paymentMethod||"COD"}</span><b>₹{order.total}</b></div></article>)}</div>}{accountError&&<div className="checkout-error">{accountError}</div>}</>:<><span className="eyebrow">MY CANTEEN ACCOUNT</span><h2>{accountMode==="signup"?"Create your account":"Welcome back"}</h2><p className="account-email">Sign in to see your orders and track each restaurant ticket.</p><div className="account-mode-switch"><button type="button" className={accountMode==="login"?"active":""} onClick={()=>{setAccountMode("login");setAccountError("");}}>Login</button><button type="button" className={accountMode==="signup"?"active":""} onClick={()=>{setAccountMode("signup");setAccountError("");}}>Create account</button></div><form className="customer-auth-form" onSubmit={submitCustomerAuth}>{accountMode==="signup"&&<><label>Your name<input required autoComplete="name" value={accountForm.name} onChange={e=>setAccountForm({...accountForm,name:e.target.value})}/></label><label>Mobile number <small>(optional)</small><input type="tel" autoComplete="tel" value={accountForm.phone} onChange={e=>setAccountForm({...accountForm,phone:e.target.value})}/></label></>}<label>Email address<input required type="email" autoComplete="email" value={accountForm.email} onChange={e=>setAccountForm({...accountForm,email:e.target.value})}/></label><label>Password<input required type="password" minLength={6} autoComplete={accountMode==="signup"?"new-password":"current-password"} value={accountForm.password} onChange={e=>setAccountForm({...accountForm,password:e.target.value})}/></label>{accountError&&<div className="checkout-error">{accountError}</div>}<button className="place" disabled={accountBusy}>{accountBusy?"Please wait…":accountMode==="signup"?"Create account":"Login"}</button></form></>}</section></div>}
    {selected && <div className="modal-backdrop" onMouseDown={e => e.target === e.currentTarget && setSelected(null)}>
      <section className="menu-modal">
        <header><div><span className="eyebrow">FRESH FROM THE KITCHEN</span><h2>{selected.name}</h2><p><span className="rating-inline">★ {selected.rating}</span> · {selected.deliveryTime} · ₹{selected.costForTwo} for two</p></div><button aria-label="Close menu" onClick={() => setSelected(null)}>×</button></header>
        <nav className="menu-category-filter" aria-label="Menu categories">
          <button type="button" className={`menu-category-card ${selectedCategory === "All" ? "active" : ""}`} aria-pressed={selectedCategory === "All"} onClick={() => setSelectedCategory("All")}>
            <img src={selected.image || menuPhotoFor("All dishes")} alt="" loading="lazy"/>
            <span><b>All</b><small>{menuItemCount} items</small></span>
          </button>
          {selectedMenuGroups.map(([category, items]) => {
            const image = selected.categoryImages?.[category.trim()] || items.find(item => item.image)?.image || menuPhotoFor(category, category, selected.image);
            return <button key={category} type="button" className={`menu-category-card ${selectedCategory === category ? "active" : ""}`} aria-pressed={selectedCategory === category} onClick={() => setSelectedCategory(category)}>
              <img src={image} alt="" loading="lazy"/>
              <span><b>{category}</b><small>{items.length} items</small></span>
            </button>;
          })}
        </nav>
        <div className="menu-list">
          {visibleMenuGroups.map(([category,items])=>
            <section className="menu-category" key={category}>
              <h3 className="menu-category-heading">{category}<span>{items.length} items</span></h3>
              {items.map(item => {
                const cartKey = `${selected.id || selected._id}-${item.id}`;
                const quantity = cart[cartKey]?.quantity || 0;
                return <article key={item.id}>
                  <div className="dish-image"><img src={item.image || menuPhotoFor(item.name, item.category || category, selected.image)} alt={item.name} loading="lazy"/></div>
                  <div className="dish-copy"><span className={item.veg ? "veg" : "nonveg"}>●</span><h3>{item.name}</h3><small className="dish-subcategory">{item.subcategory||""}</small><b>₹{item.price}</b><p>{item.description}</p></div>
                  <button type="button" className={quantity ? "added" : ""} onClick={() => add(item, selected)} aria-label={quantity ? `${item.name}, ${quantity} in cart. Add another.` : `Add ${item.name} to cart`} aria-live="polite">{quantity ? `ADDED ${quantity}` : "ADD"} <span>{quantity ? "✓" : "+"}</span></button>
                </article>;
              })}
            </section>
          )}
          {visibleMenuGroups.length === 0 && <p className="no-menu-items">No dishes in this category yet.</p>}
        </div>
      </section>
    </div>}

    {checkout && <div className="modal-backdrop" onMouseDown={e => e.target === e.currentTarget && !placingOrder && setCheckout(false)}><section className="checkout-modal"><button className="close" aria-label="Close checkout" onClick={() => setCheckout(false)}>×</button><span className="eyebrow">CASH ON DELIVERY</span><h2>Confirm your order</h2><p className="checkout-intro">Your order will be split by restaurant so each kitchen gets its own ticket.</p><div className="checkout-vendors">{vendorGroups.map(group=><div key={group.restaurantId}><span>{cart[Object.keys(cart).find(key=>cart[key].restaurantId===group.restaurantId)!]?.restaurantName}</span><b>₹{group.subtotal}</b></div>)}</div>{minimumNotMet&&<p className="minimum-order-warning">Each restaurant order must be at least ₹{charges.minOrder}.</p>}<div className="checkout-fields"><label>Your name<input required value={customer.name} onChange={e=>setCustomer({...customer,name:e.target.value})} placeholder="Name for the order"/></label><label>Mobile number<input required type="tel" value={customer.phone} onChange={e=>setCustomer({...customer,phone:e.target.value})} placeholder="10 digit phone number"/></label><label className="address-field">Street address<input required value={address.line1} onChange={e=>setAddress({...address,line1:e.target.value})} placeholder="House number, street, area"/></label><label>City<input required value={address.city} onChange={e=>setAddress({...address,city:e.target.value})}/></label><label>PIN code<input value={address.pincode} onChange={e=>setAddress({...address,pincode:e.target.value})} placeholder="560001"/></label></div>{locationRequired&&<div className="delivery-location"><div className="delivery-location-heading"><div><b>Delivery location</b><p>Use your current location when you are at the delivery address, or enter the delivery coordinates below.</p></div><button type="button" className="secondary-button" onClick={useCurrentLocation} disabled={locating}>{locating?"Finding location...":"Use my location"}</button></div>{hasDeliveryLocation&&<p className="delivery-location-status" role="status">Location selected: {latitude.toFixed(5)}, {longitude.toFixed(5)}</p>}{locationError&&<p className="delivery-location-error" role="alert">{locationError}</p>}<details><summary>Enter coordinates manually</summary><div className="checkout-fields delivery-coordinate-fields"><label>Latitude<input type="number" min="-90" max="90" step="any" value={deliveryLocation.latitude} onChange={e=>{setDeliveryLocation({...deliveryLocation,latitude:e.target.value});setLocationError("")}} placeholder="e.g. 12.9716"/></label><label>Longitude<input type="number" min="-180" max="180" step="any" value={deliveryLocation.longitude} onChange={e=>{setDeliveryLocation({...deliveryLocation,longitude:e.target.value});setLocationError("")}} placeholder="e.g. 77.5946"/></label></div></details>{!hasDeliveryLocation&&(deliveryLocation.latitude||deliveryLocation.longitude)&&<p className="delivery-location-error">Enter a valid latitude and longitude.</p>}{outsideRange.length>0&&<p className="delivery-location-error" role="alert">Outside delivery range: {outsideRange.map(restaurant=>restaurant.name).join(", ")}. Update your location or remove these items.</p>}</div>}<div className="checkout-coupon"><label>Coupon code<input value={couponCode} onChange={e=>{setCouponCode(e.target.value.toUpperCase());setCoupon(null)}} placeholder="Try ZIYKAWELCOME"/></label><button type="button" className="secondary-button" onClick={()=>void validateCoupon()} disabled={!couponCode.trim()}>Apply</button></div>{coupon&&<p className="coupon-applied">✓ {coupon.title} applied · ₹{coupon.discount} off</p>}<div className="checkout-summary"><p><span>Food subtotal</span><b>₹{subtotal}</b></p><p><span>Tax / GST ({charges.taxPercent}%)</span><b>₹{taxTotal}</b></p><p><span>Platform charges</span><b>₹{platformTotal}</b></p><p><span>Delivery</span><b>{deliveryTotal?`₹${deliveryTotal}`:"FREE"}</b></p>{coupon&&<p className="discount-line"><span>Coupon discount</span><b>−₹{coupon.discount}</b></p>}<div><span>Pay by cash on delivery</span><strong>₹{estimatedTotal}</strong></div></div>{checkoutError&&<div className="checkout-error">{checkoutError}</div>}<div className="cod-note"><span>₹</span><div><b>Cash on delivery</b><small>Pay in cash when your order arrives.</small></div><i>SELECTED</i></div><button className="place" disabled={placingOrder||!charges.acceptingOrders||minimumNotMet||(locationRequired&&!hasDeliveryLocation)||outsideRange.length>0} onClick={()=>void placeOrder()}>{placingOrder?"Placing order…":!charges.acceptingOrders?"Ordering is paused":minimumNotMet?`Add more to meet ₹${charges.minOrder} minimum`:`Place COD order · ₹${estimatedTotal}`}</button></section></div>}
    {orderSuccess.length>0&&<div className="modal-backdrop"><section className="checkout-modal order-success"><span className="success-mark">✓</span><span className="eyebrow">ORDER CONFIRMED</span><h2>Thanks, {customer.name.split(" ")[0]}!</h2><p>Your cash-on-delivery order is on its way to the restaurant.</p><div className="success-order-list">{orderSuccess.map(id=><span key={id}>Order <b>#{id.slice(-7).toUpperCase()}</b></span>)}</div><button className="place" onClick={()=>setOrderSuccess([])}>Continue browsing</button></section></div>}
  </main>;
}
