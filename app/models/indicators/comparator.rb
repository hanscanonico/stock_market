# frozen_string_literal: true

module Indicators
  # Value object for an alert/screener comparator: its persisted name, whether
  # it needs the previous values of both series (crossing), and the check
  # itself. Adding a comparator is one `register` call; the name flows into
  # IndicatorAlert::COMPARATORS (enum, validations, form selects) from here.
  class Comparator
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
