# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceAlert do
  include ActiveSupport::Testing::TimeHelpers

  def price_now(current)
    instance_double(LiveQuotes::InstrumentPrice, price: current, date: Date.current, moving?: true)
  end

  def armed(price, from:) = build(:price_alert, price: price).tap { |alert| alert.arm(price_now(from)) }

  it "waits for a rise or a fall depending on where the price is", :aggregate_failures do
    expect(armed(110, from: 100)).to be_rise.and be_valid
    expect(armed(90, from: 100)).to be_fall.and be_valid
  end

  { 100 => 100, 110 => nil }.each do |price, current|
    it "can't wait for #{price} from #{current.inspect}" do
      alert = armed(price, from: current)

      expect(alert.tap(&:valid?).errors.full_messages.sole).to start_with("Choose a price above or below the current one.")
    end
  end

  {
    nil => "Write the price as a number", 0 => "Choose a price above zero", -5 => "Choose a price above zero",
    10**12 => "This price is too large"
  }.each do |price, message|
    it "refuses #{price.inspect}" do
      expect(armed(price, from: 100).tap(&:valid?).errors.full_messages.sole).to start_with(message)
    end
  end

  describe "a change of price" do
    let(:alert) { create(:price_alert, price: 110, armed_at: 3.days.ago, scale_on: 3.days.ago, range_short_on: Date.current) }

    it "waits from now on, on today's scale", :aggregate_failures do
      freeze_time

      expect(alert.change_price("90", price_now(100))).to be(true)
      expect(alert.reload).to have_attributes(price: 90, direction: "fall", active: true, armed_at: Time.current,
                                              scale_on: Date.current, closes_from: Date.current, range_short_on: nil)
    end

    it "leaves the alert as it was if the price is the same" do
      expect { alert.change_price("110.0", price_now(120)) }.not_to(change { alert.reload.attributes })
    end

    it "keeps a paused alert paused, outside the free plan's limit", :aggregate_failures do
      alert.update_columns(active: false)
      create(:indicator_alert, user: alert.user)

      expect(alert.change_price("90", price_now(100))).to be(true)
      expect(alert.reload).to have_attributes(price: 90, direction: "fall", active: false)
    end

    it "is refused at the current price, for a paused alert too", :aggregate_failures do
      [true, false].each do |active|
        alert.update_columns(active: active)

        expect(alert.change_price("100", price_now(100))).to be(false)
        expect(alert.errors.full_messages.sole).to start_with("Choose a price above or below the current one.")
        alert.reload
      end
    end
  end

  describe "two requests at once" do
    let(:alert) { create(:price_alert, price: 110, armed_at: 2.days.ago, scale_on: 2.days.ago) }
    let(:other) { described_class.find(alert.id) }

    it "leave an alert that has just gone off as it is", :aggregate_failures do
      other.asset.update!(current_price: 111, current_price_date: Date.current)
      other.claim!(LiveQuotes::InstrumentPrice.new(asset: other.asset, quote: nil))

      expect(alert.change_price("120", price_now(111))).to be_nil
      expect(alert.reload).to be_reached.and have_attributes(price: 110, active: false)
    end

    it "switch the alert on again towards the price just changed" do
      other.update_columns(active: false)
      alert.reload
      other.change_price("120", price_now(115))
      alert.resume(price_now(115))

      expect(other.reload).to have_attributes(price: 120, direction: "rise", active: true)
    end
  end

  describe "the limit of the free plan" do
    let(:user) { create(:user) }

    it "counts both kinds of alert together", :aggregate_failures do
      alert = create(:price_alert, user: user)
      expect(build(:price_alert, user: user)).not_to be_valid
      expect(build(:indicator_alert, user: user)).not_to be_valid

      alert.update_columns(active: false)
      expect(build(:indicator_alert, user: user)).to be_valid
    end

    it "applies to an alert switched on again" do
      paused = create(:price_alert, user: user, active: false)
      create(:indicator_alert, user: user)
      paused.arm(price_now(100))

      expect(paused).not_to be_valid
    end
  end

  it "goes off once, even for two checks at the same time", :aggregate_failures do
    alert = create(:price_alert, armed_at: 2.days.ago, scale_on: 2.days.ago)
    alert.asset.update!(current_price: 111, current_price_date: Date.current)
    live = LiveQuotes::InstrumentPrice.new(asset: alert.asset, quote: nil)
    other = described_class.find(alert.id)

    expect(alert.claim!(live)).to be(true)
    expect(other.claim!(live)).to be(false)
  end
end
