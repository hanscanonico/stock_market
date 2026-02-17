# frozen_string_literal: true

require "rails_helper"

RSpec.describe ForeignExchange, type: :model do
  it_behaves_like "an asset subclass", :foreign_exchange, "foreign_exchange"
end
