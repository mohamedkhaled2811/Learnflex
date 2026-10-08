-- Finished pieces of an analysis, so a crash or a quit resumes where it stopped.
-- key: 'words' (word candidates), 'expr:<window>' (checked model output), 'item:<id>' (card item handled).
CREATE TABLE analysis_steps (
  analysis_id INTEGER NOT NULL REFERENCES analyses(id),
  key TEXT NOT NULL,
  data TEXT NOT NULL,
  PRIMARY KEY (analysis_id, key)
);
