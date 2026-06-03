# Krishna Sweets & Snacks — Mobile App

Bilingual (EN/FR) Flutter app for the Paris-based Indian sweets shop
[krishnasweetsparis.com](https://krishnasweetsparis.com). Built on Firebase.

## Stack

- Flutter (Android + iOS)
- Firebase — Auth, Firestore, Storage, Cloud Messaging
- State: Riverpod · Routing: go_router · Localization: ARB files

## Features

- Browse catalogue by category with sort / filter
- Product detail with image gallery, stock, ratings, reviews
- Search with live results (debounced)
- Cart (local persistence) → Checkout → Order with payment hand-off stub
- My orders · Addresses · Wishlist
- EN / FR toggle persisted in preferences
- Push notifications (FCM token stored per user)
- Admin panel (role-gated): Products CRUD, Categories CRUD, Orders list + status updates, image upload

## Setup

### 1. Flutter deps

```
flutter pub get
```

### 2. Firebase

```
dart pub global activate flutterfire_cli
flutterfire configure --project=<your-firebase-project-id>
```

This regenerates `lib/firebase_options.dart` with the real API keys.

Enable in the Firebase console:
- Authentication — Email/Password + Google
- Firestore Database
- Storage
- Cloud Messaging (for push)

### 3. Security rules

```
firebase deploy --only firestore:rules,storage:rules
```

(See [`firestore.rules`](firestore.rules) and [`storage.rules`](storage.rules).)

### 4. Seed data

Follow [`scripts/seed.md`](scripts/seed.md) to create the 3 base categories
(`sweets` / `snacks` / `festive`) and the `config/app` document, then promote
your own user to `role: "admin"` from the Firebase console to unlock the
admin panel.

## Run

```
flutter run
```

## Build

```
# Android (Play Console upload)
flutter build appbundle --release

# iOS (Xcode archive → App Store Connect)
flutter build ipa --release
```

## Payment hand-off

Checkout writes a full `orders/{id}` document with `payment_status: "pending"`.
The payment developer only needs to:

1. Integrate Stripe (or another gateway).
2. Charge `order.total` using the customer's card.
3. On success, update `payment_status: "paid"` via a Cloud Function or
   admin-privileged client. No UI changes required.

## Project layout

```
lib/
  main.dart
  firebase_options.dart
  l10n/                         ARB strings (en, fr)
  src/
    core/
      localization/             locale controller (persisted)
      router/                   go_router config
      theme/                    colors + ThemeData
    features/
      account/                  profile, addresses, wishlist
      admin/                    admin dashboard, products, categories, orders
      auth/                     splash, login, register
      cart/                     cart, checkout, orders, offers
      contact/                  contact info screen
      home/                     home feed
      product/                  list, detail, reviews, search
      shop/                     category grid
    shared/
      models/                   AppUser, Product, Category, Order, Address, Review
      services/                 auth, catalog, cart, order, address,
                                review, wishlist, storage, notifications
      widgets/                  MainScaffold, ProductCard
```
