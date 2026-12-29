import type { AppConfig } from '../config/env.js';
import { hashPassword, newId, nowIso } from '../utils/crypto.js';
import type { DatabaseClient } from './database.js';

interface SeedGenre {
  id: string;
  slug: string;
  nameEn: string;
  nameTe: string;
  nameHi: string;
  iconName: string;
  colorHex: string;
  sortOrder: number;
}

interface SeedSeries {
  id: string;
  slug: string;
  title: string;
  titleTe: string;
  titleHi: string;
  description: string;
  genreId: string;
  language: 'en' | 'te' | 'hi';
  totalEpisodes: number;
  freeEpisodeCount: number;
  seriesPricePaise: number;
  isFeatured: number;
  isPopular: number;
  isRecentlyAdded: number;
  isTrending: number;
  isRecommended: number;
  isPremiumOnly: number;
  releaseDate: string;
  rating: number;
  viewCount: number;
  creatorId: string;
  creatorHandle: string;
  likesCount: number;
  castInfo: Array<{ name: string; role: string; characterName: string }>;
}

const SEED_GENRES: SeedGenre[] = [
  { id: 'genre_romance', slug: 'romance', nameEn: 'Romance', nameTe: 'రొమాన్స్', nameHi: 'रोमांस', iconName: 'favorite', colorHex: '#EC4899', sortOrder: 1 },
  { id: 'genre_mafia', slug: 'mafia', nameEn: 'Mafia', nameTe: 'మాఫియా', nameHi: 'माफिया', iconName: 'shield', colorHex: '#DC2626', sortOrder: 2 },
  { id: 'genre_thriller', slug: 'thriller', nameEn: 'Thriller', nameTe: 'థ్రిల్లర్', nameHi: 'थ्रिलर', iconName: 'bolt', colorHex: '#F97316', sortOrder: 3 },
  { id: 'genre_fantasy', slug: 'fantasy', nameEn: 'Fantasy', nameTe: 'ఫాంటసీ', nameHi: 'फैंटेसी', iconName: 'auto_awesome', colorHex: '#A855F7', sortOrder: 4 },
  { id: 'genre_horror', slug: 'horror', nameEn: 'Horror', nameTe: 'హారర్', nameHi: 'हॉरर', iconName: 'nights_stay', colorHex: '#EF4444', sortOrder: 5 },
  { id: 'genre_comedy', slug: 'comedy', nameEn: 'Comedy', nameTe: 'కామెడీ', nameHi: 'कॉमेडी', iconName: 'theater_comedy', colorHex: '#10B981', sortOrder: 6 },
  { id: 'genre_family', slug: 'family', nameEn: 'Family', nameTe: 'కుటుంబం', nameHi: 'परिवार', iconName: 'family_restroom', colorHex: '#F59E0B', sortOrder: 7 },
  { id: 'genre_mystery', slug: 'mystery', nameEn: 'Mystery', nameTe: 'మిస్టరీ', nameHi: 'मिस्ट्री', iconName: 'search', colorHex: '#6366F1', sortOrder: 8 },
  { id: 'genre_action', slug: 'action', nameEn: 'Action', nameTe: 'యాక్షన్', nameHi: 'एक्शन', iconName: 'local_fire_department', colorHex: '#FB7185', sortOrder: 9 },
  { id: 'genre_drama', slug: 'drama', nameEn: 'Drama', nameTe: 'డ్రామా', nameHi: 'ड्रामा', iconName: 'movie', colorHex: '#F5C451', sortOrder: 10 },
];

