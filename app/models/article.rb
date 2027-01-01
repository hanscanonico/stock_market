# frozen_string_literal: true

class Article
  CATEGORIES = %w[getting_started strategies market_history technical_analysis crypto macro tools].freeze
  REGISTRY_PATH = Rails.root.join("config/articles.yml")
  WORDS_PER_MINUTE = 230
  ERB_TAG = /<%.*?%>/m

  attr_reader :id, :category, :slugs, :published_on, :instrument_symbols, :share_card

  class << self
    def all
      registry.values
    end

    def find(id)
      registry.fetch(id.to_s)
    end

    # Any locale's slug resolves, so the caller can redirect a foreign slug to the current locale's.
    def for_slug(slug)
      slug_index[slug.to_s]
    end

    def in_category(category)
      all.select { |article| article.category == category }
    end

    def mentioning(symbol)
      all.select { |article| article.instrument_symbols.include?(symbol) }
    end

    # Ranked by the number of articles listing both; ties keep the order the articles list them in.
    def co_mentioned_symbols(symbol)
      tally = mentioning(symbol).flat_map(&:instrument_symbols).excluding(symbol).tally
      tally.keys.sort_by.with_index { |other, index| [-tally[other], index] }
    end

    private

    def registry
      @registry ||= YAML.safe_load_file(REGISTRY_PATH, permitted_classes: [Date])
                        .to_h { |id, attributes| [id, new(id: id, **attributes.symbolize_keys)] }
                        .freeze
    end

    def slug_index
      @slug_index ||= all.flat_map { |article| article.slugs.values.map { |slug| [slug, article] } }.to_h.freeze
    end
  end

  def initialize(id:, category:, slugs:, published_on:, updated_on:, related: [], instruments: [], share_card: "site",
                 year_end_returns: nil)
    @id = id
    @category = category
    @slugs = slugs.transform_keys(&:to_s).freeze
    @published_on = published_on
    @updated_on = updated_on
    @related_ids = related.freeze
    @instrument_symbols = instruments.freeze
    @share_card = share_card
    @year_end_periods = year_end_returns&.transform_keys(&:to_s).freeze
  end

  # Sentences that follow the last close of each year change the guide when the year ends, never after today.
  def updated_on
    year = year_end_returns&.year
    year ? [@updated_on, Date.new(year).end_of_year.clamp(..Date.current)].max : @updated_on
  end

  def year_end_returns
    Articles::YearEndReturnsService.call(periods: @year_end_periods) if @year_end_periods
  end

  def slug(locale = I18n.locale)
    slugs.fetch(locale.to_s)
  end

  def title(locale = I18n.locale)
    translate(:title, locale)
  end

  def headline(locale = I18n.locale)
    translate(:headline, locale)
  end

  def description(locale = I18n.locale)
    translate(:description, locale)
  end

  def category_name(locale = I18n.locale)
    I18n.t("articles.categories.#{category}.name", locale: locale)
  end

  def related
    @related_ids.map { |id| self.class.find(id) }
  end

  def partial(locale = I18n.locale)
    "articles/#{locale}/#{id}"
  end

  def path(locale = I18n.locale)
    LocalizedPath.for("/articles/#{slug(locale)}", locale)
  end

  def url(locale = I18n.locale)
    URI.join(SeoHelper::SITE_URL, path(locale)).to_s
  end

  def alternate_urls
    urls = I18n.available_locales.to_h { |locale| [locale.to_s, url(locale)] }
    urls.merge("x-default" => urls.fetch(I18n.default_locale.to_s))
  end

  def reading_minutes(locale = I18n.locale)
    @reading_minutes ||= {}
    @reading_minutes[locale.to_s] ||= [(word_count(locale) / WORDS_PER_MINUTE.to_f).ceil, 1].max
  end

  private

  def translate(key, locale)
    I18n.t("articles.entries.#{id}.#{key}", locale: locale)
  end

  def word_count(locale)
    source = Rails.root.join("app/views/articles/#{locale}/_#{id}.html.erb").read
    Nokogiri::HTML5.fragment(source.gsub(ERB_TAG, " ")).text.split.size
  end
end
