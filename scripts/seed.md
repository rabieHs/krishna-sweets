# Seeding Firestore

Minimum data you need before the app shows content.

## 1. Categories (collection: `categories`)

Create 3 documents with custom IDs `sweets`, `snacks`, `festive`:

```json
// doc id: sweets
{
  "name_en": "Traditional Sweets",
  "name_fr": "Douceurs traditionnelles",
  "order": 0,
  "active": true
}

// doc id: snacks
{
  "name_en": "Savory Snacks",
  "name_fr": "Snacks salés",
  "order": 1,
  "active": true
}

// doc id: festive
{
  "name_en": "Festive Specials",
  "name_fr": "Spécialités de fête",
  "order": 2,
  "active": true
}
```

Using custom IDs here (instead of auto-generated) is intentional: the home
screen's category cards and the `/category/:id` deep links rely on them.

## 2. App config (doc: `config/app`)

```json
{
  "phone1": "+33751497221",
  "phone2": "+33698781541",
  "email": "info@krishnasweetsparis.com",
  "address": "Paris, France",
  "instagram": "https://instagram.com/krishnasweetsparis"
}
```

## 3. Promote yourself to admin

After signing up through the app, open the Firebase console → Firestore → your
`users/{uid}` document and set `role` to `"admin"`. That unlocks the `/admin`
dashboard.

## 4. Deploy security rules

```
firebase deploy --only firestore:rules,storage:rules
```
