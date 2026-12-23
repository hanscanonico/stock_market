# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Following a tested strategy" do
  let(:user) { create(:user) }
  let(:params) { { strategy: "golden_cross", asset: "SPY" } }
  let(:test_path) { "/alpha-arena/examples/golden-cross/spy" }

  before { create(:arena_backtest, :example, example_symbol: "SPY") }

  it "sends a visitor to sign up, then back to the strategy", :aggregate_failures do
    get new_arena_follow_path(params)
    expect(response).to redirect_to(new_user_registration_path)
    expect(flash[:notice]).to include("Create a free account to get these emails")

    post user_session_path, params: { user: { email: user.email, password: user.password } }
    expect(response).to redirect_to(test_path)
  end

  it "keeps a visitor of the French page in French" do
    get new_arena_follow_path(params.merge(locale: :fr))
    expect(flash[:notice]).to include("Créez un compte gratuit")

    post user_session_path, params: { user: { email: user.email, password: user.password } }
    expect(response).to redirect_to("/fr#{test_path}")
  end

  it "refuses to start emails for a visitor" do
    expect { post arena_follows_path(params) }.not_to change(Arena::Follow, :count)
  end

  context "with a signed-in user" do
    before { sign_in user }

    it "starts the emails, and doesn't start them twice", :aggregate_failures do
      2.times do
        post arena_follows_path(params)
        expect(response).to redirect_to(test_path)
        expect(flash[:notice]).to include("We'll email you")
      end

      expect(user.arena_follows.sole).to have_attributes(example_key: "golden_cross", example_symbol: "SPY")
      expect(user.reload.activated_at).to be_present
    end

    it "answers a French page in French", :aggregate_failures do
      post arena_follows_path(params.merge(locale: :fr))
      expect(response).to redirect_to("/fr#{test_path}")
      expect(flash[:notice]).to start_with("C'est fait.")

      delete arena_follow_path(id: user.arena_follows.sole, locale: :fr), headers: { "Referer" => "http://www.example.com/fr#{test_path}" }
      expect(response).to redirect_to("http://www.example.com/fr#{test_path}")
      expect(flash[:notice]).to eq("Vous ne recevrez plus ces e-mails.")
    end

    it "says which emails are paused once the user is back on the free plan", :aggregate_failures do
      create(:arena_backtest, :example, example_key: "breakout", example_symbol: "SPY")
      user.update!(plan: :pro)
      %w[golden_cross breakout].each { |key| create(:arena_follow, user: user, example_key: key) }
      user.update!(plan: :free)

      get indicator_alerts_path
      expect(response.body.scan("Emails paused: the free plan covers 1 strategy.").size).to eq(1)
      get "/alpha-arena/examples/breakout/spy"
      expect(response.body).to include("Emails paused")
      get test_path
      expect(response.body).to include("We email you when it buys or sells.")
    end

    it "keeps the free plan to one strategy", :aggregate_failures do
      create(:arena_backtest, :example, example_key: "breakout", example_symbol: "SPY")
      create(:arena_follow, user: user, example_key: "breakout")
      post arena_follows_path(params)

      expect(flash[:alert]).to start_with("The free plan covers 1 strategy at a time.")
      expect(user.arena_follows.count).to eq(1)
    end

    it "doesn't know a strategy without a test", :aggregate_failures do
      [{ strategy: "nope", asset: "SPY" }, { strategy: "golden_cross", asset: "ABNB" }, { strategy: "breakout", asset: "QQQ" }].each do |unknown|
        post arena_follows_path(unknown)
        expect(response).to have_http_status(:not_found)
      end
    end

    it "leaves another user's emails alone", :aggregate_failures do
      delete arena_follow_path(id: theirs = create(:arena_follow))

      expect(response).to have_http_status(:not_found)
      expect(theirs.reload).to be_present
    end

    it "stops the user's own", :aggregate_failures do
      delete arena_follow_path(id: create(:arena_follow, user: user))
      expect(response).to redirect_to(indicator_alerts_path)
      expect(user.arena_follows).to be_empty
    end
  end
end
