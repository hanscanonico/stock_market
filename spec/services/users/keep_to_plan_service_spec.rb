# frozen_string_literal: true

require "rails_helper"

RSpec.describe Users::KeepToPlanService do
  let(:user) { create(:user, :pro) }
  let(:stock) { create(:stock, current_price: 100, current_price_date: Date.current) }
  let!(:oldest) { create(:price_alert, user: user, created_at: 3.days.ago) }
  let!(:newer) { create(:indicator_alert, user: user, created_at: 2.days.ago) }
  let!(:newest) { create(:price_alert, user: user, asset: stock, created_at: 1.day.ago) }

  def on = [oldest, newer, newest].select { |alert| alert.reload.active? }

  it "pauses nothing while Pro lasts", :aggregate_failures do
    expect(described_class.call(user)).to be_empty
    expect(on).to eq([oldest, newer, newest])
  end

  it "pauses nothing during the free trial of Pro" do
    user.update!(plan: :free, pro_trial_ends_at: 1.day.from_now)

    expect(described_class.call(user)).to be_empty
  end

  context "with Pro ended" do
    before { user.update!(plan: :free) }

    it "pauses all but the oldest alert, of both kinds together, and says which", :aggregate_failures do
      expect(described_class.call(user)).to eq([newer, newest])
      expect(on).to eq([oldest])
      expect([oldest, newer, newest].map(&:paused_by_plan)).to eq([false, true, true])
    end

    it "has nothing to pause the second time", :aggregate_failures do
      described_class.call(user)

      expect(described_class.call(user)).to be_empty
      expect(on).to eq([oldest])
    end

    it "keeps on the one that its user turned on instead" do
      described_class.call(user)
      oldest.update_columns(active: false)
      newest.update_columns(active: true, paused_by_plan: false)
      described_class.call(user)

      expect(on).to eq([newest])
    end

    it "gives the place of an alert that can't go off any more to the next one" do
      oldest.asset.update_columns(symbol: "GONE-2020", current_price_date: 2.years.ago)

      expect(described_class.call(user)).to eq([newest])
    end

    it "reads the alerts under their own locks, as one may be going off just then" do
      reads = []
      keep = ->(*, event) { reads << event[:sql][/FROM "(\w+)".*FOR UPDATE/, 1] }
      ActiveSupport::Notifications.subscribed(keep, "sql.active_record") { described_class.call(user) }

      expect(reads.compact.uniq).to eq(%w[users indicator_alerts price_alerts])
    end

    it "leaves the alerts of others alone" do
      other = create(:price_alert, created_at: 1.year.ago)
      described_class.call(user)

      expect(other.reload).to be_active
    end
  end

  context "with Pro back" do
    let!(:by_hand) { create(:indicator_alert, :inactive, user: user) }

    before do
      user.update!(plan: :free)
      described_class.call(user)
      user.update!(plan: :pro)
    end

    it "turns on again what its end had paused, and not what the user had", :aggregate_failures do
      expect(described_class.call(user)).to be_empty
      expect(on).to eq([oldest, newer, newest])
      expect([newer, newest].map(&:paused_by_plan)).to all(be(false))
      expect(by_hand.reload).not_to be_active
    end

    it "waits from now on the way it did, so a price passed meanwhile is told at the next close", :aggregate_failures do
      stock.update_columns(current_price: newest.price + 10)
      described_class.call(user)
      expect(newest.reload).to have_attributes(active: true, direction: "rise", armed_at: be_within(1.minute).of(Time.current))
      expect(PriceAlerts::CheckService.call).to be_empty

      stock.update_columns(current_price_date: Date.current + 1)
      expect(PriceAlerts::CheckService.call).to eq([newest])
    end
  end

  it "pauses the Arena agents beyond the free limit too, and says which with the alerts", :aggregate_failures do
    _oldest, agent = create_list(:arena_agent, 2, :private_agent, user: user)
    expect(described_class.call(user)).to be_empty

    user.update!(plan: :free)
    expect(described_class.call(user).last).to eq(agent)
  end
end
