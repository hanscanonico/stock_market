# frozen_string_literal: true

# The US-listed stocks of an industry or a theme, picked by hand in config/stock_groups.yml.
class StockGroup
  CONFIG = YAML.load_file(Rails.root.join("config/stock_groups.yml"), permitted_classes: [Date]).freeze
  CHECKED_ON = CONFIG.fetch("checked_on")

  attr_reader :slug, :symbols

  def self.all = ALL.values
  def self.find(slug) = ALL.fetch(slug) { raise ActiveRecord::RecordNotFound, "No group of stocks called #{slug}" }

  def self.with(symbol) = all.select { |group| group.symbols.include?(symbol) }

  def initialize(slug, symbols)
    @slug = slug
    @symbols = symbols.freeze
  end

  ALL = CONFIG.fetch("groups").to_h { |slug, symbols| [slug, new(slug, symbols)] }.freeze

  def to_param = slug
  def name = text(:name)
  def members = text(:members)

  private

  def text(part) = I18n.t("stock_groups.groups.#{slug.underscore}.#{part}")
end
