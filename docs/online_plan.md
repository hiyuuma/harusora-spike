# オンライン機能（ランキング＋ログイン＋クラウドセーブ）設計メモ

ユーザー承認済み（2026-11-12）：Manusログイン / クラウドセーブ / 全国ランキング（アカウント連動）。

## サーバー構成（server/）
- install-auth で導入した Webdev 認証バックエンド（index.mjs / app.mjs / routers.mjs / webdev-adapter.mjs）
- `server/leaderboard/` : leaderboard-reference のモジュールをコピー（account モード）
- `server/migrations/` : 000_users / 001-003 リーダーボード / 004 ボード定義 / 005 クラウドセーブ
- `server/migrate.mjs` : `npm --prefix server run db:migrate`
- tRPC (`game.*`): `leaderboard.{list,beginRun,submitRun}`, `cloud.{all,put}`, `profile.{me,setName}`
- 設定: features.server/database=true, deploy.dockerfilePath=server/Dockerfile, healthPath=/api/health
- ルート: `/api/*` -> server, `/*` -> static
- 宣言: `game-backend-contract.json` (boards: haru-score-v1 / rules v1)

## ボード
- id `haru-score-v1`, rules `v1`, desc, score = round(final_score.total * 100), 0..20000
- beginRun は最終スコア確定時に呼ぶ（run 有効期限30分のため、プレイ開始時では長すぎて失効する）
- 表示名は OAuth の氏名を使わず「ななしの顧問」＋プレイヤーが設定するニックネーム（最大12文字）

## クライアント（Godot）
- `autoload/online.gd` (Online): ログイン状態、クラウド同期、ランキング送信/取得。ローカルプレビューでは「利用できません」
- 同期方針: スロットごとに saved_at が新しい方を採用。プロフィール（エンディング/CG/ベストランク）は和集合
- UI: タイトルにログイン/ランキングボタン、結果画面に送信状況＋ランキングボタン、セーブダイアログにクラウド表示

## 検証
- Node 側: ルーター単体テスト（DBなしのモック）＋構文チェック
- Godot 側: ヘッドレススモーク（オフライン動作を維持）
- オンライン本番確認はチェックポイント Preview でユーザーが実施（ローカルでは不可）
