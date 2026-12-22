# frozen_string_literal: true

require "rails_helper"

RSpec.describe StockFallsHelper do
  before { helper.extend(ArticlesHelper) }

  it "writes a correlation with a real minus sign and never a negative zero" do
    expect([-0.316, -0.004, 0.5, nil].map { |value| helper.correlation_figure(value) }).to eq(["−0.32", "0.00", "0.50", "—"])
  end
end
