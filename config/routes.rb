# frozen_string_literal: true

Rails.application.routes.draw do
  devise_for :users
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Mount ActionCable for WebSocket connections
  mount ActionCable.server => "/cable"

  # Use /instruments instead of /assets to avoid conflict with asset pipeline
  resources :instruments, controller: "assets", only: [:index, :show], param: :symbol,
                          constraints: { symbol: %r{[^/]+} } do
    member do
      get "indicators/:kind", to: "assets#indicator", as: :indicator,
                              constraints: ->(req) { IndicatorConfig::REGISTRY.key?(req.params[:kind]&.to_sym) }
      post   "chart_preference/indicators",       to: "user_chart_preferences#add_indicator",
                                                  as: :chart_preference_add_indicator
      patch  "chart_preference/indicators/:kind", to: "user_chart_preferences#update_params",    as: :chart_preference_update_params,
                                                  constraints: ->(req) { IndicatorConfig::REGISTRY.key?(req.params[:kind]&.to_sym) }
      delete "chart_preference/indicators/:kind", to: "user_chart_preferences#remove_indicator", as: :chart_preference_remove_indicator,
                                                  constraints: ->(req) { IndicatorConfig::REGISTRY.key?(req.params[:kind]&.to_sym) }
      patch  "chart_preference/reorder",          to: "user_chart_preferences#reorder",
                                                  as: :chart_preference_reorder
    end
    collection do
      get :asset_options
    end
  end
  resources :investment_simulations, only: [:index] do
    collection do
      get :asset_options
    end
  end
  resources :articles, only: [:index, :show], param: :slug
  resources :screeners, only: [:index]
  resources :saved_screeners, only: %i[index create update destroy]
  namespace :arena, path: "alpha-arena" do
    resources :agents, only: %i[index new create destroy]
  end
  get "alpha-arena",       to: "arena#index", as: :alpha_arena
  get "alpha-arena/:slug", to: "arena#show",  as: :alpha_arena_agent
  resources :indicator_alerts, only: %i[index new create destroy] do
    collection do
      get :asset_options
    end
    member do
      patch :toggle
    end
  end

  resource :watchlist, only: [:show]
  resources :watchlist_items, only: [:create, :destroy]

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
    resources :users, only: [:index, :update]
    resources :sync_runs, only: %i[index show]
    root to: "assets#index"
  end

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", :as => :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  post "locale", to: "locale#update", as: :switch_locale

  resource :subscription, only: [:new, :create], controller: "subscriptions" do
    get  :success
    get  :cancel
    post :portal, on: :collection
  end

  post "stripe/webhooks", to: "stripe_webhooks#create", as: :stripe_webhooks

  get "support", to: "pages#support", as: :support

  # Defines the root path route ("/")
  root "assets#index"
end