const SEED_SERIES: SeedSeries[] = [
  {
    id: 'series_hyderabad_heir',
    slug: 'heir-of-banjara-hills',
    title: 'Heir of Banjara Hills',
    titleTe: 'బంజారా హిల్స్ వారసుడు',
    titleHi: 'बंजारा हिल्स का वारिस',
    description:
      'Disowned on her wedding morning, an ambitious textile designer returns three years later with a secret conglomerate stake—and a score to settle in Hyderabad.',
    genreId: 'genre_romance',
    language: 'te',
    totalEpisodes: 36,
    freeEpisodeCount: 6,
    seriesPricePaise: 200,
    isFeatured: 1,
    isPopular: 1,
    isRecentlyAdded: 1,
    isTrending: 1,
    isRecommended: 1,
    isPremiumOnly: 0,
    releaseDate: '2026-12-10',
    rating: 4.9,
    viewCount: 4200000,
    creatorId: 'studio_deccan',
    creatorHandle: '@DeccanOriginals',
    likesCount: 92400,
    castInfo: [
      { name: 'Kavya Reddy', role: 'Lead', characterName: 'Ananya Rao' },
      { name: 'Arjun Verma', role: 'Lead', characterName: 'Vikramaditya' },
      { name: 'Meenakshi Iyer', role: 'Supporting', characterName: 'Vasundhara' },
    ],
  },
  {
    id: 'series_monsoon_contract',
    slug: 'monsoon-vows',
    title: 'Monsoon Vows',
    titleTe: 'వర్షాకాలపు ప్రమాణం',
    titleHi: 'मानसून का वादा',
    description:
      'A ruthless Mumbai shipping magnate and an independent documentary filmmaker enter a six-month marriage contract—until leaked dockyard tapes rewrite the deal.',
    genreId: 'genre_mafia',
    language: 'te',
    totalEpisodes: 34,
    freeEpisodeCount: 6,
    seriesPricePaise: 200,
    isFeatured: 1,
    isPopular: 1,
    isRecentlyAdded: 0,
    isTrending: 1,
    isRecommended: 1,
    isPremiumOnly: 0,
    releaseDate: '2026-12-12',
    rating: 4.8,
    viewCount: 3800000,
    creatorId: 'studio_deccan',
    creatorHandle: '@DeccanOriginals',
    likesCount: 81200,
    castInfo: [
      { name: 'Rohan Malhotra', role: 'Lead', characterName: 'Kabir Sen' },
      { name: 'Sahiti Devi', role: 'Lead', characterName: 'Niharika' },
    ],
  },
  {
    id: 'series_midnight_platform',
    slug: 'platform-thirteen-express',
    title: 'Platform 13: Midnight Express',
    titleTe: 'ప్లాట్‌ఫాం 13 మిడ్‌నైట్',
    titleHi: 'प्लेटफ़ॉर्म 13 की रात',
    description:
      'Every passenger aboard the last Secunderabad-to-Bengaluru sleeper coach receives an identical encrypted voice note warning them not to step off at the next junction.',
    genreId: 'genre_thriller',
    language: 'hi',
    totalEpisodes: 32,
    freeEpisodeCount: 6,
    seriesPricePaise: 200,
    isFeatured: 0,
    isPopular: 1,
    isRecentlyAdded: 1,
    isTrending: 1,
    isRecommended: 0,
    isPremiumOnly: 0,
    releaseDate: '2026-12-15',
    rating: 4.7,
    viewCount: 2700000,
    creatorId: 'studio_indus',
    creatorHandle: '@IndusNoir',
    likesCount: 54900,
    castInfo: [
      { name: 'Devika Nair', role: 'Lead', characterName: 'Inspector Rhea' },
      { name: 'Siddharth Menon', role: 'Lead', characterName: 'Pranav' },
    ],
  },
  {
    id: 'series_nalanda_crown',
    slug: 'the-nalanda-astrolabe',
    title: 'The Nalanda Astrolabe',
    titleTe: 'నలంద నక్షత్ర చక్రం',
    titleHi: 'नालंदा का नक्षत्र चक्र',
    description:
      'An archivist restores a bronze celestial astrolabe in an old university vault—unlocking midnight portals that rewrite ancestral oaths across generations.',
    genreId: 'genre_fantasy',
    language: 'hi',
    totalEpisodes: 38,
    freeEpisodeCount: 6,
    seriesPricePaise: 200,
    isFeatured: 0,
    isPopular: 1,
    isRecentlyAdded: 1,
    isTrending: 0,
    isRecommended: 1,
    isPremiumOnly: 0,
    releaseDate: '2026-12-20',
    rating: 4.7,
    viewCount: 2100000,
    creatorId: 'studio_kashi',
    creatorHandle: '@MythosShorts',
    likesCount: 44300,
    castInfo: [
      { name: 'Tara Chatterjee', role: 'Lead', characterName: 'Ira Sen' },
      { name: 'Karthikeya Rao', role: 'Lead', characterName: 'Agastya' },
    ],
  },
  {
    id: 'series_haveli_echoes',
    slug: 'whispers-of-bhangarh-haveli',
    title: 'Whispers of Bhangarh Haveli',
    titleTe: 'హవేలీ నీడలు',
    titleHi: 'हवेली की परछाइयाँ',
    description:
      'A wedding photography crew takes shelter inside a locked Rajasthan mansion during a dust storm—where old portraits begin rewriting their camera roll.',
    genreId: 'genre_horror',
    language: 'hi',
    totalEpisodes: 32,
    freeEpisodeCount: 6,
    seriesPricePaise: 200,
    isFeatured: 0,
    isPopular: 0,
    isRecentlyAdded: 1,
    isTrending: 1,
    isRecommended: 0,
    isPremiumOnly: 0,
    releaseDate: '2026-12-22',
    rating: 4.6,
    viewCount: 1900000,
    creatorId: 'studio_indus',
    creatorHandle: '@IndusNoir',
    likesCount: 38700,
    castInfo: [
      { name: 'Neha Sharma', role: 'Lead', characterName: 'Maya' },
      { name: 'Vikram Rathore', role: 'Supporting', characterName: 'Suraj' },
    ],
  },
  {
    id: 'series_pg_chaos',
    slug: 'roommates-of-madhapur-pg',
    title: 'Roommates of Madhapur PG',
    titleTe: 'మాదాపూర్ పీజీ గోల',
    titleHi: 'माधापुर पीजी का तड़का',
    description:
      'Four broke software trainees accidentally pitch a fake startup to a real angel investor—and now have 30 days to build the app before demo day.',
    genreId: 'genre_comedy',
    language: 'te',
    totalEpisodes: 35,
    freeEpisodeCount: 6,
    seriesPricePaise: 200,
    isFeatured: 0,
    isPopular: 1,
    isRecentlyAdded: 0,
    isTrending: 0,
    isRecommended: 1,
    isPremiumOnly: 0,
    releaseDate: '2026-12-24',
    rating: 4.8,
    viewCount: 3100000,
    creatorId: 'studio_deccan',
    creatorHandle: '@DeccanOriginals',
    likesCount: 67800,
    castInfo: [
      { name: 'Harsha Vardhan', role: 'Lead', characterName: 'Chintu' },
      { name: 'Sriya G', role: 'Lead', characterName: 'Divya' },
    ],
  },
  {
    id: 'series_courtyard_promises',
    slug: 'four-keys-to-ammamma-house',
    title: "Four Keys to Ammamma's House",
    titleTe: 'అమ్మమ్మ ఇంటి నాలుగు తాళాలు',
    titleHi: 'दादी के घर की चार चाबियाँ',
    description:
      'Three estranged siblings reunite in Godavari for a week to unlock their grandmother’s final will—discovering sacrifices none of them ever knew.',
    genreId: 'genre_family',
    language: 'te',
    totalEpisodes: 36,
    freeEpisodeCount: 6,
    seriesPricePaise: 200,
    isFeatured: 0,
    isPopular: 0,
    isRecentlyAdded: 1,
    isTrending: 0,
    isRecommended: 1,
    isPremiumOnly: 0,
    releaseDate: '2026-12-16',
    rating: 4.9,
    viewCount: 2500000,
    creatorId: 'studio_deccan',
    creatorHandle: '@DeccanOriginals',
    likesCount: 72100,
    castInfo: [
      { name: 'Lakshmi Prasad', role: 'Lead', characterName: 'Ammamma' },
      { name: 'Nikhil Sai', role: 'Lead', characterName: 'Karthik' },
    ],
  },
  {
    id: 'series_clocktower_cipher',
    slug: 'the-charminar-cipher',
    title: 'The Charminar Cipher',
    titleTe: 'చార్మినార్ రహస్య లిపి',
    titleHi: 'चारमीनार की पहेली',
    description:
      'A clockmaker’s daughter decodes a brass pocket watch left inside an antique bazaar shop, pulling her into a decades-old heist mystery.',
    genreId: 'genre_mystery',
    language: 'en',
    totalEpisodes: 33,
    freeEpisodeCount: 6,
    seriesPricePaise: 200,
    isFeatured: 0,
    isPopular: 0,
    isRecentlyAdded: 1,
    isTrending: 1,
    isRecommended: 0,
    isPremiumOnly: 0,
    releaseDate: '2026-12-26',
    rating: 4.7,
    viewCount: 1700000,
    creatorId: 'studio_indus',
    creatorHandle: '@IndusNoir',
    likesCount: 41200,
    castInfo: [
      { name: 'Zoya Khan', role: 'Lead', characterName: 'Farah' },
      { name: 'Aarav Kulkarni', role: 'Lead', characterName: 'Imran' },
    ],
  },
  {
    id: 'series_dockyard_protocol',
    slug: 'vizag-dockyard-protocol',
    title: 'Vizag Dockyard Protocol',
    titleTe: 'వైజాగ్ డాక్‌యార్డ్ ప్రోటోకాల్',
    titleHi: 'वाइज़ैग डॉकयार्ड प्रोटोकॉल',
    description:
      'When a covert cargo container vanishes off the coast of Visakhapatnam, a suspended coast guard tactical lead has 48 hours to clear his squad.',
    genreId: 'genre_action',
    language: 'en',
    totalEpisodes: 34,
    freeEpisodeCount: 6,
    seriesPricePaise: 200,
    isFeatured: 0,
    isPopular: 1,
    isRecentlyAdded: 0,
    isTrending: 1,
    isRecommended: 0,
    isPremiumOnly: 0,
    releaseDate: '2026-12-19',
    rating: 4.8,
    viewCount: 3400000,
    creatorId: 'studio_reelgatha',
    creatorHandle: '@ReelGathaOriginals',
    likesCount: 68500,
    castInfo: [
      { name: 'Cmdr. Aditya', role: 'Lead', characterName: 'Aditya Naidu' },
      { name: 'Pooja Bhatia', role: 'Supporting', characterName: 'Agent Tanya' },
    ],
  },
  {
    id: 'series_courtroom_gold',
    slug: 'final-argument-in-gold',
    title: 'Final Argument in Gold',
    titleTe: 'తుది వాదన',
    titleHi: 'सुनहरा फ़ैसला',
    description:
      'A junior public defender from Vijayawada takes on an impossible corporate negligence case against her own former law professor.',
    genreId: 'genre_drama',
    language: 'te',
    totalEpisodes: 37,
    freeEpisodeCount: 6,
    seriesPricePaise: 200,
    isFeatured: 1,
    isPopular: 0,
    isRecentlyAdded: 1,
    isTrending: 0,
    isRecommended: 1,
    isPremiumOnly: 0,
    releaseDate: '2026-12-27',
    rating: 4.9,
    viewCount: 2900000,
    creatorId: 'studio_reelgatha',
    creatorHandle: '@ReelGathaOriginals',
    likesCount: 75400,
    castInfo: [
      { name: 'Keerthi Suresh Rao', role: 'Lead', characterName: 'Adv. Nandini' },
      { name: 'Prakash Murthy', role: 'Antagonist', characterName: 'Prof. Raghuram' },
    ],
  },
];

