# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArenaHelper do
  describe "#arena_pct" do
    it "signs gains and losses, and leaves a value that rounds to zero unsigned" do
      expect([1.234, -1.236, -0.001, 0.004, nil].map { |value| helper.arena_pct(value) })
        .to eq(["+1.23%", "-1.24%", "0.00%", "0.00%", "—"])
    end
  end

  describe "#arena_points" do
    it "reads as percentage points" do
      expect(helper.arena_points(BigDecimal("3.4196"))).to eq("+3.42 pts")
    end
  end

  describe "#arena_counted" do
    it "agrees with the count and separates its thousands, in each language" do
      key = "arena.backtests.summary.trades"

      expect([1, 5290].map { |count| helper.arena_counted(key, count) }).to eq(["1 trade", "5,290 trades"])
      expect(I18n.with_locale(:fr) { helper.arena_counted(key, 5290) }).to eq("5\u202F290 transactions")
    end
  end

  describe "#arena_quantity" do
    it "separates thousands and drops the zeros that say nothing" do
      expect([BigDecimal("143827.05914"), BigDecimal("0.3400")].map { |shares| helper.arena_quantity(shares) })
        .to eq(["143,827.0591", "0.34"])
    end
  end

  describe "#arena_return_class" do
    it "colours what the reader sees, so a value shown as zero has no colour" do
      expect([1, -1, -0.001, nil].map { |value| helper.arena_return_class(value) })
        .to eq(["text-success", "text-error", "", ""])
    end
  end
end
