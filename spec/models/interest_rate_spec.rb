# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::InterestRate, type: :model do
  it_behaves_like "an asset subclass", :interest_rate, "interest_rate"
end
