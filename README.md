# Loop — Free Short-Video + LIVE App (Week 6 MVP)

Temporary working name: **Loop** (rename before any public launch).
Rule: **sirf free setup** — koi paid service nahi. Plan:
`~/workspace/your_files/tiktok-clone-mvp-plan/free-tiktok-clone-mvp-plan.md`

Backend: **Supabase (free plan)** — 30 Dec 2026 ko Firebase se pivot kiya
(owner ka Google account GCP-restricted hai, Firebase project nahi ban saka;
appeal bheji ja rahi hai). Videos abhi **Supabase Storage** bucket
`loop-videos` par hain (Cloudflare R2 card mangta hai, is liye R2 baad
mein — storage layer repository mein hai, shift asaan hoga). LIVE
LiveKit par (Week 5).

## Week 6 mein kya bana hai (30 December 2026)
- **Report:** feed ke more (⋮) menu se video report, user profile ke
  menu se user report — wajah chuno (spam / ghalat content /
  harassment / doosri) + optional tafseel; `reports` table mein
  insert (insert-only RLS, owner dashboard mein dekhta hai). Apni
  video/profile report nahi hoti
- **Block/unblock:** feed menu aur profile se block (confirm dialog
  ke saath). Blocked user ki videos feed/discover/trending se hide,
  profile par "block kiya hua hai" state + Unblock button, chat mein
  message band + notice. Settings mein blocked users ki list,
  wahan se unblock
- **Share count:** share par link copy ke saath count bhi badhta hai
  (`increment_share_count` RPC, best-effort — RPC fail ho to link
  phir bhi copy ho jata hai)
- **Settings screen** (profile ke gear icon se): edit profile,
  blocked users, app version, demo/asal mode indicator, logout
- **App icon:** gradient (violet→pink) "L" icon — Android mipmap,
  web favicon aur web icons sab replace
- **Demo mode:** report/block local chalte hain, blocked demo user
  feed se hide ho jata hai
- `schema.sql` mein Week 6 SQL hai: `blocks` table + RLS + grants,
  `increment_share_count` RPC aur counter-protect trigger update.
  **Ye SQL live project par chalana zaroori hai** warna block/share
  count asal backend par kaam nahi karega (app crash nahi hogi,
  Roman Urdu error aayega)
- Tests: `test/safety_test.dart` (report, block→feed hide,
  settings se unblock, profile report) — kul 8/8 pass

## Week 5 mein kya bana hai (30 December 2026)
- **LIVE streaming (LiveKit):** Home par LIVE button se live rooms ki
  list (host @username, title, viewer count), **Go LIVE** button
- **Host flow:** title likho, camera preview, LIVE shuru karo —
  camera + mic publish hota hai, live chat + hearts nazar aate hain,
  End button se live band. **Ek live max 30 minute** (25 par warning,
  30 par auto-end) kyun ke LiveKit free plan mein sirf
  **5,000 participant-minutes/month** milte hain
- **Viewer flow:** room tap karo, host ki video full-screen, live chat
  realtime (message bhejo), hearts button par floating hearts,
  viewer count join/exit par +1/-1 (best effort)
- **Token security:** LiveKit API secret app mein **kabhi nahi** aata.
  Token Supabase Edge Function `livekit-token`
  (`supabase/functions/livekit-token/index.ts`) banata hai: pehle
  Supabase session verify, phir room live hai ya nahi check, host
  token sirf room ke malik ko (canPublish), viewer ko sirf subscribe
- **Demo mode:** demo live rooms, demo viewer screen gradient + khud
  aane wale demo chat messages + hearts; Go LIVE par demo message
- `schema.sql` ke aakhir mein Week 5 SQL hai: `live_chat_messages`
  realtime publication (idempotent) + replica identity full +
  `adjust_viewer_count` RPC. **Ye SQL live project par chalana
  zaroori hai warna live chat realtime nahi chalegi**
- Android/iOS camera + mic permissions add hain
  (AndroidManifest + Info.plist)

## Week 4 mein kya bana hai (30 December 2026)
- **DM messages (chat):** Inbox mein Messages / Notifications tabs.
  Messages list mein har chat: doosray user ka avatar/@username, last
  message, time, unread badge; pull-to-refresh
