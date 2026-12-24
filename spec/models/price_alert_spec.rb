# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceAlert do
  def price_now(current)
    instance_double(LiveQuotes::InstrumentPrice, price: current, date: Date.current, moving?: true, seen_lately?: true, low_and_high: nil)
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
    nil => "Price must be a number", 0 => "Price must be above zero", -5 => "Price must be above zero",
    10**12 => "Price is too large"
  }.each do |price, message|
    it "refuses #{price.inspect}" do
      expect(armed(price, from: 100).tap(&:valid?).errors.full_messages.sole).to start_with(message)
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
