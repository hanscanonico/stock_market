---
paths:
  - "**/app/helpers/seo_helper.rb"
  - "**/app/views/**/*"
  - "**/app/controllers/robots_txt_controller.rb"
  - "**/app/controllers/sitemaps_controller.rb"
  - "**/app/models/sitemaps/**/*"
  - "**/app/services/sitemaps/**/*"
  - "**/app/services/search_engines/**/*"
  - "**/app/jobs/search_engines/**/*"
  - "**/config/robots.txt"
---

# SEO
- **Helper**: `SeoHelper` (`app/helpers/seo_helper.rb`) — `set_seo(title:, description:, canonical:, noindex:)` sets meta description, canonical, OG, and Twitter Card tags; `json_ld(data)` renders JSON-LD `<script>` blocks
- **Per-page SEO**: call `set_seo` at the top of each public view; i18n keys under `seo:` in locale files
- **Layout** (`application.html.erb`): fallback meta description + Organization/WebSite JSON-LD on every page
- **Sitemap**: `GET /sitemap.xml` → `SitemapsController` → `Sitemaps::DocumentService`, built on a cache miss and held in `Rails.cache` for a day. `lastmod` is only ever a real change date (newest price bar, Arena snapshot, article `updated_on`) and is omitted where none exists. Never write it under `public/`: deploys replace the container, and a file there would shadow the route
- **IndexNow**: `SearchEngines::AnnouncePagesJob` tells Bing and others each day about sitemap pages that are new, removed or, for `monthly`/`yearly` ones, changed. `announced_pages` remembers what was sent
- **robots.txt**: `config/robots.txt`, served by `RobotsTxtController` with a one-hour cache (Cloudflare keeps files under `public/` for a year), blocks `/admin/`, `/users/`, `/subscription`, `/stripe/`, `/cable`, `/up`
