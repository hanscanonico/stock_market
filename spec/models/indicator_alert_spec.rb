# frozen_string_literal: true

require "rails_helper"

RSpec.describe IndicatorAlert do
  include ActiveSupport::Testing::TimeHelpers

  let(:user)  { create(:user) }
  let(:asset) { create(:stock) }

  def valid_attrs
    {
      user: user,
      asset: asset,
      indicator_kind: "rsi",
      period: 14,
      output: "value",
      comparator: "crosses_above",
      threshold: 70.0
    }
  end

  it_behaves_like "a threshold that fits its column", :indicator_alert

  it "is valid with valid attrs" do
    expect(build(:indicator_alert, user: user, asset: asset)).to be_valid
  end

  describe "indicator_kind validation" do
    it "rejects kinds outside the registry" do
      alert = described_class.new(valid_attrs.merge(indicator_kind: "not_an_indicator"))
      expect(alert).not_to be_valid
      expect(alert.errors[:indicator_kind]).to be_present
    end

    it "accepts alertable kinds" do
      alert = described_class.new(valid_attrs.merge(indicator_kind: "rsi"))
      alert.valid?
      expect(alert.errors[:indicator_kind]).to be_empty
    end
  end

  describe "the check during the session" do
    let(:whole_day) { "This indicator needs the whole day, so it can't be checked during the session." }

    def on(category, **) = build(:indicator_alert, asset: build(category), during_session: true, **)

    it "leaves out indicators that need the whole day, on both sides", :aggregate_failures do
      expect(build(:indicator_alert, during_session: true)).to be_valid
      expect(build(:indicator_alert, :series_comparison, during_session: true)).to be_valid

      [build(:indicator_alert, indicator_kind: "mfi", during_session: true),
       build(:indicator_alert, :series_comparison, compare_kind: "mfi", compare_period: 14, during_session: true)].each do |alert|
        expect(alert).not_to be_valid
        expect(alert.errors[:base]).to eq([whole_day])
      end
    end

    it "takes those that need the day's high and low where they come with the price", :aggregate_failures do
      %i[stock etf index crypto].each { |category| expect(on(category, indicator_kind: "cci")).to be_valid }

      euro = on(:foreign_exchange, indicator_kind: "cci")
      expect(euro).not_to be_valid
      expect(euro.errors[:base].sole).to start_with("This indicator needs the day's high and low, which we only have")
      expect(on(:foreign_exchange)).to be_valid
    end
  end

  describe "output validation" do
    it "rejects invalid output for the kind" do
      alert = described_class.new(valid_attrs.merge(output: "bogus"))
      expect(alert).not_to be_valid
      expect(alert.errors[:output]).to be_present
    end
  end

  describe "right branch exclusivity" do
    it "is invalid with both threshold and compare_kind" do
      alert = described_class.new(
        valid_attrs.merge(threshold: 70.0, compare_kind: "sma", compare_period: 50, compare_output: "value")
      )
      expect(alert).not_to be_valid
      expect(alert.errors[:base]).to be_present
    end

    it "is invalid with neither threshold nor compare_kind" do
      alert = described_class.new(valid_attrs.merge(threshold: nil, compare_kind: nil))
      expect(alert).not_to be_valid
      expect(alert.errors[:base]).to be_present
    end
  end

  describe "free quota validation" do
    it "allows up to the free limit of active alerts for free user" do
      alert = build(:indicator_alert, user: user, asset: asset)
      expect(alert).to be_valid
    end

    it "blocks a second active alert for free user" do
      create(:indicator_alert, user: user, asset: asset)
      alert = build(:indicator_alert, user: user, asset: asset)
      expect(alert).not_to be_valid
      expect(alert.errors[:base].to_s).to include("free plan")
    end

    it "allows unlimited alerts for pro user" do
      pro_user = create(:user, :pro)
      create(:indicator_alert, user: pro_user, asset: asset)
      alert = build(:indicator_alert, user: pro_user, asset: asset)
      expect(alert).to be_valid
    end
  end

  describe "#in_cooldown?" do
    let(:fired_at) { Time.zone.local(2026, 12, 14, 7, 0, 5) }

    def cooldown_at(time, cooldown_hours:, last_triggered_at: fired_at)
      travel_to(time) { described_class.new(cooldown_hours: cooldown_hours, last_triggered_at: last_triggered_at).in_cooldown? }
    end

    it "is false with no prior trigger" do
      expect(described_class.new(cooldown_hours: 24)).not_to be_in_cooldown
    end

    it "is true within the cooldown window" do
      expect(cooldown_at(fired_at + 1.hour, cooldown_hours: 24)).to be(true)
    end

    it "is false once the cooldown has expired" do
      expect(cooldown_at(fired_at + 25.hours, cooldown_hours: 24)).to be(false)
    end

    context "with a 24 h cooldown" do
      it "is over at the next day's run even if it starts seconds earlier in the day" do
        expect(cooldown_at(Time.zone.local(2026, 12, 15, 7, 0, 1), cooldown_hours: 24)).to be(false)
      end

      it "is over at the next day's on-time run after a run delayed by hours" do
        delayed = Time.zone.local(2026, 12, 14, 13, 30)
        expect(cooldown_at(Time.zone.local(2026, 12, 15, 7, 0, 1), cooldown_hours: 24, last_triggered_at: delayed))
          .to be(false)
      end

      it "holds for the rest of the day it fired on" do
        expect(cooldown_at(Time.zone.local(2026, 12, 14, 23, 59, 59), cooldown_hours: 24)).to be(true)
      end
    end

    context "with checks during the session" do
      it "counts the hours", :aggregate_failures do
        alert = described_class.new(cooldown_hours: 24, last_triggered_at: Time.zone.local(2026, 12, 14, 23, 54), during_session: true)

        travel_to(Time.zone.local(2026, 12, 15, 23, 49)) { expect(alert).to be_in_cooldown }
        travel_to(Time.zone.local(2026, 12, 15, 23, 54)) { expect(alert).not_to be_in_cooldown }
      end
    end

    context "with a cooldown of several whole days" do
      it "holds through the next day for 48 h" do
        expect(cooldown_at(Time.zone.local(2026, 12, 15, 23, 0), cooldown_hours: 48)).to be(true)
      end

      it "is over N days later at an earlier time of day" do
        [48, 72, 168].each do |hours|
          run = fired_at + (hours / 24).days - 4.seconds
          expect(cooldown_at(run, cooldown_hours: hours)).to be(false), "#{hours} h cooldown still held at #{run}"
        end
      end
    end

    context "with a cooldown that is not a whole number of days" do
      it "waits for the second day" do
        [25, 36].each do |hours|
          expect(cooldown_at(Time.zone.local(2026, 12, 15, 23, 59), cooldown_hours: hours)).to be(true)
          expect(cooldown_at(Time.zone.local(2026, 12, 16, 0, 0), cooldown_hours: hours)).to be(false)
        end
      end
    end
  end

  describe "#change" do
    let(:alert) do
      create(:indicator_alert, valid_attrs.merge(during_session: true, last_triggered_at: 1.hour.ago, last_triggered_bar_on: Date.current,
                                                 last_value: 71))
    end

    it "takes another condition, which has never gone off", :aggregate_failures do
      expect(alert.change("indicator_kind" => "atr", "period" => 20, "comparator" => "is_above", "compare_kind" => "atr",
                          "compare_period" => 50, "compare_output" => "value", "cooldown_hours" => 48)).to be(true)
      expect(alert.reload).to have_attributes(
        indicator_kind: "atr", output: "value", threshold: nil, compare_period: 50, cooldown_hours: 48, during_session: false,
        active: true, last_triggered_at: nil, last_triggered_bar_on: nil, last_value: nil
      )
    end

    it "takes a blank for nothing, as a form without JavaScript sends both sides" do
      alert.change("indicator_kind" => "rsi", "period" => "14", "output" => "value", "comparator" => "crosses_above", "threshold" => "70.0",
                   "compare_kind" => "", "compare_period" => "", "compare_output" => "")
      expect(alert.reload).to have_attributes(last_value: 71, compare_kind: nil, compare_output: nil)
    end

    it "doesn't go off at a price of the session once it is checked on closes only" do
      stale = described_class.find(alert.id)
      stale.update_columns(last_triggered_at: nil, last_triggered_bar_on: nil)
      alert.change(alert.condition)

      expect(stale.claim_trigger!(Indicators::Answer.new(state: :holds, bar_date: Date.current, value: 71))).to be(false)
    end

    it "stays in its cooldown with the same condition", :aggregate_failures do
      same = { "indicator_kind" => "rsi", "period" => "14", "output" => "value", "comparator" => "crosses_above", "threshold" => "70" }
      expect(alert.change(same.merge("cooldown_hours" => "72"))).to be(true)
      expect(alert.reload).to be_in_cooldown.and have_attributes(cooldown_hours: 72, last_value: 71)
    end

    it "keeps the alert as it was if the condition isn't one", :aggregate_failures do
      expect(alert.change("indicator_kind" => "rsi", "period" => 14, "output" => "value")).to be(false)
      expect(alert.errors).to be_of_kind(:base, :missing_right_branch)
      expect(alert.reload).to have_attributes(threshold: 70, last_value: 71)
    end

    it "doesn't go off for an answer about the condition it had", :aggregate_failures do
      stale = described_class.find(alert.id)
      alert.change("indicator_kind" => "rsi", "period" => 14, "output" => "value", "comparator" => "crosses_below", "threshold" => 30)

      expect(stale.claim_trigger!(Indicators::Answer.new(state: :holds, bar_date: Date.current, value: 71))).to be(false)
      expect(alert.reload.last_triggered_at).to be_nil
    end
  end

  describe "#claim_trigger!" do
    def answer(value, bar_date: Date.current)
      Indicators::Answer.new(state: :holds, bar_date: bar_date, value: value)
    end

    it "stamps the evaluated bar it fired on" do
      alert = create(:indicator_alert, user: user, asset: asset)
      alert.claim_trigger!(answer(72.5, bar_date: Date.new(2026, 12, 18)))
      expect(alert.reload.last_triggered_bar_on).to eq(Date.new(2026, 12, 18))
    end

    context "with the cooldown over but no new bar since the last firing" do
      it "refuses to fire again on the same bar" do
        alert = create(:indicator_alert, user: user, asset: asset, cooldown_hours: 1)
        alert.claim_trigger!(answer(72.5, bar_date: Date.new(2026, 12, 18)))
        alert.update_columns(last_triggered_at: 2.days.ago)

        expect(alert.claim_trigger!(answer(73.0, bar_date: Date.new(2026, 12, 18)))).to be(false)
        expect(alert.reload.last_value).to eq(72.5)
      end

      it "refuses to fire on an older bar" do
        alert = create(:indicator_alert, user: user, asset: asset, cooldown_hours: 1)
        alert.claim_trigger!(answer(72.5, bar_date: Date.new(2026, 12, 18)))
        alert.update_columns(last_triggered_at: 2.days.ago)

        expect(alert.claim_trigger!(answer(73.0, bar_date: Date.new(2026, 12, 17)))).to be(false)
      end

      it "fires on a later bar" do
        alert = create(:indicator_alert, user: user, asset: asset, cooldown_hours: 1)
        alert.claim_trigger!(answer(72.5, bar_date: Date.new(2026, 12, 18)))
        alert.update_columns(last_triggered_at: 2.days.ago)

        expect(alert.claim_trigger!(answer(73.0, bar_date: Date.new(2026, 12, 21)))).to be(true)
      end
    end

    it "stamps the trigger time and value and returns true" do
      alert = create(:indicator_alert, user: user, asset: asset, repeat: true)
      expect(alert.claim_trigger!(answer(72.5))).to be(true)
      expect(alert.last_triggered_at).to be_within(5.seconds).of(Time.current)
      expect(alert.last_value).to eq(72.5)
    end

    context "with a value too large for the column" do
      it "fires and stores no value" do
        alert = create(:indicator_alert, user: user, asset: asset)
        expect(alert.claim_trigger!(answer(-4e13))).to be(true)
        expect(alert.reload).to have_attributes(last_triggered_at: be_present, last_value: nil)
      end
    end

    context "with an infinite value" do
      it "fires and stores no value" do
        alert = create(:indicator_alert, user: user, asset: asset)
        expect(alert.claim_trigger!(answer(Float::INFINITY))).to be(true)
        expect(alert.reload.last_value).to be_nil
      end
    end

    it "keeps a repeating alert active" do
      alert = create(:indicator_alert, user: user, asset: asset, repeat: true)
      alert.claim_trigger!(answer(72.5))
      expect(alert.reload).to be_active
    end

    it "deactivates a one-shot alert" do
      alert = create(:indicator_alert, user: user, asset: asset, repeat: false)
      alert.claim_trigger!(answer(72.5))
      expect(alert.reload).not_to be_active
    end

    it "still claims an alert whose stored condition no longer validates" do
      alert = create(:indicator_alert, user: user, asset: asset, repeat: true)
      alert.update_columns(indicator_kind: "sma", period: 1)

      expect(alert.reload.claim_trigger!(answer(72.5))).to be(true)
      expect(alert.reload.last_value).to eq(72.5)
    end

    it "advances updated_at" do
      alert = create(:indicator_alert, user: user, asset: asset, repeat: true)
      alert.update_columns(updated_at: 1.day.ago)

      alert.claim_trigger!(answer(72.5))

      expect(alert.reload.updated_at).to be_within(5.seconds).of(Time.current)
    end

    context "when a concurrent run already claimed the alert" do
      it "returns false from a stale instance and keeps the winning claim's data" do
        alert = create(:indicator_alert, user: user, asset: asset, repeat: true)
        stale = described_class.find(alert.id)
        alert.claim_trigger!(answer(72.5))

        expect(stale.claim_trigger!(answer(99.0))).to be(false)
        expect(alert.reload.last_value).to eq(72.5)
      end

      it "refuses a later bar the same day, as one run may have read the prices before the other" do
        alert = create(:indicator_alert, user: user, asset: asset, repeat: true, cooldown_hours: 1)
        stale = described_class.find(alert.id)
        alert.claim_trigger!(answer(72.5, bar_date: Date.new(2026, 12, 17)))

        expect(stale.claim_trigger!(answer(73.0, bar_date: Date.new(2026, 12, 18)))).to be(false)
      end

      it "does not re-fire a one-shot alert the concurrent run deactivated" do
        alert = create(:indicator_alert, user: user, asset: asset, repeat: false)
        stale = described_class.find(alert.id)
        alert.claim_trigger!(answer(72.5))

        expect(stale.claim_trigger!(answer(99.0))).to be(false)
        expect(alert.reload).not_to be_active
      end
    end
  end

  describe "#crosses?" do
    it "is true for crossing comparators" do
      expect(described_class.new(comparator: "crosses_above")).to be_crosses
      expect(described_class.new(comparator: "crosses_below")).to be_crosses
    end

    it "is false for level comparators" do
      expect(described_class.new(comparator: "is_above")).not_to be_crosses
      expect(described_class.new(comparator: "is_below")).not_to be_crosses
    end
  end

  describe "#condition_met?" do
    context "with crosses_above" do
      let(:alert) { described_class.new(comparator: "crosses_above") }

      it "triggers once the left series moves from at-or-below to above" do
        expect(alert.condition_met?(prev_left: 68, curr_left: 72, prev_right: 70, curr_right: 70)).to be(true)
      end

      it "does not trigger while the left series stays above" do
        expect(alert.condition_met?(prev_left: 71, curr_left: 72, prev_right: 70, curr_right: 70)).to be(false)
      end
    end

    context "with crosses_below" do
      let(:alert) { described_class.new(comparator: "crosses_below") }

      it "triggers once the left series moves from at-or-above to below" do
        expect(alert.condition_met?(prev_left: 31, curr_left: 29, prev_right: 30, curr_right: 30)).to be(true)
      end

      it "does not trigger while the left series stays below" do
        expect(alert.condition_met?(prev_left: 29, curr_left: 28, prev_right: 30, curr_right: 30)).to be(false)
      end
    end

    context "with level comparators" do
      it "compares only the current values" do
        expect(described_class.new(comparator: "is_above").condition_met?(curr_left: 71, curr_right: 70)).to be(true)
        expect(described_class.new(comparator: "is_below").condition_met?(curr_left: 71, curr_right: 70)).to be(false)
      end
    end
  end
end