- **Chat screen** (`/chat/:chatId`): bubbles (apna right gradient,
  doosra left), time, apne aakhri message par "Seen" tick, input
  (max 2000), Supabase Realtime se naya message bina refresh aata hai,
  chat khulte hi doosray ke messages seen ho jate hain. Aakhri 100
  messages load hote hain
- **Chat shuru karna:** doosray user ki profile par Message button —
  maujooda 1-1 chat dhoond kar wahi khulti hai, na ho to nayi banti hai
  (duplicate chat nahi banti, client-side check)
- Message bhejne par `chats.last_message` update hota hai; Inbox tab
  badge = unread notifications + unread messages
- **Demo mode:** 2 demo chats, message bhejne par 1.5s baad canned
  Roman Urdu auto reply + Seen tick, sab local
- `schema.sql` ke aakhir mein realtime publication SQL hai
  (`messages` + `notifications`, idempotent) + replica identity full
  taake seen update ka poora row mile. **Ye SQL live project par
  chalana zaroori hai warna realtime nahi chalega**

## Week 3 mein kya bana hai (30 December 2026)
- **Follow/unfollow:** feed mein avatar ke neeche (+) button aur doosray
  user ki profile par Follow/Following button (`follows` table,
  optimistic + rollback). Follow par notification banti hai
- **Doosray user ki profile** (`/user/:userId`): avatar, @username, bio,
  Following/Followers/Likes counts, Follow button, videos grid.
  Feed mein @username/avatar tap se khulti hai
- **Discover tab:** search bar — users (username/display name, ilike) aur
  videos (caption) search, Users/Videos sections. Search khaali ho to
  trending videos grid (likes zyada pehle)
- **Comments:** feed comment button se bottom sheet — list, comment post
  (max 1000), apna comment delete, count live update. Comment/like/follow
  par owner ko notification (khud ko nahi; notification fail ho to asal
  action rollback nahi hota)
- **Inbox tab:** notifications list (kis ne follow/like/comment kiya,
  time, unread dot), tap par mark read + user profile. Tab par unread
  count badge. (DM Week 4 mein asal ban gaya, upar dekho)
- **Share:** video ka public URL clipboard par copy + "Link copy ho gaya"
  (share_plus nahi lagaya; shares_count abhi increment nahi hota)
- **Demo mode:** demo users/videos ke saath follow, search, comments,
  notifications local state mein chalte hain
- PostgREST embed hints har jagah durust hain
  (`profiles!videos_owner_id_fkey`, `profiles!comments_user_id_fkey`,
  `profiles!notifications_from_user_id_fkey`)

## Week 2 mein kya bana hai (30 December 2026)
- **Create tab:** gallery se video pick, preview (tap pause/play),
  caption, upload progress % ke saath. Video Supabase Storage
  `loop-videos/{user_id}/{timestamp}.mp4` par jati hai, phir `videos`
  table mein row banti hai (public URL + caption + duration)
- **Limits (quota protection):** max 60 second, max 50MB, roz max 5
  uploads — Roman Urdu error messages ke saath. Bucket par bhi 50MB +
  sirf mp4/mov/webm limit hai
- **For You feed:** vertical full-screen PageView, autoplay + loop,
  tap pause/play, neeche @username + caption, side par like (asal
  kaam karta hai — `likes` table), comment/share Week 3 mein asal ban
  gaye. Ranking simple hai: likes zyada pehle, phir
  nayi videos; 10-10 ki pagination. Sirf current + next video ke
  controllers zinda rehte hain; doosray tab par jate hi pause
- **Profile grid:** apni videos ka grid, tap par video chalti hai.
  Thumbnail abhi placeholder hai (gradient + play icon + caption;
  `thumbnail_url` ho to wo dikhta hai) — asal thumbnail generation
  baad mein
- **Demo mode:** keys na hon to feed mein demo cards, like local kaam
  karta hai, upload par demo message aata hai
- `supabase/schema.sql` mein storage bucket + policies bhi add hain
  (public read; upload/update/delete sirf apne `{user_id}/` folder mein)
- Packages: `video_player`, `image_picker`, `http` (upload progress
  ke liye streamed request)

## Week 1 mein kya bana hai
- Flutter + Riverpod + go_router, feature-first structure
  (`lib/features/auth, profile, home, discover, create, inbox, live`,
  `lib/core`)
