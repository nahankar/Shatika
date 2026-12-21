# Shatika mobile (Flutter) - analysis and plan

Problem: the Shatika web app (React + Express + MongoDB) needs Android and iOS apps built in Flutter that use the same backend and database.

## 1. What the web app does

E-commerce for Indian handcrafted textiles (sarees, blouses, ethnic wear) plus a "Design It Yourself" canvas.

**Stack:** React 19 + Vite + MUI + Redux Toolkit (client/client); Express + TypeScript + Mongoose (server/); MongoDB Atlas; Cloudinary for images; Docker + nginx.

**Roles:** `user` and `admin` (a field on the User document). Admin has a separate login route.

**Auth:** JWT (30 days, no refresh) sent as `Authorization: Bearer`. Stored in localStorage on web. No cookies are used for auth, so the API is already mobile-friendly.

**Customer features:** home (admin-curated category/art tiles), product list with filters (category, material, art, price), product detail, favorites, cart, profile, DIY projects (saved designs + canvas designer), share product (Facebook/Twitter/WhatsApp/copy link).

**Admin features:** dashboard, CRUD for products (multi-image upload), arts, categories, materials, design elements, home sections, and a users list/edit/delete.

**Data models (Mongo):** User (name, email, bcrypt password, role, `cart[]` and `favorites[]` embedded), Product (name, description, price, category/material/art refs, tags, images[], stock, isActive, showInDIY), Category, Material, Art (name, description, imageUrl), HomeSection (type category|art, name, displayOrder, image, isActive), DesignElement, Project (a user's DIY design: designData JSON string, thumbnail, fabric image, selectedProductId). Unused: `Cart` and `Favorite` collections (cart/favorites live on User).

**API (all under /api, envelope `{success, data|message}`):**

| Area | Endpoints | Access |
|---|---|---|
| Auth | POST /auth/register, /auth/login, /auth/admin/login; GET /auth/me; POST /auth/logout | public / bearer |
| Products | GET /products, /products/:id; POST, PUT/PATCH, DELETE (multipart `images`) | read public, write admin |
| Categories, Materials, Arts | GET list (and :id for categories/materials) | public; write admin |
| Home sections | GET /home-sections; POST/PATCH/DELETE | read public, write admin |
| Favorites | GET /favorites, POST {productId}, DELETE /:productId | bearer |
| Cart | GET /cart, POST {productId, quantity, size?, color?}, PUT /:itemId {quantity}, DELETE /:itemId, DELETE / | bearer |
| Projects (DIY) | GET/POST/PATCH/DELETE /projects (multipart) | bearer, owner or admin |
| Users | GET/PUT/DELETE /users, /users/:id | admin |
| Design elements, thumbnails | GET /design-elements; POST /thumbnails/capture | public / bearer |

## 2. Web page to Flutter screen map

| Web page | Flutter screen | Phase |
|---|---|---|
| Home | `HomeScreen` | 1 (done) |
| Products + ProductFilters | `ProductListScreen` + filter bottom sheet + search | 1 (done) |
| ProductDetails + ShareMenu | `ProductDetailScreen` (native share sheet via share_plus) | 1 (done) |
| Login / Register | `LoginScreen`, `RegisterScreen` | 1 (done) |
| Cart | `CartScreen` (checkout button is a "coming soon" dialog, see gap 1) | 1 (done) |
| Favorites | `FavoritesScreen` | 1 (done) |
| Profile | `ProfileScreen` (read-only, see gap 3) | 1 (done) |
| DIY list | `DiyScreen` (read-only list of saved designs) | 1 (done) |
| DIY AddProject + DesignPage (3.2k-line canvas) | native designer | 3 |
| Admin: dashboard, products, arts, categories, materials, home sections, users, design elements | admin area | 2 (optional) |

## 3. Backend gaps for mobile

Verified by reading the code. Ordered by impact.

1. **No orders or checkout.** The web cart navigates to `/checkout`, which does not exist; there is no Order model or payment code, although the README lists "Order Management". The mobile cart works, but cannot complete a purchase. Needs a product decision (payments provider, COD, address model) before building.
2. **(Fixed in this monorepo; rotate the old values anyway.) Secrets were committed in the original `docker-compose.yml`**: MongoDB Atlas credentials, Cloudinary API secret, and a placeholder JWT secret. Rotate all of them now and move them to environment variables. Anyone with the zip can read or write your database. `authController` and `authMiddleware.ts` also fall back to `'your-secret-key'` if `JWT_SECRET` is unset, which would make tokens forgeable.
3. **Profile update is missing.** The web calls `PUT /users/profile`, but the server only has admin-only `PUT /users/:id`, so that call is broken on web too. Mobile profile is read-only until the server adds it. Same for `POST /auth/google` (web calls it, not implemented).
4. **`GET /products` returns everything, unpaged, including inactive products.** The apps filter `isActive` client-side. Fine at current size; add `?page&limit&category&...` before the catalog grows.
5. **Image URLs.** New product images are stored as absolute URLs built from `req.protocol`, which becomes `http://` behind nginx/TLS proxy, and `/uploads` is local disk (lost if the container is rebuilt, unlike Cloudinary). iOS and release Android block cleartext. The app upgrades remote `http://` to `https://` as a workaround; the real fix is `app.set('trust proxy', true)` or moving product images to Cloudinary like arts.
6. **Mass assignment:** `updateUser` spreads `req.body` into the update (admin-only, but can set role/password hash). Tighten before exposing admin in-app.
7. **Admin route oddities:** categories admin CRUD is mounted at `/api/categories/categories` (the web's `POST /categories` would 404), and there are duplicate unused route files (`cart.ts`, `favorites.ts`, `users.ts`, `categories.ts`). Must be sorted out before the admin phase.
8. **Share links.** Shares point at the web URL `/products/:id`. Opening that link inside the app needs a deployed domain plus `assetlinks.json` (Android) and an apple-app-site-association file (iOS). Not blocking.
9. **Push notifications:** nothing exists. Would need a device-token endpoint and FCM/APNs. Out of scope until orders exist.

**Not gaps (checked):** CORS only restricts browsers; native apps send no Origin, so no CORS change is needed (only for Flutter *web*). Token auth already works without cookies. No backend change was needed for the phase 1 app.

## 4. Key decisions (options and recommendation)

**State management**
- A: Riverpod (chosen). Pros: compile-safe, testable, no BuildContext needed for async state, fits the redux-slice mental model. Cons: some learning curve; 3.x API is newer.
- B: Bloc. Pros: strict structure, popular in large teams. Cons: roughly 2x boilerplate for this size of app.
- C: Provider/setState. Pros: trivial. Cons: gets messy with cart/favorites/auth interplay.
- Recommendation: A. It is already implemented and analyzed clean.

**Admin inside the customer app?**
- A: Customers only (chosen for phase 1). Pros: smallest app, no admin code in a public store build, admin APIs need cleanup first (gaps 6, 7). Cons: admins keep using the web dashboard.
- B: Admin screens gated by `role == admin` in the same app. Pros: one app. Cons: product image upload forms, CRUD x7, and the backend fixes above; admin code ships to every user.
- C: Separate admin app later. Pros: clean separation. Cons: second release pipeline.
- Recommendation: A now. If admins really need phone access, do B for just products + home sections (the things edited most) after fixing gaps 6 and 7.

**DIY designer:** the web version is a 3.2k-line draggable canvas using html2canvas. In Flutter it is a rewrite (CustomPainter/`Stack` + gesture transforms + `RepaintBoundary` for thumbnails), several weeks of work. Recommendation: ship phase 1 first, then decide whether DIY matters to mobile users.

## 5. What is in the project (phase 1)

`lib/core` (config, dio client with bearer interceptor and 401 handling, secure token storage, theme, router with auth redirects), `lib/features/{auth,catalog,cart,favorites,diy,shell}`, each with models, a repository, Riverpod controllers and screens. `test/models_test.dart` covers JSON parsing and filtering.

Verification done: `flutter analyze` reports no issues and `flutter test` passes (4 tests) on Flutter 3.50.3. **Not done:** I could not build an APK or IPA or run the UI against a real backend in this sandbox (no Android SDK/Xcode, no backend credentials), so screens are untested on a device.

## 6. Run it

```bash
cd shatika_mobile
flutter pub get
# Android emulator talking to a local backend on :5001
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5001
# Real deployment
flutter run --dart-define=API_BASE_URL=https://<your-api-host> --dart-define=WEB_BASE_URL=https://<your-web-host>
```
iOS builds need a Mac with Xcode (`flutter build ios`). Before store release: set a real applicationId/bundle id (currently `com.shatika.shatika_mobile`), app icons, and signing.

## 7. Next steps

1. Rotate the leaked credentials (gap 2). Today.
2. Decide on checkout/payments (gap 1); this is the biggest feature gap.
3. Add `PUT /users/profile` so profile editing can ship.
4. Run the app against your backend and report what breaks.
5. Then admin (phase 2) and/or the designer (phase 3).

## 8. Update: decisions and phase 2 work

Decisions from the owner: admin stays on the web; the mobile app is for non-admin customers only; checkout is Cash on Delivery only; the DIY designer is the key mobile feature.

- **DIY designer:** see [DESIGNER.md](DESIGNER.md).
- **COD checkout and orders:** built in the app (`lib/features/orders`) against a new backend endpoint set. Backend changes are already applied in `server/` of this monorepo (new `Order` model, `orderController`, `orderRoutes`, plus a 2-line change to `app.ts`). Gaps 1 above is now closed for COD.
- The profile still has no update endpoint (gap 3).
