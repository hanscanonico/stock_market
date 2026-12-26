# frozen_string_literal: true

module Indicators
  # Adding a comparator is one `register` call; its name flows into IndicatorAlert::COMPARATORS
  # (enum, validations, form selects).
  class Comparator
    # The same comparison read from the other side: "SMA below price" is "price above SMA".
    MIRRORED = { "is_above" => "is_below", "is_below" => "is_above",
                 "crosses_above" => "crosses_below", "crosses_below" => "crosses_above" }.freeze
    CROSSING = { "is_above" => "crosses_above", "is_below" => "crosses_below" }.freeze

    attr_reader :name

    def self.registry
      @registry ||= {}
    end

    def self.register(name, crossing:, &check)
      registry[name] = new(name, crossing: crossing, check: check)
    end

    def self.fetch(name)
      registry.fetch(name)
    end

    def self.mirrored(name) = MIRRORED[name]

    # The day a level starts to hold.
    def self.crossing(name) = CROSSING.fetch(name, name)

    # What goes on holding after a crossing, which lasts a day.
    def self.level(name) = CROSSING.key(name) || name

    def self.upward?(name) = name.end_with?("_above")

    def self.names
      registry.keys
    end

    def initialize(name, crossing:, check:)
      @name = name
      @crossing = crossing
      @check = check
    end

    def crossing?
      @crossing
    end

    def met?(curr_left:, curr_right:, prev_left: nil, prev_right: nil)
      @check.call(curr_left, curr_right, prev_left, prev_right)
    end

    register "crosses_above", crossing: true do |curr_left, curr_right, prev_left, prev_right|
      prev_left <= prev_right && curr_left > curr_right
    end

    register "crosses_below", crossing: true do |curr_left, curr_right, prev_left, prev_right|
      prev_left >= prev_right && curr_left < curr_right
    end

    register "is_above", crossing: false do |curr_left, curr_right|
      curr_left > curr_right
    end

    register "is_below", crossing: false do |curr_left, curr_right|
      curr_left < curr_right
    end

    registry.freeze
    private_class_method :new, :register
  end
end