- 5-tab shell: Home | Discover | (+) Create | Inbox | Profile (dark theme,
  apne colors — TikTok ka naam/logo kahin nahi)
- Login / Sign up (email/password; Google button disabled — "jald aa raha
  hai", kyun ke Google OAuth client abhi nahi ban sakta), username setup
  screen (availability check ke saath)
- Profile screen (avatar, username, bio, Following/Followers/Likes counts,
  video grid placeholder) + Edit profile
- Home / Discover / Create / Inbox / Live placeholder screens (Week 2–5 labels)
- Supabase Auth + `profiles` table integration code tayyar hai; keys na hon
  to **DEMO MODE** chalta hai (neeche dekho)
- `supabase/schema.sql` — saari tables + Row Level Security policies tayyar

## DEMO MODE (keys ke baghair)
Supabase keys na di jayein to app local demo state par chalti hai:
- Screen par peeli patti "DEMO MODE" dikhegi
- Koi bhi email + 6+ character password se login ho jayega
- Sign up karne par username setup screen aayegi
- Data app band karne par khatam ho jayega — ye sirf UI test ke liye hai

## App chalana (demo mode)
```
flutter pub get
flutter run            # ya: flutter run -d chrome
```

---

## Supabase setup (free) — asal backend jorne ke liye

### Step 1 — Supabase project banao
1. https://supabase.com par free account banao / login karo
2. **New project** → naam do (misal `loop-app`), database password set karo
   (kahin note kar lo), region qareebi chuno (misal Singapore) → **Create**
   - Free plan rakho — **koi card / paid plan nahi**
   - Note: free project ~1 hafta istemal na ho to pause ho jata hai;
     dashboard se ek click par resume ho jata hai

### Step 2 — Database schema chalao
1. Project dashboard mein left menu: **SQL Editor → New query**
2. Is project ki `supabase/schema.sql` file ka saara text paste karo
3. **Run** dabao — profiles/videos/comments/likes/follows/chats/messages/
   notifications/live_rooms/live_chat_messages/reports tables aur un ki
   security policies (RLS) ban jayengi
4. Check: **Table Editor** mein `profiles` table dikhni chahiye

### Step 3 — Email confirmation setting (MVP ke liye)
Dashboard: **Authentication → Sign In / Providers → Email**
- Agar **"Confirm email" ON** rakho ge to har naye user ko inbox mein
  confirmation link par click karna parega, phir login hoga (app ye message
  dikha deti hai). Asli users ke liye yehi sahi hai.
- Sirf apni testing asaan karne ke liye isay OFF kar sakte ho — phir
  sign up karte hi login ho jayega. Public launch se pehle ON kar lena.

### Step 4 — Keys lo aur app chalao
1. Dashboard: **Project Settings → API**
2. Do cheezein copy karo: **Project URL** aur **anon public** key
   - `service_role` key **kabhi app mein mat dalna** — wo sab kuch bypass
     karti hai. Anon key app mein safe hai kyun ke RLS policies data ki
     hifazat karti hain.
3. App is command se chalao (keys code mein hard-code nahi hotin):
   ```
   flutter run \
     --dart-define=SUPABASE_URL=https://YOUR-PROJECT.supabase.co \
     --dart-define=SUPABASE_ANON_KEY=YOUR-ANON-PUBLIC-KEY
   ```
4. Ab login/signup asal Supabase par hoga, demo patti gayab, session app
   band karke kholne par bhi yaad rahega. Pehle sign up par username
   setup screen aayegi aur `profiles` table mein tumhari row ban jayegi.

---

## Baaki free setup (plan ke hisaab se)

### Cloudflare R2 + Workers (free) — baad mein, jab card wala masla hal ho
Week 2 mein videos Supabase Storage par hain kyun ke R2 signup card
mangta hai. R2 mil jaye to sirf `SupabaseVideoRepository` ki upload
implementation badlegi. Chhota server Worker hoga.
1. https://dash.cloudflare.com — account pehle se hai
2. **R2 Object Storage** → bucket banao: `loop-videos`
   (free: 10 GB storage, bandwidth free)
3. **Workers & Pages** → ek Worker banao: `loop-api`
   (free: 100,000 requests roz) — Week 2 mein is ka code likhenge
   (upload permission + live token + notifications)
4. R2 bucket ki public access / custom domain Week 2 mein set karenge

> Note: R2 free limit se upar gaya to bill ban sakta hai, is liye app mein
> limits lagi hongi (video max 60 sec / 720p / roz 5 uploads).

### LiveKit (free) — Week 5 LIVE ke liye
1. https://livekit.io → **Get started** → free **Build** plan
   (5,000 WebRTC minutes/month, card nahi chahiye)
2. Project banao. Wahan se teen cheezein milengi: **Project URL**
   (`wss://...livekit.cloud`), **API Key**, **API Secret**
3. API Key + Secret Supabase Edge Function ke secrets mein set karo
   (**app/code mein kabhi nahi**). Supabase CLI se:
   ```
   supabase link --project-ref YOUR-PROJECT-REF
   supabase functions deploy livekit-token
   supabase secrets set LIVEKIT_API_KEY=... LIVEKIT_API_SECRET=...
   ```
   CLI na ho to Supabase dashboard → Edge Functions → naya function
   `livekit-token` bana kar `supabase/functions/livekit-token/index.ts`
   ka code paste kar do, phir Edge Functions → Secrets mein dono
   secrets add kar do.
4. `schema.sql` ka Week 5 hissa (live chat realtime +
   `adjust_viewer_count` RPC) SQL Editor mein chala do.
5. App chalate waqt LiveKit URL bhi do (ye public URL hai, secret nahi):
   ```
   flutter run \
     --dart-define=SUPABASE_URL=https://YOUR-PROJECT.supabase.co \
     --dart-define=SUPABASE_ANON_KEY=YOUR-ANON-PUBLIC-KEY \
     --dart-define=LIVEKIT_URL=wss://YOUR-PROJECT.livekit.cloud
   ```

### GitHub (free, optional)
Code backup ke liye private repo bana sakte ho. Secrets repo mein mat
dalna (`.gitignore` check kar lena).

### Firebase (sirf agar Google appeal manzoor ho jaye)
Owner ka Google account GCP-restricted hai, is liye Firebase abhi nahi ban
sakta aur backend Supabase par hai. Agar appeal manzoor ho jaye aur wapas
Firebase par jana ho to: data layer abstraction (`AuthRepository`) ki wajah
se sirf ek nayi repository implementation likhni paregi, screens nahi
badlengi. Purana data model `firestore.rules` mein reference ke tor par
rakha hai.

---

## Structure
```
lib/
  main.dart                    (Supabase init jab keys hon, warna demo)
  core/
    config/app_config.dart     (--dart-define keys + demo mode switch)
    theme/app_theme.dart
    router/app_router.dart     (auth redirect + 5-tab shell routes)
    widgets/                   (app shell, demo banner, placeholder)
  features/
    auth/      data (demo + Supabase repositories), domain, presentation
    profile/   presentation (profile, edit profile)
    video/     data (demo + Supabase repositories), domain, presentation
    home/      For You feed (Week 2)
    create/    gallery upload + preview + progress (Week 2)
    social/    follow/search/comments/notifications (Week 3), report/block (Week 6)
    discover/  search + trending (Week 3)
    inbox/     notifications (Week 3), DM placeholder (Week 4)
    live/      LIVE list/host/viewer/chat/hearts (Week 5)
supabase/schema.sql            (tables + RLS — SQL Editor mein chalana hai)
supabase/functions/livekit-token/  (Edge Function: LiveKit token)
firestore.rules                (purana Firebase model, sirf reference)
test/widget_test.dart          (5-tab shell + login redirect test)
test/safety_test.dart          (report/block/settings tests, Week 6)
```

## Agle haftay (plan ke hisaab se)
- Week 2: ✅ video upload (Supabase Storage) + For You feed + like
- Week 3: ✅ follow, search/discover, comments, notifications, share
- Week 4: ✅ inbox DM chat
- Week 5: ✅ LIVE (LiveKit)
- Week 6: ✅ report/block, share count, settings, app icon
- APK: ✅ release APK (v1.0.0, debug key se signed — test ke liye; Play Store ke liye asal keystore baad mein) ban gaya hai, asal Supabase/LiveKit keys ke saath
- Baaki (MVP ke baad): admin page, asal naam/logo, camera recording, thumbnails
