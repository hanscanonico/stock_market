# frozen_string_literal: true

require "rails_helper"

RSpec.describe MarketStatistics do
  # The public lists that are tools, not figures. A new page belongs here or in the list.
  let(:other_pages) { %w[/instruments /articles /investment_simulations /screeners /compare /market-statistics /markets/day] }

  it "holds every public list of the app, except the tools and the Arena" do
    lists = Rails.application.routes.routes.filter_map do |route|
      path = route.path.spec.to_s.delete_suffix("(.:format)").sub("in-:currency", "in-euros")
      path.delete_prefix("(/:locale)") if route.defaults[:action] == "index" && path.start_with?("(/:locale)/")
    end.grep_v(/alpha-arena/)

    expect(lists - other_pages).to match_array(described_class::PAGES.keys)
  end

  it "holds each page once" do
    expect(described_class::PAGES.size).to eq(described_class::GROUPS.values.sum(&:size))
  end

  described_class::PAGES.each do |path, scope|
    it "names and describes #{path}, which exists, in both languages", :aggregate_failures do
      expect(Rails.application.routes.recognize_path(path)).to include(action: "index")

      I18n.available_locales.each do |locale|
        texts = I18n.with_locale(locale) { described_class.name_of(scope) + described_class.description_of(scope) }
        expect(texts).not_to match(/translation missing|%\{/i)
      end
    end
  end
end
