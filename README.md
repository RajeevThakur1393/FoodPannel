# My Canteen Delivery

A food delivery platform with a Next.js customer and admin website and an Express + MongoDB REST API. The Flutter mobile client is maintained separately from this deployment repository.

## Features
- User signup and login with JWT
- Restaurant discovery and menu browsing
- Cart quantity controls and checkout
- Order history and live-style order status
- Search, offers, cuisine browsing, and responsive web/mobile UI

## Complete Feature Set

### Customer
- JWT signup/login and secure sessions
- Responsive restaurant discovery and search
- Dish search across restaurants
- Restaurant menus and cuisine browsing
- Cart quantity management
- Delivery address APIs
- Coupon validation and discounts
- UPI, card and COD checkout
- Payment initiation and verification workflow
- Order history, cancellation and reorder
- Order review and live tracking
- Favorites management
- Multi-restaurant cart checkout split into separate vendor orders
- Cash-on-delivery checkout with server-calculated tax and fees

### Admin
- Revenue, order, restaurant and customer analytics
- GMV, tax, platform charges, commission and vendor settlement reporting
- Order monitoring and status management
- Restaurant creation, update and deletion
- Per-restaurant partner access and open/closed controls
- Compressed menu photo uploads shown on restaurant menus in the customer website
- Customer directory and account status controls
- Coupon creation and deletion
- Platform settings

### Restaurant provider
- Live order queue
- Order acceptance and status updates
- Restaurant-scoped order access
- Menu retrieval and dish-level menu editing
- Online/closed availability
- Sales and preparation analytics
- Restaurant profile management

## Run backend
```powershell
cd backend
copy .env.example .env
npm install
npm run dev
```
API: http://localhost:3000

If MongoDB is not running, the backend uses the demo seed data and saves changes to `backend/.data/store.json` so restaurant and menu edits survive restarts.

Demo login: `demo@ziyka.com` / `123456`

## Run the website and business portal

Start the backend in one terminal:

```powershell
cd backend
npm run dev
```

Start the Node/Next.js website in a second terminal:

```powershell
cd web_app
npm run dev -- --webpack --port 3002
```

Customer storefront: http://localhost:3002  
Admin and restaurant partner portal: http://localhost:3002/admin

Admin demo: `admin@ziyka.com` / `admin123`  
Restaurant partner demo: `provider@ziyka.com` / `provider123`

The portal includes restaurant creation and editing, dish-level menu management, store availability, order status updates, customer account controls, promotions/coupons, and marketplace settings.

## Production deployment configuration

The customer website and partner/admin portal read their API base URL from `NEXT_PUBLIC_API_URL` at build time. For a same-origin API proxy, set it to `/api`; for a separate API host, set it to the full API URL, such as `https://api.example.com/api`. When unset, production uses `/api` and local development uses `http://localhost:3000/api`.

Configure the backend with the host-provided `PORT`, a persistent MongoDB `MONGO_URI`, and a unique, strong `JWT_SECRET`. Do not deploy with the development secret or rely on demo data for production.

### Hostinger Node.js app

Use the reduced deployment archive with Node.js `22.x`. Its root `package.json` provides `npm run build` and `npm start`; the archive excludes Flutter, `.env` files, and `node_modules`. Upload and extract it into `domains/justinchutki.com/public_html/mycanteen`, then configure it from Hostinger's Node.js application page. Set `MONGO_URI`, `JWT_SECRET`, `ADMIN_EMAIL`, and `ADMIN_PASSWORD` in the application environment; Hostinger supplies `PORT`. The website and API share one app, so the production API path is `/api`.

## Flutter mobile app

The Flutter customer and partner apps are kept in a separate `MyCanteenFlutter` project folder and are not included in this server/website repository. Open that folder as a separate VS Code project to develop or run the mobile apps.
