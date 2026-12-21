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

  describe "#arena_return_class" do
    it "colours what the reader sees, so a value shown as zero has no colour" do
      expect([1, -1, -0.001, nil].map { |value| helper.arena_return_class(value) })
        .to eq(["text-success", "text-error", "", ""])
    end
  end
end
