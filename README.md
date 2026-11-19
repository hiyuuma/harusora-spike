# ハルソラ・スパイク ― 君とつなぐ一年 ―

女子バレーボール部の顧問になり、1年間（全29旬）の育成と交流を通して全国大会優勝を目指す、2Dアニメ調の育成アドベンチャーゲームです。Godot 4（Webエクスポート）で作られています。

## 特徴
- 現行の6人制ルール（リベロ・ローテーション・3セットマッチ等）に沿った試合シミュレーション
- 9人の部員との交流・100本以上のイベント（独自シナリオDSL）
- 練習／放課後／試合の育成ループと、絆・エンディング分岐
- Manusアカウントによるログイン、クラウドセーブ、全国ランキング（`server/`）

## 構成
| パス | 内容 |
| --- | --- |
| `scripts/` `autoload/` | ゲーム本体（GDScript） |
| `data_src/` `tools/build_story.py` | シナリオ原稿とコンパイラ（`config/story.json` を生成） |
| `server/` | クラウドセーブ・ランキング用バックエンド（Node.js + MySQL） |
| `tools/` | シナリオ検証、バランス調整、スモークテスト、撮影用スクリプト |
| `docs/` | 設定資料、シナリオ記法、競技規則メモ |
| `assets/` | AI生成の立ち絵・背景・CG、BGM、日本語フォント |

## 開発
```sh
godot --headless --import
python3 tools/build_story.py && python3 tools/lint_story.py
godot --headless -s tools/smoke_match.gd
godot --headless -s tools/test_rules.gd -- 40 45
godot --headless -s tools/test_online.gd
```
Webエクスポートは `export_presets.cfg` の `Web` プリセットを使います（`godot --headless --export-release Web dist/index.html`）。

## バックエンド
`server/` は `DATABASE_URL`（MySQL）を環境変数で受け取ります。`npm --prefix server run db:migrate` でスキーマを適用し、`server/Dockerfile` でコンテナ化できます。ログインにはManusのOAuth環境が必要です。

## 注意
- 画像・音声はAI生成の素材です。
- ランキングのスコアはクライアント申告で、不正対策はありません。
