# frozen_string_literal: true

require "rails_helper"

# 05-typography.css gives every title its size and weight.
RSpec.describe "Titles" do
  let(:titles) { Rails.root.glob("app/views/**/*.erb").flat_map { it.read.scan(/<h[1-3][^>]*>/) } }

  it "take their size and weight from their level, not from a class", :aggregate_failures do
    expect(titles.size).to be > 150
    expect(titles.grep(/\b(?:text-(?:2xs|xs|sm|base|lg|\d?xl)|font-\w+)\b/)).to eq([])
  end
end
