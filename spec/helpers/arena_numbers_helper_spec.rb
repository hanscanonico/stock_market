# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArenaNumbersHelper do
  def french(&) = I18n.with_locale(:fr, &).tr("\u202F\u00A0", " ")

  describe "#arena_pct" do
    it "signs gains and losses, and leaves a value that rounds to zero unsigned" do
      expect([1.234, -1.236, -0.001, 0.004, nil].map { |value| helper.arena_pct(value) })
        .to eq(["+1.23%", "-1.24%", "0.00%", "0.00%", "—"])
    end

    it "separates thousands, the way of each language", :aggregate_failures do
      expect(helper.arena_pct(5283.27)).to eq("+5,283.27%")
      expect(french { helper.arena_pct(-5283.27) }).to eq("-5 283,27 %")
    end
  end

  describe "#arena_money" do
    it "puts the sign first and the dollar on its side, in each language", :aggregate_failures do
      expect([1250.4, -3, nil].map { |value| helper.arena_money(value) }).to eq(["$1,250", "-$3", "—"])
      expect(french { helper.arena_money(-1250.4, precision: 2) }).to eq("-1 250,40 $")
    end

    it "never lets a line break inside an amount" do
      expect(I18n.with_locale(:fr) { [helper.arena_money(1250), helper.arena_share(50), helper.arena_points(1)] })
        .to eq(["1\u202F250\u00A0$", "50\u00A0%", "+1,00\u00A0pts"])
    end
  end

  describe "#arena_price" do
    it "keeps the currency of the asset, with more decimals under one unit", :aggregate_failures do
      expect([[22_214.8, "HKD"], [0.2145, "USD"], [nil, "USD"]].map { |price| helper.arena_price(*price) })
        .to eq(["HK$22,214.80", "$0.2145", "—"])
      expect(french { helper.arena_price(520.55, "GBP") }).to eq("520,55 £")
    end
  end

  describe "#arena_points" do
    it "reads as percentage points", :aggregate_failures do
      expect(helper.arena_points(BigDecimal("3.4196"))).to eq("+3.42 pts")
      expect(french { helper.arena_points(-0.5) }).to eq("-0,50 pts")
    end
  end

  describe "#arena_counted" do
    it "agrees with the count and separates its thousands, in each language" do
      key = "arena.backtests.summary.trades"

      expect([1, 5290].map { |count| helper.arena_counted(key, count) }).to eq(["1 trade", "5,290 trades"])
      expect(french { [0, 5290].map { |count| helper.arena_counted(key, count) }.to_sentence })
        .to eq("0 transaction et 5 290 transactions")
    end
  end

  describe "#arena_quantity" do
    it "separates thousands and drops the zeros that say nothing", :aggregate_failures do
      expect([BigDecimal("143827.05914"), BigDecimal("0.3400")].map { |shares| helper.arena_quantity(shares) })
        .to eq(["143,827.0591", "0.34"])
      expect(french { helper.arena_quantity(BigDecimal("143827.05914")) }).to eq("143 827,0591")
    end
  end

  it "writes a price without its currency, with four digits for one under a cent", :aggregate_failures do
    expect(%w[1234.5 341.5438 0.34 0.00315733].map { |price| helper.arena_bare_price(BigDecimal(price)) })
      .to eq(%w[1,234.5 341.5438 0.34 0.003157])
    expect(french { helper.arena_bare_price(BigDecimal("0.00315733")) }).to eq("0,003157")
  end
end
