# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::ConditionEvaluationService do
  let(:asset) { create(:stock) }
  let(:latest_date) { Date.current }

  def seed_closes(closes, on: asset)
    closes.each_with_index do |close, i|
      create(:stock_value, asset: on, date: latest_date - (closes.size - 1 - i).days, base_price: close)
    end
  end

  def wavy_closes(count)
    Array.new(count) { |i| 100 + (10 * Math.sin(i / 3.0)) + i }
  end

  def condition(**attrs)
    ScreenerCriteria.new({ indicator_kind: "price", output: "value", comparator: "crosses_above",
                           threshold: 70 }.merge(attrs))
  end

  def answer_for(criteria, on: asset)
    described_class.answers([[criteria, on]]).fetch([criteria, on])
  end

  describe ".answers" do
    context "with a crossing on the evaluated bar" do
      before { seed_closes([60, 65, 75]) }

      it "holds, on the latest stored bar, with the subject's value there" do
        answer = answer_for(condition)

        expect(answer).to be_holds
        expect(answer.bar_date).to eq(latest_date)
        expect(answer.value).to eq(75.0)
      end
    end

    context "with a crossing two bars ago" do
      before { seed_closes([60, 75, 80]) }

      it "doesn't hold" do
        answer = answer_for(condition)

        expect(answer.state).to eq(:does_not_hold)
        expect(answer.value).to eq(80.0)
      end
    end

    context "with a level condition" do
      before { seed_closes([60, 75]) }

      it "holds while the subject stays on the right side" do
        expect(answer_for(condition(comparator: "is_above"))).to be_holds
      end
    end

    context "with a close above every high of the 20 days before" do
      let(:breakout) do
        condition(threshold: nil, compare_kind: "donchian_channels", compare_period: 20, compare_output: "upper")
      end

      it "crosses above the channel on that day alone" do
        seed_closes([*Array.new(25, 100), 110, 130])
        states = [latest_date - 2, latest_date - 1, latest_date].map do |day|
          described_class.answers([[breakout, asset]], as_of: day).values.first.state
        end

        expect(states).to eq(%i[does_not_hold holds does_not_hold])
      end

      it "still gives the channel of the day itself against a number" do
        seed_closes([*Array.new(25, 100), 110])
        highest = condition(indicator_kind: "donchian_channels", period: 20, output: "upper", comparator: "is_above", threshold: 1)

        expect(answer_for(highest).value).to eq(asset.asset_values.maximum(:high))
      end
    end

    context "with a compare series that has no value on the evaluated bar" do
      before { seed_closes(wavy_closes(30)) }

      it "can't tell" do
        criteria = condition(threshold: nil, compare_kind: "sma", compare_period: 50, compare_output: "value")

        expect(answer_for(criteria)).to be_cant_tell
      end
    end

    context "with an indicator that loses its value once the price stops moving" do
      before { seed_closes([*wavy_closes(30), *Array.new(20, 100)]) }

      it "can't tell, rather than answer with the last value it had" do
        answer = answer_for(condition(indicator_kind: "cci", period: 20, comparator: "is_above", threshold: -1000))

        expect(answer).to have_attributes(cant_tell?: true, bar_date: latest_date, value: nil)
      end
    end

    context "with a single stored bar and a crossing condition" do
      before { seed_closes([75]) }

      it "can't tell" do
        expect(answer_for(condition)).to be_cant_tell
      end
    end

    context "without stored bars" do
      it "can't tell" do
        answer = answer_for(condition)

        expect(answer).to be_cant_tell
        expect(answer.bar_date).to be_nil
      end
    end

    context "with an indicator that fails to compute" do
      before { seed_closes([60, 75]) }

      it "can't tell for that condition, reports it, and still answers the others" do
        broken = condition(indicator_kind: "no_such_indicator")
        healthy = condition
        allow(Rails.logger).to receive(:error)

        answers = described_class.answers([[broken, asset], [healthy, asset]])

        expect(answers.fetch([broken, asset])).to be_cant_tell
        expect(answers.fetch([healthy, asset])).to be_holds
        expect(Rails.logger).to have_received(:error).with(/#{asset.symbol}.*no_such_indicator/)
      end
    end

    context "with a condition that can't size its window" do
      let(:other) { create(:stock) }
      let(:lonely) { create(:stock) }
      let(:broken) { condition(indicator_kind: "sma", period: 3, comparator: "is_above", threshold: 0) }
      let(:healthy) { condition(indicator_kind: "ema", period: 10, comparator: "is_above", threshold: 100) }
      let(:pairs) { [[broken, asset], [healthy, asset], [healthy, other], [broken, lonely]] }

      before do
        [asset, other, lonely].each { |stock| seed_closes(wavy_closes(30), on: stock) }
        allow(IndicatorConfig::REGISTRY.fetch(:sma)).to receive(:rows_needed).and_raise(NoMethodError, "broken")
        allow(Rails.logger).to receive(:error)
      end

      it "can't tell for it on each asset, and answers the others as they answer alone" do
        alone = described_class.answers([[healthy, asset], [healthy, other]])

        answers = described_class.answers(pairs)

        expect(answers.values_at([broken, asset], [broken, lonely])).to all(be_cant_tell)
        expect(answers.values_at([healthy, asset], [healthy, other])).to eq(alone.values)
      end

      it "reports it once per asset" do
        described_class.answers(pairs)

        expect(Rails.logger).to have_received(:error).with(/sma.*broken/).twice
        expect(Rails.logger).to have_received(:error).with(/#{asset.symbol} sma/).once
      end

      it "loads the others' bars in the window they need alone" do
        allow(Assets::Value).to receive(:trailing_by_asset).and_call_original

        described_class.answers(pairs)

        expect(Assets::Value).to have_received(:trailing_by_asset)
          .with(contain_exactly(asset.id, other.id), described_class.window_for(Indicators::IndicatorSpec.left(healthy)),
                as_of: nil)
      end
    end

    context "with a condition whose settings can't be read" do
      let(:broken) { condition }

      before do
        seed_closes([60, 75])
        allow(broken).to receive(:params).and_raise(NoMethodError, "unreadable")
        allow(Rails.logger).to receive(:error)
      end

      it "can't tell for it, reports it once, and still answers the others" do
        healthy = condition

        answers = described_class.answers([[broken, asset], [healthy, asset]])

        expect(answers.fetch([broken, asset])).to be_cant_tell
        expect(answers.fetch([healthy, asset])).to be_holds
        expect(Rails.logger).to have_received(:error).with(/#{asset.symbol}.*unreadable/).once
      end
    end

    context "with a comparator that no longer exists" do
      before { seed_closes([60, 75]) }

      it "can't tell and reports it" do
        allow(Rails.logger).to receive(:error)

        expect(answer_for(condition(comparator: "retired_comparator"))).to be_cant_tell
        expect(Rails.logger).to have_received(:error).with(/#{asset.symbol} retired_comparator/)
      end
    end

    context "with a series evaluated next to one that needs the full window" do
      before { seed_closes(wavy_closes(80)) }

      it "gives the series the value it has on its own" do
        ema = condition(indicator_kind: "ema", period: 10, comparator: "is_above", threshold: 0)
        with_tema = condition(indicator_kind: "ema", period: 10, comparator: "is_above", threshold: nil,
                              compare_kind: "tema", compare_period: 20, compare_output: "value")
        alone = described_class.answers([[ema, asset]]).fetch([ema, asset])

        together = described_class.answers([[ema, asset], [with_tema, asset]])

        expect(together.fetch([ema, asset]).value).to eq(alone.value)
        expect(together.fetch([with_tema, asset]).value).to eq(alone.value)
      end
    end

    context "with several assets" do
      let(:other) { create(:stock) }

      before do
        seed_closes([60, 75])
        create(:stock_value, asset: other, date: latest_date - 3.days, base_price: 60)
        create(:stock_value, asset: other, date: latest_date - 2.days, base_price: 80)
      end

      it "tests each asset on its own latest bar" do
        criteria = condition

        answers = described_class.answers([[criteria, asset], [criteria, other]])

        expect(answers.fetch([criteria, asset]).bar_date).to eq(latest_date)
        expect(answers.fetch([criteria, other]).bar_date).to eq(latest_date - 2.days)
        expect(answers.values).to all(be_holds)
      end

      it "loads every asset's bars in one query" do
        criteria = condition

        expect(count_queries { described_class.answers([[criteria, asset], [criteria, other]]) }).to eq(1)
      end
    end
  end

  describe ".readings" do
    let(:sma) { Indicators::IndicatorSpec.new(kind: "sma", period: 3, params: {}, output: "value") }
    let(:sma50) { Indicators::IndicatorSpec.new(kind: "sma", period: 50, params: {}, output: "value") }

    before { seed_closes([10, 20, 30, 40]) }

    it "reads each series on the evaluated bar" do
      readings = described_class.readings([[sma, asset], [sma50, asset]])

      expect(readings.fetch([sma, asset])).to have_attributes(bar_date: latest_date, value: 30.0)
      expect(readings.fetch([sma50, asset])).to have_attributes(bar_date: latest_date, value: nil)
    end

    it "reads what a condition on the same series is tested against" do
      criteria = condition(indicator_kind: "sma", period: 3, comparator: "is_above", threshold: 0)

      answer = described_class.answers([[criteria, asset]]).fetch([criteria, asset])

      expect(described_class.readings([[sma, asset]]).fetch([sma, asset]).value).to eq(answer.value)
    end
  end
end
