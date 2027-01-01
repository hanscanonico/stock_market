# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The picture of a shared page" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    driven_by(:rack_test)
    travel_to(Date.new(2026, 12, 22))
    %w[NVDA AMD].each { |symbol| seed_closes(create(:stock, symbol: symbol), from: Date.new(2025, 1, 2), to: Date.new(2026, 12, 21)) }
  end

  %w[/instruments/NVDA /fr/compare/nvda-vs-amd].each do |address|
    it "is what a link checker finds on #{address}", :aggregate_failures do
      visit address
      picture = find("meta[property='og:image']", visible: :all)[:content]

      visit picture.delete_prefix(SeoHelper::SITE_URL)

      expect(page.response_headers["Content-Type"]).to eq("image/png")
      expect(page.body.byteslice(16, 8).unpack("N2")).to eq([1200, 630])
    end
  end
end
