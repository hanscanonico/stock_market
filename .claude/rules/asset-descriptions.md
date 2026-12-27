---
paths:
  - "**/app/models/asset_description*"
  - "**/app/models/asset_descriptions/**/*"
  - "**/app/services/asset_descriptions/**/*"
  - "**/lib/tasks/asset_descriptions.rake"
  - "**/spec/**/*asset_description*"
---

# AI Asset Descriptions
- `AssetDescription`: one AI-written summary per asset and locale, shown as the asset page "About" section and SEO description; unrelated to `assets.description`
- `bin/rails asset_descriptions:submit` (`CATEGORY=`, `LOCALES=`, `LIMIT=`, `ALL=1`) → Message Batches API; `asset_descriptions:import` (rerunnable) stores ended batches; `asset_descriptions:status`
- Needs `ANTHROPIC_API_KEY` in `.env`; specs inject a stubbed `client:` and never hit the API
