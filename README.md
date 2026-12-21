# Shatika

Handcrafted textiles e-commerce with a "Design it yourself" canvas. One backend and database serve the web app and the Flutter mobile app.

```
web/      React 19 + Vite + MUI + Redux Toolkit (customers and admin dashboard)
server/   Node + Express + TypeScript + Mongoose (REST API under /api), MongoDB, Cloudinary
mobile/   Flutter app for Android and iOS (customers only; admin stays on the web)
deploy/   nginx config used by docker-compose
```

## Prerequisites
Node 18+ (20 recommended), MongoDB (local or Atlas), a Cloudinary account, Flutter 3.x for `mobile/`.

## Run the server
```bash
cd server
cp .env.example .env        # fill MONGODB_URI, JWT_SECRET (required), CLOUDINARY_*
npm install --legacy-peer-deps
npm run dev                 # http://localhost:5001
ADMIN_EMAIL=you@example.com ADMIN_PASSWORD='choose-one' npm run create-admin   # first admin
```
`npm ci` fails on a pre-existing peer-dependency conflict; use `npm install --legacy-peer-deps`. The server exits at startup if `JWT_SECRET` is missing.

## Run the web app
```bash
cd web
npm install
npm run dev                 # http://localhost:5173, /api is proxied to localhost:5001
npm run build
```
API base URL: in dev the Vite proxy handles it. For a build served from another host, set `VITE_API_URL` (see `web/.env.example`). Note the web code has some hard-coded fallbacks (`web/src/config.ts`, `config/api.ts`, `services/api.ts`) that still assume same-origin or localhost.

## Run the mobile app
```bash
cd mobile
flutter pub get
# Android emulator -> backend on your machine
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5001
# iOS simulator
flutter run --dart-define=API_BASE_URL=http://localhost:5001
# or keep the values in a file
cp dart_defines.example.json dart_defines.json && flutter run --dart-define-from-file=dart_defines.json
```
`API_BASE_URL` is the server origin without `/api`. `WEB_BASE_URL` is the public website origin used for product share links. Release builds need HTTPS (Android and iOS block cleartext). Before a store release set a real application id / bundle id, icons and signing. iOS builds need a Mac with Xcode. See `mobile/docs/` for the analysis, designer design and backend notes.

## Deploy with Docker
```bash
cp .env.example .env        # fill in real values; .env is git-ignored
docker compose up -d
```
`docker-compose.yml` contains no secrets; all of them come from `.env`. nginx config is `deploy/nginx.conf` (mounted by compose) and `web/nginx.conf` (baked into the web image).

## API additions for mobile
`/api/orders` (Cash on Delivery orders: place, list, cancel; admin list and status update). The project `PATCH` accepts the fabric as `selectedProductId` or `productId`. The DIY `designData` JSON gained an optional `canvas: {width, height}` key that old data does not need.

## CI
`.github/workflows/ci.yml` checks server (tsc), web (build) and mobile (analyze and test). `docker-publish.yml` builds and pushes the backend (`./server`) and frontend (`./web`) images to GHCR on pushes to `main`.

## Security notes
- Rotate any credential that was ever committed to the old repository's history (MongoDB user, Cloudinary secret, JWT secret) even though this tree no longer contains them.
- `mongodb_backup/` was left out of this tree on purpose: it holds real user emails and password hashes. Keep dumps outside git.
- Change the password of the existing `admin@shatika.com` account if it was ever the default one.
