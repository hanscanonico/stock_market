# frozen_string_literal: true

Rails.application.routes.draw do
  # See LocalizedPath.url_options; this covers url_helpers used outside controllers and mailers.
  default_url_options path_params: { locale: nil }

  devise_for :users, controllers: { registrations: "users/registrations", confirmations: "users/confirmations",
                                    passwords: "users/passwords", omniauth_callbacks: "users/omniauth_callbacks",
                                    sessions: "users/sessions" }, failure_app: "Users::RefusedRequest"
  namespace :users do
    resource :google_connection, only: :destroy
    resources :access_tokens, only: %i[index create destroy]
    resources :connected_assistants, only: :destroy
  end

  mount ActionCable.server => "/cable"

  match "mcp", to: "mcp#handle", via: %i[get post delete]
  use_doorkeeper do
    controllers authorizations: "oauth/authorizations"
    skip_controllers :applications, :authorized_applications, :token_info
  end
  post "oauth/register", to: "oauth/registrations#create", as: :oauth_registration
  # The second address is where an assistant looks that ignores the header of the refusal.
  get ".well-known/oauth-protected-resource/mcp", to: "oauth/protected_resources#show", as: :oauth_protected_resource
  get ".well-known/oauth-protected-resource", to: "oauth/protected_resources#show"

  get "alpha-arena/claude/purchases.csv", to: "arena/claude_purchases#index", as: :arena_claude_purchases
  get "stocks-after-wars-and-attacks.csv", to: "war_list_files#show", as: :war_list_file, format: false
  get "alpha-arena/:study.csv", to: "arena/study_files#show", as: :arena_study_file,
                                study: /buy-and-hold|stop-loss|take-profit|indicator-settings|single-asset/

  resources :saved_screeners, only: %i[index create update destroy]
  # Before the backtests, whose :token would take "new".
  scope "(:locale)", locale: /fr/ do
    get "alpha-arena/backtests/new", to: "arena/backtests#new", as: :new_arena_backtest
    post "alpha-arena/backtests",    to: "arena/backtests#create", as: :run_arena_backtest
    get "alpha-arena/assets",         to: "arena/assets#index", as: :arena_assets
    get "alpha-arena/examples",       to: "arena/examples#index", as: :arena_examples
    get "alpha-arena/stop-loss",      to: "arena/stop_losses#show", as: :arena_stop_loss
    get "alpha-arena/take-profit",    to: "arena/take_profits#show", as: :arena_take_profit
    get "alpha-arena/buy-and-hold",   to: "arena/buy_and_holds#show", as: :arena_buy_and_hold
    get "alpha-arena/indicator-settings", to: "arena/indicator_settings#show", as: :arena_indicator_settings
    get "alpha-arena/win-rate",       to: "arena/win_rates#show", as: :arena_win_rate
    get "alpha-arena/signals",        to: "arena/signals#show", as: :arena_signals
    get "alpha-arena/trading-costs",  to: "arena/trading_costs#show", as: :arena_trading_costs
    get "alpha-arena/market-falls",   to: "arena/market_falls#show", as: :arena_market_falls
    get "alpha-arena/best-strategy", to: "arena/best_strategies#show", as: :arena_best_strategy
    get "alpha-arena/skill-or-luck",  to: "arena/skill_or_luck#show", as: :arena_skill_or_luck
    get "alpha-arena/last-years-best", to: "arena/last_years_bests#show", as: :arena_last_years_best
    get "alpha-arena/since-the-book", to: "arena/since_the_books#show", as: :arena_since_the_book
    get "alpha-arena/compare/:pair",  to: "arena/strategy_pairs#show", as: :arena_strategy_pair
    get "alpha-arena/strategies/:asset", to: "arena/asset_strategies#show", as: :arena_asset_strategies
    # The home page and the guides show the short version in a frame, whose links work without one too.
    get "alpha-arena/examples/:slug/:asset", to: "arena/tested_ideas#show",
                                             constraints: ->(request) { Arena::TestedIdea::FRAMES.include?(request.headers["Turbo-Frame"]) }
    get "alpha-arena/examples/:slug/stocks", to: "arena/tested_ideas#stocks", as: :arena_tested_stocks
    get "alpha-arena/examples/:slug(/:asset)", to: "arena/examples#show", as: :arena_example
    get "alpha-arena/portfolios",     to: "arena/portfolios#index", as: :arena_portfolios
    get "alpha-arena/portfolios/:slug", to: "arena/portfolios#show", as: :arena_portfolio
    get "alpha-arena/rotations",      to: "arena/rotations#index", as: :arena_rotations
    get "alpha-arena/rotations/:slug", to: "arena/rotations#show", as: :arena_rotation
    resources :arena_follows, path: "alpha-arena/follows", controller: "arena/follows", only: %i[new create destroy]
    resource :arena_claude_emails, path: "alpha-arena/stock-picks/emails", controller: "arena/claude_emails",
                                   only: %i[new create destroy]
  end
  namespace :arena, path: "alpha-arena" do
    resources :agents, only: %i[index new create update destroy] do
      get :live, on: :collection, to: "live_standings#mine", defaults: { format: :turbo_stream }
      post :resume, on: :member
    end
    resources :backtests, only: %i[index show update], param: :token do
      get :compare, on: :collection
      resources :rounds, only: :show, param: :position, controller: "backtest_rounds"
      resource :settings_check, only: :create
      resource :kept_years, only: :create, path: "kept-years"
    end
  end

  known_indicator = ->(req) { IndicatorConfig::REGISTRY.key?(req.params[:kind]&.to_sym) }

  # English stays unprefixed, so /en is deliberately not a route.
  scope "(:locale)", locale: /fr/ do
    resource :search, only: :show
    # Cloudflare keeps a file by the extension of its address.
    scope "share-pictures", controller: :share_pictures, format: false, as: :share_picture do
      get "instruments/:symbol.png", action: :instrument, as: :instrument, constraints: { symbol: %r{[^/]+} }
      get "compare/:pair.png", action: :comparison, as: :comparison, constraints: { pair: %r{[^/]+} }
      get "backtests/:token.png", action: :backtest, as: :backtest, constraints: { token: /[A-Za-z0-9]+/ }
      get "what-happened-next/:symbol/:event.png", action: :market_event, as: :market_event,
                                                   constraints: { symbol: %r{[^/]+}, event: /[a-z0-9-]+/ }
      get "drawdowns/:symbol.png", action: :drawdown, as: :drawdown, constraints: { symbol: /[A-Z.-]+/ }
    end
    # Use /instruments instead of /assets to avoid conflict with asset pipeline
    resources :instruments, controller: "assets", only: %i[index show], param: :symbol,
                            constraints: { symbol: %r{[^/]+} } do
      get :asset_options, on: :collection
      member do
        post   "chart_preference/indicators",       to: "user_chart_preferences#add_indicator",
                                                    as: :chart_preference_add_indicator
        patch  "chart_preference/indicators/:kind", to: "user_chart_preferences#update_params",
                                                    as: :chart_preference_update_params,
                                                    constraints: known_indicator
        delete "chart_preference/indicators/:kind", to: "user_chart_preferences#remove_indicator",
                                                    as: :chart_preference_remove_indicator,
                                                    constraints: known_indicator
        patch  "chart_preference/reorder",          to: "user_chart_preferences#reorder",
                                                    as: :chart_preference_reorder
      end
      get "indicators/:kind", to: "assets#indicator", as: :indicator, on: :member, constraints: known_indicator
      get "chart", to: "assets#chart", as: :chart, on: :member, defaults: { format: :json }
      get "live-quote", to: "live_quotes#show", as: :live_quote, on: :member, defaults: { format: :turbo_stream }
    end
    get "manifest.webmanifest", to: "web_manifests#show", as: :web_manifest, format: false
    get "live-header", to: "live_quotes#header", as: :live_header
    get "live-markets", to: "live_quotes#markets", as: :live_markets, defaults: { format: :turbo_stream }
    get "live-prices", to: "live_quotes#list", as: :live_prices, defaults: { format: :turbo_stream }
    get "live-alerts", to: "live_quotes#alerts", as: :live_alerts, defaults: { format: :turbo_stream }
    get "live-alerts/preview", to: "live_quotes#alert_preview", as: :live_alert_preview, defaults: { format: :turbo_stream }
    get "live-screen", to: "live_quotes#screen", as: :live_screen, defaults: { format: :turbo_stream }
    constraints(->(req) { Screeners::ReadyScreen.find(req.params[:slug]).present? }) do
      get "live-screen/:slug", to: "live_quotes#ready_screen", as: :live_ready_screen, defaults: { format: :turbo_stream }
      get "live-screen/:slug/preview", to: "live_quotes#ready_preview", as: :live_ready_preview, defaults: { format: :turbo_stream }
    end
    get "live-indexes", to: "live_quotes#indexes", as: :live_indexes, defaults: { format: :turbo_stream }
    get "live-indexes/:study", to: "live_quotes#index_study", as: :live_index_study, defaults: { format: :turbo_stream },
                               constraints: { study: /averages|bear_markets|calendar_months|corrections|daily_moves|elections|extremes|fed_chairs|half_years|january_barometers|january_effects|milestones|month_turns|presidential_cycles|presidents|quarters|record_highs|streaks|super_bowls|wall_street_forecasts|yearly_falls/ }
    get "live-statistics", to: "live_quotes#statistics", as: :live_statistics, defaults: { format: :turbo_stream }
    get "live-record-days/:symbol", to: "live_quotes#record_days", as: :live_record_days, defaults: { format: :turbo_stream },
                                    constraints: { symbol: /[A-Z.-]+/ }
    get "live-snapshot", to: "live_quotes#snapshot", as: :live_snapshot, defaults: { format: :turbo_stream }
    get "live-snapshot/rsi", to: "live_quotes#rsi", as: :live_rsi, defaults: { format: :turbo_stream }
    get "live-markets/:year(/:part)", to: "live_quotes#period_markets", as: :live_period_markets,
                                      constraints: { year: /\d{4}/, part: /0[1-9]|1[0-2]|q[1-4]/ },
                                      defaults: { format: :turbo_stream }
    get "live-markets/best-performing-stocks", to: "live_quotes#performers", as: :live_performers, defaults: { format: :turbo_stream }
    get "live-markets/stocks-up-every-year", to: "live_quotes#yearly_runs", as: :live_yearly_runs, defaults: { format: :turbo_stream }
    get "live-markets/sp-500-in-:currency", to: "live_quotes#currency_years", as: :live_currency_years, defaults: { format: :turbo_stream }
    get "live-markets/us-stocks-in-:currency", to: "live_quotes#currency_returns", as: :live_currency_returns, defaults: { format: :turbo_stream }
    get "live-markets/:group", to: "live_quotes#group_returns", as: :live_group_returns, defaults: { format: :turbo_stream },
                               constraints: { group: /[a-z][a-z0-9-]+/ }
    get "live-current-markets", to: "live_quotes#current_markets", as: :live_current_markets, defaults: { format: :turbo_stream }
    get "live-simulation", to: "live_quotes#simulation", as: :live_simulation, defaults: { format: :turbo_stream }
    get "live-movers", to: "live_quotes#movers", as: :live_movers, defaults: { format: :turbo_stream }
    get "live-arena", to: "arena/live_standings#board", as: :live_arena, defaults: { format: :turbo_stream }
    get "live-arena/claude", to: "arena/live_standings#claude", as: :live_arena_claude, defaults: { format: :turbo_stream }
    get "live-arena/:slug", to: "arena/live_standings#show", as: :live_arena_agent, defaults: { format: :turbo_stream }
    get "live-signals", to: "arena/live_standings#signals", as: :live_signals, defaults: { format: :turbo_stream }
    get "live-signals/:asset", to: "arena/live_standings#asset_signals", as: :live_asset_signals, defaults: { format: :turbo_stream }
    get "live-signals/:asset/:slug", to: "arena/live_standings#test_signal", as: :live_test_signal, defaults: { format: :turbo_stream }
    get "live-stock-picks", to: "arena/live_standings#picks", as: :live_stock_picks, defaults: { format: :turbo_stream }
    resources :articles, only: %i[index show], param: :slug
    resources :investment_simulations, only: :index do
      get :asset_options, on: :collection
    end
    resources :screeners, only: :index
    resources :ready_screens, path: "screeners", only: :show, param: :slug,
                              constraints: ->(req) { Screeners::ReadyScreen.find(req.params[:slug]).present? }
    resources :movers, only: :index
    resource :stock_alerts, path: "stock-alerts", only: :show
    resources :current_markets, path: "markets-today", only: :index
    get "markets/day", to: "market_days#index", as: :market_day_search
    resources :market_days, path: "markets/:year/:month", only: :show, param: :day,
                            constraints: { year: /\d{4}/, month: /0[1-9]|1[0-2]/, day: /0[1-9]|[12]\d|3[01]/ }
    resources :markets, only: %i[index show], param: :year, constraints: { year: /\d{4}/ } do
      resources :months, path: "", only: :show, param: :month, controller: "market_months",
                         constraints: { month: /0[1-9]|1[0-2]/ }
      resources :quarters, path: "", only: :show, param: :quarter, controller: "market_quarters",
                           constraints: { quarter: /q[1-4]/ }
    end
    resources :stock_splits, path: "stock-splits", only: :index
    resources :cac40_stocks, path: "cac-40-stocks", only: :index
    resources :cac40_years, path: "cac-40-stocks", only: :show, param: :year, constraints: { year: /\d{4}/ }
    resources :cac40_months, path: "cac-40-stocks/:year", only: :show, param: :month,
                             constraints: { year: /\d{4}/, month: /0[1-9]|1[0-2]/ }
    resources :cac40_quarters, path: "cac-40-stocks/:year", only: :show, param: :quarter,
                               constraints: { year: /\d{4}/, quarter: /q[1-4]/ }
    resources :largest_etfs, path: "largest-etfs", only: :index
    resources :sectors, path: "sp-500-sectors", only: :index
    resources :stock_groups, path: "stocks", only: %i[index show], param: :slug
    resources :etf_groups, path: "etfs", only: %i[index show], param: :slug
    resources :largest_etf_years, path: "largest-etfs", only: :show, param: :year, constraints: { year: /\d{4}/ }
    resources :largest_etf_months, path: "largest-etfs/:year", only: :show, param: :month,
                                   constraints: { year: /\d{4}/, month: /0[1-9]|1[0-2]/ }
    resources :largest_etf_quarters, path: "largest-etfs/:year", only: :show, param: :quarter,
                                     constraints: { year: /\d{4}/, quarter: /q[1-4]/ }
    get "us-stocks-in-:currency", to: "currency_returns#index", as: :currency_returns
    get "sp-500-in-:currency", to: "currency_years#index", as: :currency_years
    resources :market_statistics, path: "market-statistics", only: :index
    resources :statistics, path: "index-statistics", only: :index
    resources :holding_periods, path: "holding-periods", only: :index
    resources :monthly_plans, path: "monthly-investing-results", only: :index
    resources :purchase_days, path: "monthly-investing-day", only: :index
    resources :bear_markets, path: "bear-markets", only: :index
    resources :corrections, path: "stock-market-corrections", only: :index
    resources :yearly_falls, path: "intra-year-declines", only: :index
    resources :average_crosses, path: "golden-death-crosses", only: :index
    resources :cross_emails, path: "cross-emails", only: :create do
      get :sent, on: :collection
    end
    get "what-happened-next", to: "market_events#index", as: :market_events
    get "what-happened-next/:symbol/:event", to: "market_events#show", as: :market_event,
                                             constraints: { symbol: %r{[^/]+}, event: /[a-z0-9-]+/ }
    resources :record_highs, path: "record-highs", only: :index
    resources :milestones, path: "market-milestones", only: :index
    resources :latest_sessions, path: "latest-sessions", only: :index
    resources :extremes, path: "best-and-worst-days", only: :index
    resources :record_days, path: "best-and-worst-days", only: :show, param: :symbol, constraints: { symbol: /[A-Z.-]+/ }
    resources :drawdowns, only: :show, param: :symbol, constraints: { symbol: /[A-Z.-]+/ }
    resources :streaks, path: "winning-and-losing-streaks", only: :index
    resources :daily_moves, path: "big-daily-moves", only: :index
    resources :calendar_months, path: "returns-by-month", only: :index
    resources :quarters, path: "returns-by-quarter", only: :index
    resources :half_years, path: "sell-in-may", only: :index
    resources :weekdays, path: "returns-by-weekday", only: :index
    resources :letters, path: "letter-to-yourself", only: %i[new create], path_names: { new: "" } do
      get :sent, on: :collection
    end
    resources :contests, path: "stock-picking-contest", only: %i[new create], path_names: { new: "" } do
      get :stocks, on: :collection, format: :json
    end
    resources :overnight_returns, path: "overnight-returns", only: :index
    resources :month_turns, path: "turn-of-the-month", only: :index
    resources :famous_patterns, path: "do-patterns-last", only: :index
    resources :next_years, path: "next-year-returns", only: :index
    resources :wall_street_forecasts, path: "wall-street-forecasts", only: :index
    get "stock-picks-race", to: "stock_picks_races#index", as: :stock_picks_race
    get "stock-picks-race/:year", to: "stock_picks_races#show", as: :stock_picks_race_year,
                                  constraints: { year: /\d{4}/ }
    get "chatgpt-stock-picks", to: "ai_stock_picks#index", as: :ai_stock_picks
    resources :january_barometers, path: "january-barometer", only: :index
    resources :january_effects, path: "january-effect", only: :index
    resources :witching_days, path: "triple-witching-days", only: :index
    resources :clock_changes, path: "clock-changes", only: :index
    get "market-dates.ics", to: "market_date_files#show", as: :market_date_file, format: false
    resources :market_dates, path: "market-dates", only: :index
    get "stock-market-holidays", to: "market_holidays#index", as: :market_holidays
    resources :super_bowls, path: "super-bowl-indicator", only: :index
    get "dogs-of-the-dow", to: "dogs_of_the_dow#index", as: :dogs_of_the_dow
    get "after-an-ipo", to: "ipos#index", as: :ipos
    get "stocks-after-wars-and-attacks", to: "wars_and_attacks#index", as: :wars_and_attacks
    get "fed-rate-cycles", to: "fed_rate_cycles#index", as: :fed_rate_cycles
    get "joining-the-sp-500", to: "sp500_joins#index", as: :sp500_joins
    resources :presidential_cycles, path: "presidential-cycle", only: :index
    resources :presidents, path: "stocks-by-president", only: :index
    resources :fed_chairs, path: "stocks-by-fed-chair", only: :index
    resources :elections, path: "cac-40-elections", only: :index
    resources :fed_decisions, path: "fed-decision-days", only: :index
    resources :ecb_decisions, path: "ecb-decision-days", only: :index
    resources :stock_falls, path: "when-stocks-fall", only: :index
    resources :then_and_now, path: "then-and-now", only: %i[index show], param: :slug,
                             constraints: { slug: /[a-z0-9-]+/ }
    resources :performers, path: "best-performing-stocks", only: %i[index show], param: :year,
                           constraints: { year: /\d{4}/ } do
      resources :months, path: "", only: :show, param: :month, controller: "performer_months",
                         constraints: { month: /0[1-9]|1[0-2]/ }
      resources :quarters, path: "", only: :show, param: :quarter, controller: "performer_quarters",
                           constraints: { quarter: /q[1-4]/ }
    end
    resources :stock_moves, path: "biggest-stock-moves", only: %i[index show], param: :year,
                            constraints: { year: /\d{4}/ }
    resources :volatilities, path: "most-volatile-stocks", only: :index
    resources :yearly_runs, path: "stocks-up-every-year", only: :index
    resources :comparisons, path: "compare", only: %i[index show], param: :pair, constraints: { pair: %r{[^/]+} }
    resources :watchlist_items, only: [:create, :destroy]
    get "support", to: "pages#support", as: :support
    get "ai-assistants", to: "pages#ai_assistants", as: :ai_assistants
    get "alpha-arena", to: "arena#index", as: :alpha_arena
    get "alpha-arena/feed.atom", to: "arena/feeds#show", as: :arena_feed, format: false, defaults: { format: "atom" }
    get "alpha-arena/claude", to: "arena/claude#show", as: :arena_claude
    get "alpha-arena/stock-picks", to: "arena/stock_picks#show", as: :arena_stock_picks
    get "alpha-arena/results", to: "arena/results#index", as: :arena_results
    get "alpha-arena/results/:horizon/:ends_on", to: "arena/results#show", as: :arena_result
    get "alpha-arena/letters/:month", to: "arena/letters#show", as: :arena_letters,
                                      constraints: { month: /\d{4}-(?:0[1-9]|1[0-2])/ }
    get "alpha-arena/:slug", to: "arena#show", as: :alpha_arena_agent
    get "pricing",           to: "subscriptions#new", as: :new_subscription
    post "subscription",     to: "subscriptions#create", as: :subscription
    get "subscription/new",  to: redirect { |params, _|
      LocalizedPath.for("/pricing", params[:locale] || I18n.default_locale)
    }
    root "assets#index"
  end
  resources :indicator_alerts, only: %i[index new create edit update destroy] do
    collection do
      get :asset_options
      get :preview
    end
    member do
      patch :toggle
    end
  end

  resources :price_alerts, only: %i[new create edit update destroy] do
    patch :toggle, on: :member
  end

  resource :push_subscription, only: %i[create destroy]
  # At the root, or it wouldn't cover the whole site.
  get "service-worker", to: "rails/pwa#service_worker", as: :service_worker

  resource :watchlist, only: [:show]
  resource :watchlist_emails, path: "watchlist/emails", only: :update

  # Global per-user order of the reorderable blocks on the asset show view.
  patch "layout_preference/reorder", to: "user_layout_preferences#reorder", as: :layout_preference_reorder
  namespace :admin do
    resources :instruments, controller: "assets", only: %i[index edit update destroy], param: :symbol,
                            constraints: { symbol: %r{[^/]+} } do
      collection do
        post :sync
        post :sync_single
      end
    end
    resources :users, only: %i[index update destroy]
    resources :sync_runs, only: %i[index show]
    resources :consent_choices, only: :index
    resources :cross_emails, only: :index
    root to: "assets#index"
  end

  # Admins only: anyone else signed in gets a 404, a signed-out visitor the sign-in page (ADR 0011).
  authenticate :user, ->(user) { user.admin? } do
    # Not its settings, which import or export every flag or post them to Flipper Cloud. A scope, since a
    # lambda in the mount's own constraints: would replace the admin check.
    constraints(->(request) { !request.path.start_with?("/admin/flipper/settings") }) do
      mount Flipper::UI.app(Flipper), at: "/admin/flipper", as: :flipper_ui
    end
  end

  get "up" => "rails/health#show", :as => :rails_health_check
  get "sitemap.xml", to: "sitemaps#show", format: false
  get "llms.txt", to: "llms_txt#show", format: false
  get "robots.txt", to: "robots_txt#show", format: false

  post "locale", to: "locale#update", as: :switch_locale

  resource :subscription, only: [], controller: "subscriptions" do
    get  :success
    get  :cancel
    post :portal, on: :collection
  end
  post "subscription/trial", to: "pro_trials#create", as: :pro_trial

  resources :consent_choices, only: :create

  resource :unsubscription, path: "unsubscribe/:kind/:token", only: %i[show create]
  scope "cross-emails", module: "cross_emails", as: "cross_email" do
    resource :confirmation, path: "confirm/:token", only: %i[show create]
    resource :stop, path: "stop/:token", only: %i[show create]
    resource :renewal, path: "again/:token", only: %i[show create]
  end
  resource :my_letter, path: "my-letter", only: %i[show update destroy] do
    post :confirm
  end
  # Each page takes the token of its link as a parameter (docs/adr/0069-contests-between-friends.md).
  scope "contest", module: "contests", as: "contest" do
    get "", to: "boards#show", as: :board
    post "join", to: "entries#create", as: :entries
    post "again", to: "replays#create", as: :replay
    resource :player, path: "me", only: %i[show update destroy]
    resource :organiser, only: %i[show update destroy] do
      post :new_link, path: "new-link"
      post :new_join_link, path: "new-join-link"
      resources :players, only: %i[update destroy], controller: "organised_players"
    end
  end

  post "stripe/webhooks", to: "stripe_webhooks#create", as: :stripe_webhooks

  get "about", to: "pages#about", as: :about
  get "privacy", to: "pages#privacy", as: :privacy
end