const EPISODE_HOOKS = [
  'The Silent Arrival',
  'A Debt Never Forgotten',
  'Behind Closed Gates',
  'Midnight Confrontation',
  'The Unopened Envelope',
  'Shadows at Dawn',
  'The Turning Point',
  'Broken Trust',
  'Hidden Witness',
  'Double Cross',
  'A Dangerous Deal',
  'The Secret Recording',
  'Voices in the Rain',
  'Uninvited Guest',
  'Edge of Betrayal',
  'The Silver Key',
  'Crossfire',
  'Price of Loyalty',
  'The Alibi Cracks',
  'Golden Mask',
];

export function seedDatabase(db: DatabaseClient, config: AppConfig): void {
  const ts = nowIso();

  db.transaction(() => {
    const upsertGenre = `
      INSERT OR IGNORE INTO genres (
        id, slug, name_en, name_te, name_hi, icon_name, color_hex, sort_order, is_active, created_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 1, ?)
    `;
    for (const g of SEED_GENRES) {
      db.run(upsertGenre, g.id, g.slug, g.nameEn, g.nameTe, g.nameHi, g.iconName, g.colorHex, g.sortOrder, ts);
    }

    const upsertPlan = `
      INSERT OR IGNORE INTO membership_plans (
        id, code, name, description, price_paise, currency, billing_cycle_days, benefits_json, is_active, sort_order, created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, 'INR', ?, ?, 1, ?, ?, ?)
    `;
    db.run(
      upsertPlan,
      'plan_monthly_699',
      'reelgatha_premium_monthly_699',
      'ReelGatha Gold Monthly',
      'Unlock all eligible short dramas ad-free for 30 days. Optional recurring plan.',
      69900,
      30,
      JSON.stringify(['ad_free', 'all_premium_episodes', 'exclusive_premieres', 'hd_adaptive_streaming']),
      1,
      ts,
      ts,
    );
    db.run(
      upsertPlan,
      'plan_quarterly_1799',
      'reelgatha_premium_quarterly_1799',
      'ReelGatha Gold Quarterly',
      'Save 14% with 90 days of ad-free access to all eligible dramas and early premieres.',
      179900,
      90,
      JSON.stringify(['ad_free', 'all_premium_episodes', 'exclusive_premieres', 'hd_adaptive_streaming', 'early_access']),
      2,
      ts,
      ts,
    );
    db.run(
      upsertPlan,
      'plan_annual_5999',
      'reelgatha_premium_annual_5999',
      'ReelGatha Gold Annual',
      'Best value: 365 days of unlimited ad-free streaming across every Telugu, Hindi & English drama.',
      599900,
      365,
      JSON.stringify(['ad_free', 'all_premium_episodes', 'exclusive_premieres', 'hd_adaptive_streaming', 'early_access']),
      3,
      ts,
      ts,
    );

    const existingSeriesCount = db.get<{ cnt: number }>('SELECT COUNT(*) AS cnt FROM series')?.cnt ?? 0;
    if (existingSeriesCount === 0) {
      for (const s of SEED_SERIES) {
        db.run(
          `INSERT INTO series (
            id, slug, title, title_te, title_hi, description, primary_genre_id, language,
            poster_url, banner_url, cast_info, total_episodes, free_episode_count, series_price_paise,
            is_featured, is_popular, is_recently_added, is_trending, is_recommended, is_premium_only,
            publication_status, release_date, view_count, rating, creator_id, creator_handle, likes_count,
            created_at, updated_at
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'published', ?, ?, ?, ?, ?, ?, ?, ?)`,
          s.id,
          s.slug,
          s.title,
          s.titleTe,
          s.titleHi,
          s.description,
          s.genreId,
          s.language,
          `/api/v1/media/poster/${s.id}.svg`,
          `/api/v1/media/banner/${s.id}.svg`,
          JSON.stringify(s.castInfo),
          s.totalEpisodes,
          s.freeEpisodeCount,
          s.seriesPricePaise,
          s.isFeatured,
          s.isPopular,
          s.isRecentlyAdded,
          s.isTrending,
          s.isRecommended,
          s.isPremiumOnly,
          s.releaseDate,
          s.viewCount,
          s.rating,
          s.creatorId,
          s.creatorHandle,
          s.likesCount,
          ts,
          ts,
        );

        const seasonId = `${s.id}_s1`;
        db.run(
          `INSERT INTO seasons (id, series_id, season_number, title, description, publication_status, release_date, created_at, updated_at)
           VALUES (?, ?, 1, 'Season 1', ?, 'published', ?, ?, ?)`,
          seasonId,
          s.id,
          `First season of ${s.title}`,
          s.releaseDate,
          ts,
          ts,
        );

        for (let epNum = 1; epNum <= s.totalEpisodes; epNum += 1) {
          const epId = `${s.id}_ep_${epNum}`;
          const hook = EPISODE_HOOKS[(epNum - 1) % EPISODE_HOOKS.length];
          const isFree = epNum <= s.freeEpisodeCount;
          const duration = 85 + ((epNum * 7 + s.title.length * 3) % 60);
          db.run(
            `INSERT INTO episodes (
              id, series_id, season_id, episode_number, title, description, thumbnail_url,
              video_asset_id, duration_seconds, access_rule, publication_status, release_date,
              created_at, updated_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'published', ?, ?, ?)`,
            epId,
            s.id,
            seasonId,
            epNum,
            `Ep ${epNum}: ${hook}`,
            `In Episode ${epNum} of ${s.title}, stakes escalate in under two minutes as a hidden truth surfaces.`,
            `/api/v1/media/thumbnail/${epId}.svg`,
            '',
            duration,
            isFree ? 'free' : 'standard',
            s.releaseDate,
            ts,
            ts,
          );
        }
      }
    }

    if (config.adminBootstrapEmail && config.adminBootstrapPassword) {
      const normalizedEmail = config.adminBootstrapEmail.trim().toLowerCase();
      const existing = db.get<{ id: string }>('SELECT id FROM profiles WHERE email = ?', normalizedEmail);
      let userId = existing?.id;
      if (!userId) {
        userId = newId();
        db.run(
          `INSERT INTO profiles (
            id, email, password_hash, full_name, preferred_language, country_code, is_active, created_at, updated_at
          ) VALUES (?, ?, ?, ?, 'en', 'IN', 1, ?, ?)`,
          userId,
          normalizedEmail,
          hashPassword(config.adminBootstrapPassword),
          config.adminBootstrapName,
          ts,
          ts,
        );
        db.run(
          `INSERT OR IGNORE INTO wallets (user_id, balance_coins, lifetime_earned_coins, lifetime_spent_coins, created_at, updated_at)
           VALUES (?, 50, 50, 0, ?, ?)`,
          userId,
          ts,
          ts,
        );
        db.run(
          `INSERT OR IGNORE INTO user_referral_codes (user_id, referral_code, created_at)
           VALUES (?, ?, ?)`,
          userId,
          `RG${userId.replace(/-/g, '').slice(0, 6).toUpperCase()}`,
          ts,
        );
      }
      db.run(
        `INSERT INTO admin_users (id, user_id, role, is_active, created_at, updated_at)
         VALUES (?, ?, 'super_admin', 1, ?, ?)
         ON CONFLICT(user_id) DO UPDATE SET role = 'super_admin', is_active = 1, updated_at = ?`,
        newId(),
        userId,
        ts,
        ts,
        ts,
      );
    }
  });
}
