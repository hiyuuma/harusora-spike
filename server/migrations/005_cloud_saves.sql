-- Per-account cloud saves. user_id is the canonical Webdev users.id (INT).
-- slot: auto / 1 / 2 / 3 (game saves) and profile (endings, CG, best rank).
CREATE TABLE IF NOT EXISTS game_cloud_saves (
 user_id INT NOT NULL,
 slot VARCHAR(16) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 payload MEDIUMTEXT NOT NULL,
 summary TEXT NULL,
 saved_at BIGINT NOT NULL,
 updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
 PRIMARY KEY(user_id,slot)
);
