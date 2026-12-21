# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A stranger buying Pro through the Alpha Arena" do
  include ActiveJob::TestHelper

  let(:email) { "stranger@example.com" }
  let(:password) { "password123" }
  let(:user) { User.find_by!(email: email) }

  before do
    driven_by(:rack_test)
    dates = (Date.new(2024, 3, 1)..Date.new(2025, 3, 28)).select(&:on_weekday?)
    [*create_list(:stock, 5), create(:etf, symbol: "SPY")].each do |asset|
      seed_asset_values(asset, dates) { |_date, i| { open: 100 + i, close: 100 + i } }
    end
    allow(Stripe::Checkout::Session).to receive(:create) { |args| double(url: args.fetch(:success_url)) }
  end

  def write_strategy
    visit alpha_arena_path
    click_link I18n.t("arena.cta.try"), match: :first
    expect(page).to have_text("includes 3 backtests a day")
    find("[name='config[buy][1][threshold]']").set(41)
    fill_in I18n.t("arena.backtests.form.starts_on"), with: Date.new(2025, 2, 24)
    fill_in I18n.t("arena.backtests.form.ends_on"), with: Date.new(2025, 3, 28)
    click_button I18n.t("arena.backtests.form.submit")
  end

  def sign_up
    expect(page).to have_text(I18n.t("gates.arena_backtest_signup"))
    fill_in "user_email", with: email
    fill_in "user_password", with: password
    fill_in "user_password_confirmation", with: password
    perform_enqueued_jobs { click_button I18n.t("devise.registrations.new.sign_up_button") }
  end

  def confirm_from_the_email
    link = Capybara.string(ActionMailer::Base.deliveries.last.body.decoded).find("a[href*='confirmation_token']")[:href]
    visit URI(link).request_uri
    fill_in "user_email", with: email
    fill_in "user_password", with: password
    click_button I18n.t("devise.sessions.new.sign_in_button")
  end

  def run_backtest
    expect(page).to have_current_path(new_arena_backtest_path, ignore_query: true)
    expect(find("[name='config[buy][1][threshold]']").value).to eq("41")
    click_button I18n.t("arena.backtests.form.submit")
    expect(page).to have_text(I18n.t("arena.backtests.show.running"))
    perform_enqueued_jobs
    visit current_path
    expect(page).to have_text("$100,000 became")
  end

  def start_agent(name)
    fill_in I18n.t("arena.agents.form.name"), with: name
    click_button I18n.t("arena.agents.form.submit")
    expect(page).to have_text(I18n.t("arena.agents.flash.created_private"))
  end

  def subscribe
    click_button I18n.t("subscriptions.new.subscribe")
    expect(Stripe::Checkout::Session).to have_received(:create).with(hash_including(client_reference_id: user.id.to_s))
    paid = { client_reference_id: user.id.to_s, customer: "cus_1", subscription: "sub_1", amount_total: 900, currency: "usd" }
    Billing::SubscriptionHandlerService.call(
      Stripe::Event.construct_from(id: "evt_1", type: "checkout.session.completed", created: Time.current.to_i,
                                   data: { object: paid })
    )
  end

  it "goes from a strategy written as a guest to a second live agent" do
    write_strategy
    sign_up
    confirm_from_the_email
    run_backtest

    click_link I18n.t("arena.backtests.show.enter_arena")
    start_agent("First of mine")

    visit arena_agents_path
    click_link I18n.t("gates.upgrade_link"), match: :first
    expect(page).to have_current_path(new_subscription_path)
    subscribe

    visit arena_agents_path
    click_link I18n.t("arena.agents.index.new")
    start_agent("Second of mine")
    expect(user.arena_agents.pluck(:name)).to contain_exactly("First of mine", "Second of mine")
  end
end
