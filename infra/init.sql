CREATE TABLE test_runs (
  id SERIAL PRIMARY KEY,
  project TEXT,
  total INT,
  passed INT,
  failed INT,
  created_at TIMESTAMP DEFAULT NOW()
);