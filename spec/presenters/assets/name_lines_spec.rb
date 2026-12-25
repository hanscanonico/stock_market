# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::NameLines do
  include described_class

  def row(symbol, name) = Data.define(:symbol, :name).new(symbol: symbol, name: name)

  it "calls the companies of a ranking as the pages of each do", :aggregate_failures do
    expect(name_lines(row("NVDA", "NVIDIA Corporation"))).to eq(name: "NVDA", detail: "NVIDIA Corporation")
    expect(name_lines(row("MC.PA", "LVMH"))).to eq(name: "LVMH", detail: "MC.PA")
  end
end
