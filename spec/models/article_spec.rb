# frozen_string_literal: true

require "rails_helper"

RSpec.describe Article do
  let(:locales) { I18n.available_locales.map(&:to_s) }
  let(:defined_symbols) { Asset.all_defined_symbols.pluck(:symbol).to_set }

  def source(article, locale)
    Rails.root.join("app/views/articles/#{locale}/_#{article.id}.html.erb").read
  end

  describe "the registry in config/articles.yml" do
    it "files every article under a known category" do
      expect(described_class.all.map(&:category) - Article::CATEGORIES).to be_empty
    end

    it "gives every article a slug in every locale" do
      expect(described_class.all.reject { |article| article.slugs.keys.sort == locales.sort }.map(&:id)).to be_empty
    end

    it "never lets two articles share a slug" do
      owners = described_class.all.flat_map { |article| article.slugs.values.uniq.map { |slug| [slug, article.id] } }

      expect(owners.group_by(&:first).select { |_slug, pairs| pairs.size > 1 }.keys).to be_empty
    end

    it "keeps slugs URL-safe" do
      expect(described_class.all.flat_map { |article| article.slugs.values }).to all(match(/\A[a-z0-9]+(-[a-z0-9]+)*\z/))
    end

    it "points related articles at other existing articles" do
      isolated = described_class.all.select { |article| article.related.empty? || article.related.include?(article) }

      expect(isolated.map(&:id)).to be_empty
    end

    it "lists only instruments the app defines" do
      symbols = described_class.all.flat_map(&:instrument_symbols)

      expect(symbols.reject { |symbol| defined_symbols.include?(symbol) }).to be_empty
    end

    it "gives every article a share picture that exists in every locale" do
      cards = described_class.all.map(&:share_card).uniq.product(locales).map { |card, locale| "share/#{card}-#{locale}.png" }

      expect(cards.reject { |card| Rails.public_path.join(card).exist? }).to be_empty
    end

    it "never dates an update before publication" do
      expect(described_class.all.select { |article| article.updated_on < article.published_on }.map(&:id)).to be_empty
    end
  end

  describe "search snippets" do
    it "keeps titles short enough to show in full beside the site name" do
      described_class.all.product(locales).each do |article, locale|
        expect(article.title(locale).length).to be <= 60, "#{article.id} [#{locale}] title"
      end
    end

    it "keeps meta descriptions between 100 and 160 characters" do
      described_class.all.product(locales).each do |article, locale|
        expect(article.description(locale).length).to be_between(100, 160), "#{article.id} [#{locale}] description"
      end
    end

    it "gives every article a headline in every locale" do
      described_class.all.product(locales).each do |article, locale|
        expect(I18n.exists?("articles.entries.#{article.id}.headline", locale)).to be(true), "#{article.id} [#{locale}]"
      end
    end
  end

  describe "body partials" do
    it "exist for every article in every locale" do
      described_class.all.product(locales).each do |article, locale|
        expect(Rails.root.join("app/views/articles/#{locale}/_#{article.id}.html.erb")).to exist
      end
    end

    it "hold a substantial article, not a stub" do
      described_class.all.product(locales).each do |article, locale|
        expect(article.reading_minutes(locale)).to be >= 4, "#{article.id} [#{locale}]"
      end
    end

    it "leave the h1 to the page template" do
      described_class.all.product(locales).each do |article, locale|
        expect(source(article, locale)).not_to include("<h1"), "#{article.id} [#{locale}]"
      end
    end

    it "link only to articles that exist" do
      ids = described_class.all.to_set(&:id)
      described_class.all.product(locales).each do |article, locale|
        linked = source(article, locale).scan(/link_to_article\s*\(?\s*"([^"]+)"/).flatten

        expect(linked.reject { |id| ids.include?(id) }).to be_empty, "#{article.id} [#{locale}]"
      end
    end

    it "link only to instruments the app defines" do
      described_class.all.product(locales).each do |article, locale|
        linked = source(article, locale).scan(/(?:link_to_instrument|link_to_simulation\s*\(?\s*"(?:[^"\\]|\\.)*",|instrument_path)\s*\(?\s*"([^"]+)"|
                                               compare_with:\s*"([^"]+)"/x).flatten.compact

        expect(linked.reject { |symbol| defined_symbols.include?(symbol) }).to be_empty, "#{article.id} [#{locale}]"
      end
    end

    it "feed live tables only with instruments the app defines" do
      described_class.all.product(locales).each do |article, locale|
        calls = source(article, locale).scan(/article_(?:trailing_returns|calendar_returns|dca_scenarios|plan|missed_best_days|
                                               drawdowns|snapshot)\s*\(?\s*((?:"[^"]+",?\s*)+)/x).flatten
        symbols = calls.flat_map { |args| args.scan(/"([^"]+)"/).flatten }

        expect(symbols.reject { |symbol| defined_symbols.include?(symbol) }).to be_empty, "#{article.id} [#{locale}]"
      end
    end
  end

  describe ".for_slug" do
    it "finds an article by its slug in any locale" do
      expect(described_class.for_slug("how-to-invest-in-stocks")).to eq(described_class.for_slug("investir-en-bourse"))
    end

    it "returns nil for an unknown slug" do
      expect(described_class.for_slug("no-such-article")).to be_nil
    end
  end

  describe "#path and #url" do
    let(:article) { described_class.find("how-to-invest-in-stocks") }

    it "keeps English unprefixed and prefixes French with its own slug" do
      expect(article.path(:en)).to eq("/articles/how-to-invest-in-stocks")
      expect(article.path(:fr)).to eq("/fr/articles/investir-en-bourse")
    end

    it "pairs both languages as hreflang alternates with English as the default" do
      expect(article.alternate_urls).to eq(
        "en" => "https://vantage-ledger.com/articles/how-to-invest-in-stocks",
        "fr" => "https://vantage-ledger.com/fr/articles/investir-en-bourse",
        "x-default" => "https://vantage-ledger.com/articles/how-to-invest-in-stocks"
      )
    end
  end

  describe "#reading_minutes" do
    it "estimates reading time from the words of the body, ignoring ERB" do
      article = described_class.find("sp-500-historical-returns")
      words = ActionView::Base.full_sanitizer.sanitize(source(article, "en").gsub(/<%.*?%>/m, " ")).split.size

      expect(article.reading_minutes(:en)).to eq((words / 230.0).ceil)
    end
  end

  describe "#updated_on" do
    include ActiveSupport::Testing::TimeHelpers

    let(:article) do
      described_class.new(id: "yearly", category: "market_history", slugs: { en: "yearly", fr: "annuel" },
                          published_on: Date.new(2026, 3, 1), updated_on: Date.new(2026, 6, 1),
                          year_end_returns: { "^TEST": [1] })
    end
    let(:index) { create(:index, symbol: "^TEST") }

    it "keeps the registry's date while the closes give no year after it" do
      travel_to Time.zone.local(2027, 1, 2, 9)
      seed_december_closes(index, 2024..2025, rate: 10)

      expect(article.updated_on).to eq(Date.new(2026, 6, 1))
    end

    it "moves to the end of the year the sentences reach" do
      travel_to Time.zone.local(2027, 1, 2, 9)
      seed_december_closes(index, 2025..2026, rate: 10)

      expect(article.updated_on).to eq(Date.new(2026, 12, 31))
    end

    context "with the year's last session before December 31" do
      it "never dates the update after today" do
        travel_to Time.zone.local(2028, 12, 29, 23)
        seed_asset_values(index, [Date.new(2027, 12, 31), Date.new(2028, 12, 29)])

        expect(article.updated_on).to eq(Date.new(2028, 12, 29))
      end
    end
  end
end
