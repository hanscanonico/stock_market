# frozen_string_literal: true

# Assets of one kind, picked by hand in config/<scope>.yml. Their texts have the same scope.
class AssetGroup
  extend ActiveModel::Naming
  include ActiveModel::Conversion

  attr_reader :slug, :symbols

  class << self
    def scope = model_name.plural
    delegate :[], to: :by_slug

    def all = by_slug.values
    def find(slug) = self[slug] || raise(ActiveRecord::RecordNotFound, "No #{name} called #{slug}")
    def with(symbol) = all.select { |group| group.symbols.include?(symbol) }
    def checked_on = config.fetch("checked_on")

    private

    def by_slug = @by_slug ||= config.fetch("groups").to_h { |slug, symbols| [slug, new(slug, symbols)] }.freeze
    def config = @config ||= YAML.load_file(Rails.root.join("config/#{scope}.yml"), permitted_classes: [Date]).freeze
  end

  def initialize(slug, symbols)
    @slug = slug
    @symbols = symbols.freeze
  end

  delegate :scope, to: :class

  def persisted? = true
  def to_param = slug
  def name = text(:name)
  def members = text(:members)
  def label(row) = row.name

  private

  def text(part) = I18n.t("#{scope}.groups.#{slug.underscore}.#{part}")
end
