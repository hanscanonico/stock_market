# frozen_string_literal: true

require "rails_helper"

RSpec.describe Subscriptions::PricingPage do
  let(:page) { described_class.build }

  it "says of each rule what the app grants to either plan", :aggregate_failures do
    rows = page.groups.values.flatten.index_by(&:name)

    expect(rows["active_alert_limit"]).to have_attributes(free: 1, pro: nil)
    expect(rows["saved_screener_limit"]).to have_attributes(free: 1, pro: nil)
    expect(rows["arena_agent_limit"]).to have_attributes(free: 1, pro: nil)
    expect(rows["daily_backtest_limit"]).to have_attributes(free: 10, pro: nil)
    expect(rows["daily_assistant_call_limit"]).to have_attributes(free: 50, pro: nil)
    expect(rows["notify_saved_screener"]).to have_attributes(free: false, pro: true)
  end

  it "marks what is unlimited within fair use" do
    marked = page.groups.values.flatten.select(&:fair_use).map(&:name)

    expect(marked).to eq(%w[daily_backtest_limit saved_screener_limit arena_agent_limit daily_assistant_call_limit])
  end

  it "gives the dollars at a rate of the last days alone", :aggregate_failures do
    expect(page.dollars).to eq({})

    euro = create(:foreign_exchange, symbol: "EURUSD=X", current_price: 1.1, current_price_date: Asset.stale_cutoff - 1)
    expect(page.dollars).to eq({})

    euro.update!(current_price_date: Asset.stale_cutoff)
    expect(page.dollars.transform_values(&:to_f)).to eq("monthly" => 5.5, "yearly" => 44.0)
  end

  it "has a line for each rule, in both languages" do
    names = page.groups.values.flatten.map(&:name)
    missing = names.product(I18n.available_locales).reject { |name, locale| I18n.exists?("subscriptions.new.rules.#{name}", locale) }

    expect(missing).to be_empty
  end

  it "leaves out no rule on which the plans differ" do
    free = build(:user)
    pro = build(:user, plan: :pro)
    rules = Entitlement.singleton_methods.select { |rule| Entitlement.method(rule).arity == 1 && !rule.end_with?("_cap") }

    expect(described_class::RULES.values.flatten)
      .to match_array(rules.reject { |rule| Entitlement.public_send(rule, free) == Entitlement.public_send(rule, pro) })
  end
end
