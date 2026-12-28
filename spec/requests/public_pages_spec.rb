# frozen_string_literal: true

require "rails_helper"

# Finds the pages by itself, through the routes and the sitemap: a new one is checked without being named here.
RSpec.describe "Public pages" do
  include ActiveSupport::Testing::TimeHelpers

  let(:site) { SeoHelper::SITE_URL }
  # The rankings have a page for each finished month, quarter and year: none yet in their first month.
  let(:today) { Assets::PeriodPerformersService::FIRST_MONTH + 20 }
  let(:sitemap) do
    entries = Nokogiri::XML(Sitemaps::DocumentService.call).remove_namespaces!.css("url")
    entries.to_h { |entry| [entry.at_css("loc").text, versions_named_by(entry)] }
  end

  before do
    travel_to(today.noon)
    host! URI(site).host
    https!
    { index: "^GSPC", stock: "KO", etf: "VOO" }.each do |type, symbol|
      seed_asset_values(create(type, symbol: symbol), ((today - 30)...today).select(&:on_weekday?))
    end
    create(:arena_round, :on_record, agent: create(:arena_agent, strategy_key: "claude_opus", horizon: "week"))
  end

  def html = response.parsed_body
  def canonical = html.at_css("link[rel=canonical]")&.[]("href")
  def hidden_from_search? = html.css("meta[name=robots][content*=noindex]").any?
  def versions_named_by(node) = node.css("link[rel=alternate][hreflang]").to_h { |link| [link["hreflang"], link["href"]] }

  def paths_without_a_parameter
    routes = Rails.application.routes.routes.select { |route| route.verb == "GET" && route.parts.include?(:locale) }
    routes.select { |route| route.required_parts.empty? }.map { |route| route.format({}) }.uniq
  end

  def state_of(path)
    get path
    if response.redirect?
      :waiting if response.location.start_with?("#{site}/alpha-arena") # an Arena page without results yet
    elsif response.media_type == "text/html" && response.ok? && canonical == "#{site}#{path}" && !hidden_from_search?
      :listed
    end
  end

  it "are in the sitemap in both languages once they ask to be listed, and in llms.txt", :aggregate_failures do
    listed, waiting = paths_without_a_parameter.group_by { |path| state_of(path) }.values_at(:listed, :waiting).map(&:to_a)
    named = LlmsTxt::DocumentService.call.scan(/\(#{Regexp.escape(site)}([^)]+)\)/).flatten

    expect(sitemap.keys).to include(*listed.flat_map { |path| ["#{site}#{path}", "#{site}/fr#{path}".delete_suffix("/")] })
    expect(listed + waiting - named).to contain_exactly("/", "/support", "/alpha-arena/backtests/new")
  end

  it "answer at each address of the sitemap in its language, whatever the reader's, and name their other version", :aggregate_failures do
    sitemap.each do |address, versions|
      language = versions.key(address)
      get address, headers: { "Accept-Language" => language == "en" ? "fr" : "en" }

      expect(canonical:, status: response.status, language: html.at_css("html")["lang"],
             versions: versions_named_by(html), hidden: hidden_from_search?)
        .to eq(canonical: address, status: 200, language: language || "en", versions:, hidden: false)
    end
  end
end
