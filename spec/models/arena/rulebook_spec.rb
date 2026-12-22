# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Rulebook do
  let(:oversold) { { "indicator_kind" => "rsi", "period" => "14", "comparator" => "is_below", "threshold" => "35" } }
  let(:recovered) { oversold.merge("comparator" => "is_above", "threshold" => "55") }
  let(:blank_row) { { "indicator_kind" => "", "comparator" => "is_above", "threshold" => "" } }

  def errors_for(fields)
    described_class.build(fields).tap(&:validate).errors.full_messages
  end

  it "reads a submitted form, dropping the rows left empty" do
    book = described_class.build("category" => "stock", "rank_by" => "weakest",
                                 "buy" => { "0" => oversold, "1" => blank_row }, "sell" => { "0" => recovered })

    expect(book).to be_valid
    expect(book.to_config).to eq(
      "category" => "stock", "rank_by" => "weakest",
      "buy" => [{ "indicator_kind" => "rsi", "period" => 14, "output" => "value", "comparator" => "is_below",
                  "threshold" => 35.0 }],
      "sell" => [{ "indicator_kind" => "rsi", "period" => 14, "output" => "value", "comparator" => "is_above",
                   "threshold" => 55.0 }]
    )
  end

  it "needs a buy rule" do
    expect(errors_for("sell" => [recovered])).to eq(["Add at least one buy rule."])
  end

  it "names the rule that is wrong" do
    expect(errors_for("buy" => [oversold, oversold.merge("period" => "13")])).to eq(["Buy rule 2: Period is invalid."])
  end

  it "asks for an indicator to compare the price with, not a number" do
    price = { "indicator_kind" => "price", "comparator" => "is_above", "threshold" => "100" }

    expect(errors_for("buy" => [price])).to contain_exactly(/\ABuy rule 1: compare the price with an indicator/)
    expect(errors_for("buy" => [price.merge("compare_kind" => "price")])).to contain_exactly(/compare the price with/)
  end

  it "refuses a threshold that isn't a finite number, still saying so once it was saved" do
    %w[NaN Infinity 1e400 abc].each do |typed|
      config = described_class.build("buy" => [oversold.merge("threshold" => typed)]).to_config

      expect(errors_for(config.as_json)).to eq(["Buy rule 1: Threshold must be a number, written with a point for decimals (for example 1.5)."])
    end
  end

  it "ignores a side that isn't a list of rules" do
    expect(errors_for("buy" => oversold)).to eq(["Add at least one buy rule."])
    expect(errors_for("buy" => [oversold], "sell" => "rsi")).to be_empty
  end

  it "wants a sell rule beside a crossing, which holds for one day only" do
    crossing = oversold.merge("comparator" => "crosses_above")

    expect(errors_for("buy" => [crossing])).to contain_exactly(/Add a sell rule/)
    expect(errors_for("buy" => [crossing], "sell" => [recovered])).to be_empty
  end

  it "refuses an unknown category, and more rules than the form offers" do
    expect(errors_for("category" => "foreign_exchange", "buy" => [oversold] * 4).size).to eq(2)
  end

  it "needs as many bars as its slowest indicator" do
    slow = { "indicator_kind" => "sma", "period" => 200, "output" => "value", "comparator" => "is_above",
             "compare_kind" => "price" }

    expect(described_class.build("buy" => [oversold, slow]).rows_needed).to eq(205)
  end

  describe Arena::RuleTemplate do
    templates = described_class.all.index_by(&:key)

    templates.each do |key, template|
      it "offers a valid rulebook for #{key}" do
        expect(Arena::Rulebook.build(template.config).tap(&:validate).errors.full_messages).to be_empty
      end

      it "points #{key} to a guide" do
        expect(template.article).to be_present
      end

      it "names #{key} in both languages" do
        texts = I18n.available_locales.flat_map { |locale| I18n.with_locale(locale) { [template.name, template.pitch] } }

        expect(texts).to all(be_present)
        expect(texts.uniq).to eq(texts)
      end
    end
  end
end
