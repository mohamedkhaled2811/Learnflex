CREATE TABLE profiles (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL,
  native_lang TEXT NOT NULL,          -- BCP-47, e.g. 'ar'
  target_lang TEXT NOT NULL,          -- e.g. 'en'
  level TEXT NOT NULL,                -- 'A1'..'C2'
  created_at INTEGER NOT NULL
);

CREATE TABLE media (
  id TEXT PRIMARY KEY,                -- media_id hash
  path TEXT NOT NULL,                 -- last known path
  title TEXT,
  duration_ms INTEGER,
  last_position_ms INTEGER DEFAULT 0,
  subtitle_offset_ms INTEGER DEFAULT 0,
  created_at INTEGER NOT NULL
);

CREATE TABLE subtitle_sources (
  id INTEGER PRIMARY KEY,
  media_id TEXT NOT NULL REFERENCES media(id),
  kind TEXT NOT NULL,                 -- 'external' | 'embedded' | 'whisper'
  lang TEXT,
  locator TEXT NOT NULL,              -- file path or stream index
  content_hash TEXT NOT NULL
);

CREATE TABLE cues (
  source_id INTEGER NOT NULL REFERENCES subtitle_sources(id),
  idx INTEGER NOT NULL,
  start_ms INTEGER NOT NULL,
  end_ms INTEGER NOT NULL,
  text TEXT NOT NULL,
  raw_text TEXT NOT NULL,
  words_json TEXT,                    -- word timings, speech recognition only
  PRIMARY KEY (source_id, idx)
);

CREATE TABLE analyses (
  id INTEGER PRIMARY KEY,
  profile_id INTEGER NOT NULL REFERENCES profiles(id),
  source_id INTEGER NOT NULL REFERENCES subtitle_sources(id),
  cache_key TEXT NOT NULL UNIQUE,     -- see Pre-watch analysis
  model TEXT NOT NULL,
  prompt_version INTEGER NOT NULL,
  status TEXT NOT NULL,               -- 'running' | 'done' | 'failed' | 'cancelled'
  progress REAL DEFAULT 0,
  created_at INTEGER NOT NULL
);

CREATE TABLE cards (
  id INTEGER PRIMARY KEY,
  analysis_id INTEGER NOT NULL REFERENCES analyses(id),
  term TEXT NOT NULL,
  lemma TEXT NOT NULL,
  type TEXT NOT NULL,                 -- word | phrasal_verb | idiom | slang | expression
  first_cue_idx INTEGER NOT NULL,
  translation TEXT NOT NULL,
  meaning_in_context TEXT NOT NULL,
  explanation TEXT NOT NULL,
  example TEXT,
  ipa TEXT,
  register TEXT,
  difficulty TEXT
);

CREATE TABLE card_occurrences (
  card_id INTEGER NOT NULL REFERENCES cards(id),
  cue_idx INTEGER NOT NULL,
  PRIMARY KEY (card_id, cue_idx)
);

CREATE TABLE word_status (
  profile_id INTEGER NOT NULL REFERENCES profiles(id),
  lang TEXT NOT NULL,
  lemma TEXT NOT NULL,
  status TEXT NOT NULL,               -- 'unknown' | 'learning' | 'known'
  updated_at INTEGER NOT NULL,
  PRIMARY KEY (profile_id, lang, lemma)
);

CREATE TABLE vocabulary (
  id INTEGER PRIMARY KEY,
  profile_id INTEGER NOT NULL REFERENCES profiles(id),
  term TEXT NOT NULL,
  lemma TEXT NOT NULL,
  lang TEXT NOT NULL,
  translation TEXT NOT NULL,
  explanation TEXT NOT NULL,
  sentence TEXT NOT NULL,
  media_id TEXT REFERENCES media(id),
  start_ms INTEGER,
  end_ms INTEGER,
  notes TEXT,
  fsrs_state TEXT,                    -- JSON, phase 3
  due_at INTEGER,                     -- phase 3
  created_at INTEGER NOT NULL
);

CREATE TABLE chat_messages (
  id INTEGER PRIMARY KEY,
  profile_id INTEGER NOT NULL REFERENCES profiles(id),
  media_id TEXT NOT NULL REFERENCES media(id),
  position_ms INTEGER NOT NULL,
  role TEXT NOT NULL,                 -- 'user' | 'assistant'
  content TEXT NOT NULL,
  created_at INTEGER NOT NULL
);

CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL);
