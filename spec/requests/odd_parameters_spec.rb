# frozen_string_literal: true

require "rails_helper"

# Scanners and old links send any shape of value: a page may refuse one, but must never fail on it.
RSpec.describe "Odd parameters" do
  shapes = { "a list" => "%s[]=x", "a hash" => "%s[a]=x", "nothing" => "%s=", "a word" => "%s=zz%%27",
             "a huge number" => "%s=99999999999999999999999" }
  elsewhere = %r{\A(?:rails/|devise|users/omniauth|doorkeeper|oauth/|mcp|turbo/)}
  year = Date.current.last_year.year.to_s
  path_values = { symbol: "AAPL", pair: "AAPL-vs-MSFT", year: year, market_year: year, performer_year: year, month: "03",
                  day: (Date.new(year.to_i, 3, 3)..).find(&:on_weekday?).strftime("%d"), quarter: "q1", kind: "sma", currency: "euros", study: "corrections", group: "sp-500-sectors",
                  asset: "aapl", slug: "golden-cross", id: "1" }
  slugs = { "articles" => "how-to-invest-in-stocks", "ready_screens" => "oversold-stocks", "stock_groups" => "magnificent-seven",
            "etf_groups" => "us-market", "live_quotes" => "oversold-stocks" }
  needed = { "live_quotes#list" => "symbols=AAPL,MSFT", "live_quotes#indexes" => "symbols=AAPL",
             "live_quotes#alerts" => "symbols=AAPL",
             "live_quotes#snapshot" => "symbols=AAPL", "live_quotes#rsi" => "symbols=AAPL", "live_quotes#simulation" => "holdings=AAPL",
             "indicator_alerts#preview" => "indicator_alert[indicator_kind]=rsi" }
  # They need results of the Arena, and read nothing but the names of an agent, a strategy and an asset, and a length.
  closed = [*%w[show signals asset_signals test_signal picks].map { |action| "arena/live_standings##{action}" }, "arena/follows#new"]

  pages = Rails.application.routes.routes.select do |route|
    route.verb.include?("GET") && route.defaults[:controller]&.!~(elsewhere)
  end
  pages = pages.uniq { |route| route.defaults.values_at(:controller, :action) }

  define_method(:address_of) do |route|
    controller = route.defaults[:controller]
    path = route.format(route.required_parts.index_with do |part|
      records[[controller, part]] || (slugs[controller] if %i[slug id].include?(part)) || path_values.fetch(part, "1")
    end)
    [path, needed["#{controller}##{route.defaults[:action]}"] || records[[controller, :query]]]
  end

  # The parameters that a page can read: those its controllers name, other actions aside, and the classes they call.
  def self.read_by(controller, action)
    code = sources_of(controller).map { |file| without_actions(file.read, but: action) }
    called = code.flat_map { |source| source.scan(/[A-Z]\w+(?:::[A-Z]\w+)*/) }.uniq.map(&:underscore)
    files = called.flat_map { |name| Rails.root.glob("app/{controllers/concerns,presenters,services,models}/#{name}.rb") }
    [*code, *files.map(&:read)].flat_map { |source| names_in(source) }.uniq
  end

  def self.sources_of(controller)
    classes = "#{controller}_controller".camelize.constantize.ancestors.grep(Class).take_while { it != ApplicationController }
    classes.map { |name| Rails.root.join("app/controllers/#{name.to_s.underscore}.rb") }.select(&:exist?)
  end

  # Without the public methods, which are the actions.
  def self.without_actions(source, but:)
    source.partition(/^ +private$/).then do |actions, *rest|
      actions.gsub(/^( +)def (\w+).*?(?=^\1def |\z)/m) { |method| Regexp.last_match(2) == but ? method : "" } + rest.join
    end
  end

  def self.names_in(source)
    one = source.scan(/params(?:\[|\.(?:fetch|dig|require)\(|\.key\?\()\s*:(\w+)|\blisted\(:(\w+)/).flatten.compact
    several = source.scan(/params\.(?:permit|expect|slice)\(([^()]*(?:\([^()]*\)[^()]*)*)\)/m).flatten
    one + several.flat_map { |names| names.scan(/(?<!&|:):(\w+)|([a-z]\w*):(?!:)|%i\[([^\]]+)\]/).flatten.compact.flat_map(&:split) }
  end

  def failure_of(address)
    get address
    "answers #{response.status}" if response.server_error?
  rescue StandardError => e
    "#{e.class}: #{e.message.truncate(80)}"
  end

  let(:member) { create(:user, :pro, role: :admin) }
  let(:contest_player) { create(:contest_player) }
  let(:records) do
    apple = Asset.find_by!(symbol: "AAPL")
    { ["indicator_alerts", :id] => create(:indicator_alert, user: member, asset: apple).id,
      ["price_alerts", :id] => create(:price_alert, user: member, asset: apple).id,
      ["arena/backtests", :token] => create(:arena_backtest, user: member).token,
      ["share_pictures", :token] => create(:arena_backtest, :succeeded).token,
      ["share_pictures", :pair] => "aapl-vs-msft", ["share_pictures", :event] => "falls-3-percent-in-a-day",
      ["my_letters", :query] => "token=#{create(:letter).token}",
      ["contests/boards", :query] => "token=#{contest_player.contest.join_token}",
      ["contests/organisers", :query] => "token=#{contest_player.contest.organiser_token}",
      ["contests/players", :query] => "token=#{contest_player.token}" }
  end

  before do
    { stock: %w[AAPL MSFT], index: %w[^GSPC ^FCHI ^SP500TR], foreign_exchange: %w[EURUSD=X] }.each do |type, symbols|
      days = ((type == :stock ? 400 : 800).days.ago.to_date..Date.yesterday).select(&:on_weekday?)
      symbols.each { |symbol| seed_asset_values(create(type, symbol: symbol), days) { |_day, i| { close: 100 + (i % 50) } } }
    end
    sign_in member
  end

  it "are found in the code" do
    expect(self.class.read_by("live_quotes", "show")).to include("period", "currency")
    expect(self.class.read_by("indicator_alerts", "new")).to include("indicator_kind", "threshold")
  end

  reading = pages.filter_map do |route|
    names = read_by(*route.defaults.values_at(:controller, :action)) - route.required_parts.map(&:to_s)
    [route, names] if names.any?
  end

  # A page that isn't found never reads the odd value: give its address real values above.
  it "are sent to pages that open" do
    shut = reading.reject do |route, _|
      get address_of(route).compact.join("?")
      [400, 404].exclude?(response.status) || closed.include?(route.defaults.values_at(:controller, :action).join("#"))
    end

    expect(shut.map { |route, _| address_of(route) }).to be_empty
  end

  reading.group_by { |route, _| route.defaults[:controller] }.each do |controller, routes|
    it "never fail a page of #{controller}" do
      failures = routes.flat_map do |route, names|
        path, required = address_of(route)
        names.product(shapes.values).filter_map do |name, shape|
          others = required.to_s.split("&").reject { |pair| pair.start_with?("#{name}=") }
          address = "#{path}?#{[*others, format(shape, name)].join('&')}"
          failure_of(address)&.then { |failure| "#{address} #{failure}" }
        end
      end

      expect(failures).to be_empty
    end
  end
end
