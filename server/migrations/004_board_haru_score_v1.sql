-- Immutable board definition for ハルソラ・スパイク. Do not edit after it is applied:
-- changed scoring rules need a new board id (and a new numbered migration).
-- score = round(final total points * 100), higher is better. The run is issued at
-- settlement time (a full season takes longer than the 30 minute run lifetime),
-- so the duration bounds only cover the short issue-to-submit window.
INSERT IGNORE INTO game_lb_boards
 (namespace,id,rules_version,direction,min_score,max_score,min_duration_ms,max_duration_ms,`open`)
VALUES
 ('production','haru-score-v1','v1','desc',0,20000,0,1800000,TRUE);
