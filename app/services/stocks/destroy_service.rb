# frozen_string_literal: true

module Stocks
  class DestroyService
    def self.call(stock)
      new(stock).call
    end

    def initialize(stock)
      @stock = stock
    end

    def call
      @stock.destroy!
      true
    rescue ActiveRecord::RecordNotDestroyed
      false
    end
  end
end
